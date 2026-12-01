defmodule Image.OCR.TessdataTest do
  # async: false because these tests mutate Application env / OS env
  # (`:image_ocr, :tessdata_path` and `TESSDATA_PREFIX`), which is global
  # state that would otherwise race Image.OCR.new/1 calls in other modules.
  use ExUnit.Case, async: false

  alias Image.OCR.{Error, LanguageError, Tessdata}

  doctest Image.OCR.Tessdata

  describe "datapath/1" do
    test "explicit option wins" do
      assert Tessdata.datapath(datapath: "/tmp/foo") == {:ok, "/tmp/foo"}
    end

    test "expands a relative explicit path" do
      assert {:ok, path} = Tessdata.datapath(datapath: "tessdata")
      assert path == Path.expand("tessdata")
    end

    test "falls back to vendored priv path when nothing is configured" do
      Application.delete_env(:image_ocr, :tessdata_path)
      System.delete_env("TESSDATA_PREFIX")
      assert {:ok, path} = Tessdata.datapath()
      assert String.ends_with?(path, "priv/tessdata")
    end

    test "honours :image_ocr application config" do
      Application.put_env(:image_ocr, :tessdata_path, "/tmp/from-config")
      on_exit(fn -> Application.delete_env(:image_ocr, :tessdata_path) end)
      assert Tessdata.datapath() == {:ok, "/tmp/from-config"}
    end

    test "honours TESSDATA_PREFIX" do
      Application.delete_env(:image_ocr, :tessdata_path)
      System.put_env("TESSDATA_PREFIX", "/tmp/from-env")
      on_exit(fn -> System.delete_env("TESSDATA_PREFIX") end)
      assert Tessdata.datapath() == {:ok, "/tmp/from-env"}
    end

    test "rejects a :datapath that is not a non-empty string" do
      for datapath <- [42, :tessdata, ~c"/tmp", "", %{}] do
        assert {:error, %Error{reason: :invalid_datapath, value: ^datapath}} =
                 Tessdata.datapath(datapath: datapath)
      end
    end

    test "rejects a configured :tessdata_path that is not a string" do
      Application.put_env(:image_ocr, :tessdata_path, 42)
      on_exit(fn -> Application.delete_env(:image_ocr, :tessdata_path) end)

      assert {:error, %Error{reason: :invalid_datapath, value: 42}} = Tessdata.datapath()
      assert {:error, %Error{reason: :invalid_datapath}} = Image.OCR.new()
    end

    test "rejects options that are not a keyword list" do
      for options <- [nil, :x, [1], "datapath"] do
        assert {:error, %Error{reason: :invalid_options, value: ^options}} =
                 Tessdata.datapath(options)
      end
    end
  end

  describe "installed_languages/1" do
    test "lists vendored languages" do
      assert {:ok, languages} = Tessdata.installed_languages()
      assert "eng" in languages
    end

    test "returns [] for a missing directory" do
      assert Tessdata.installed_languages(datapath: "/nonexistent/path/here") == {:ok, []}
    end

    test "returns the datapath error" do
      assert {:error, %Error{reason: :invalid_datapath}} =
               Tessdata.installed_languages(datapath: 42)
    end
  end

  describe "language_file/2" do
    test "joins the trained-data code to the directory" do
      assert Tessdata.language_file("chi_sim", datapath: "/tmp/td") ==
               {:ok, "/tmp/td/chi_sim.traineddata"}

      assert Tessdata.language_file("script/Latin", datapath: "/tmp/td") ==
               {:ok, "/tmp/td/script/Latin.traineddata"}
    end

    test "rejects a name that could reach outside the directory" do
      for language <- ["../eng", "/etc/passwd", "a/b", "eng.traineddata", "", nil, :eng, 42] do
        assert {:error, %LanguageError{reason: :invalid, locale: ^language}} =
                 Tessdata.language_file(language)
      end
    end

    test "returns the datapath error" do
      assert {:error, %Error{reason: :invalid_datapath}} =
               Tessdata.language_file("eng", datapath: 42)
    end
  end

  describe "installed?/2" do
    test "true for vendored eng" do
      assert Tessdata.installed?("eng")
    end

    test "false for an unknown language" do
      refute Tessdata.installed?("zzz")
    end

    test "false for invalid arguments" do
      for {language, options} <- [{nil, []}, {"../eng", []}, {"eng", [datapath: 42]}, {"eng", :x}] do
        refute Tessdata.installed?(language, options)
      end
    end
  end
end
