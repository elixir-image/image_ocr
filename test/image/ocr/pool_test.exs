defmodule Image.OCR.PoolTest do
  use ExUnit.Case, async: true

  import Image.OCR.TestFixtures

  alias Image.OCR.{Error, LanguageError, Pool}

  doctest Image.OCR.Pool

  describe "start_link/1 option errors" do
    test "requires a valid :name" do
      for options <- [[], [name: nil], [name: "pool"], [name: 42], [name: true]] do
        name = Keyword.get(options, :name)

        assert {:error, %Error{reason: :invalid_pool_option, value: {:name, ^name}}} =
                 Pool.start_link(options)
      end
    end

    test "rejects an invalid :pool_size or :lazy" do
      for {key, value} <- [pool_size: 0, pool_size: -1, pool_size: "4", lazy: :yes, lazy: nil] do
        assert {:error, %Error{reason: :invalid_pool_option, value: {^key, ^value}}} =
                 Pool.start_link([{:name, :bad_pool}, {key, value}])
      end
    end

    test "rejects options that are not a keyword list" do
      for options <- [nil, :pool, [1, 2], %{name: :pool}] do
        assert {:error, %Error{reason: :invalid_options, value: ^options}} =
                 Pool.start_link(options)
      end
    end

    test "returns the error Image.OCR.new/1 would, before starting a worker" do
      assert {:error, %Error{reason: :missing_traineddata}} =
               Pool.start_link(name: :missing_pool, locale: "fr")

      assert {:error, %LanguageError{reason: :no_mapping}} =
               Pool.start_link(name: :unmapped_pool, locale: "qtz")

      assert {:error, %Error{reason: :invalid_psm}} =
               Pool.start_link(name: :psm_pool, psm: :nonsense)

      assert is_nil(Process.whereis(:missing_pool))
    end

    test "accepts a :global or :via name" do
      name = {:global, {__MODULE__, System.unique_integer([:positive])}}
      start_supervised!({Pool, name: name, pool_size: 1})

      assert {:ok, text} = Pool.read_text(name, text_image("Global pool"))
      assert text =~ "Global"
    end
  end

  setup do
    name = :"pool_#{System.unique_integer([:positive])}"
    start_supervised!({Pool, name: name, pool_size: 4})
    %{pool: name}
  end

  test "read_text/3 returns recognised text", %{pool: pool} do
    image = text_image("Pool Hello")
    assert {:ok, text} = Image.OCR.Pool.read_text(pool, image)
    assert text =~ "Pool"
  end

  test "recognize/3 returns per-word results", %{pool: pool} do
    image = text_image("Words Words")
    assert {:ok, [_ | _] = words} = Image.OCR.Pool.recognize(pool, image)
    assert Enum.all?(words, &is_map/1)
  end

  test "handles concurrent checkouts with different inputs", %{pool: pool} do
    # Use multi-word phrases — single short tokens (e.g. "Qux") are sometimes
    # discarded by Tesseract's PSM=auto layout analysis on certain 5.x point
    # releases, which would make the test flaky in CI.
    inputs =
      [
        "Alpha bravo",
        "Charlie delta",
        "Echo foxtrot",
        "Golf hotel",
        "Quick brown fox",
        "Lazy dog jumps",
        "The morning fog",
        "Through the woods"
      ]
      |> Enum.map(&{&1, text_image(&1)})

    results =
      1..40
      |> Task.async_stream(
        fn i ->
          {expected, image} = Enum.at(inputs, rem(i, length(inputs)))
          {:ok, text} = Image.OCR.Pool.read_text(pool, image)
          {expected, String.trim(text)}
        end,
        max_concurrency: 8,
        timeout: 60_000
      )
      |> Enum.map(fn {:ok, value} -> value end)

    Enum.each(results, fn {expected, actual} ->
      assert actual =~ expected |> String.split() |> hd()
    end)
  end
end
