defmodule Image.OCR.SupervisorTest do
  use ExUnit.Case, async: true

  import Image.OCR.TestFixtures

  alias Image.OCR.{Error, Pool}

  doctest Image.OCR.Supervisor

  defp unique_name(prefix) do
    :"#{prefix}_#{System.unique_integer([:positive])}"
  end

  describe "start_link/1" do
    test "starts each configured pool under its own id" do
      supervisor = unique_name("supervisor")
      english = unique_name("english")
      single = unique_name("single")

      start_supervised!(
        {Image.OCR.Supervisor,
         name: supervisor, pools: [[name: english, pool_size: 2], [name: single, pool_size: 1]]}
      )

      ids =
        supervisor
        |> Supervisor.which_children()
        |> Enum.map(fn {id, _pid, :worker, _modules} -> id end)
        |> Enum.sort()

      assert ids == Enum.sort([{Pool, english}, {Pool, single}])
      assert {:ok, text} = Pool.read_text(english, text_image("Supervised pool"))
      assert text =~ "Supervised"
    end

    test "restarts a pool that exits, leaving the others running" do
      supervisor = unique_name("supervisor")
      first = unique_name("first")
      second = unique_name("second")

      start_supervised!(
        {Image.OCR.Supervisor,
         name: supervisor, pools: [[name: first, pool_size: 1], [name: second, pool_size: 1]]}
      )

      first_pid = Process.whereis(first)
      second_pid = Process.whereis(second)
      reference = Process.monitor(first_pid)
      Process.exit(first_pid, :kill)
      assert_receive {:DOWN, ^reference, :process, ^first_pid, :killed}

      assert_eventually(fn -> is_pid(Process.whereis(first)) end)
      assert Process.whereis(first) != first_pid
      assert Process.whereis(second) == second_pid
    end

    test "rejects pools that are not a list of keyword lists with distinct names" do
      for pools <- [:none, [:pool], [[name: :a], [name: :a]], [%{name: :a}]] do
        assert {:error, %Error{reason: :invalid_pool_option, value: {:pools, ^pools}}} =
                 Image.OCR.Supervisor.start_link(name: unique_name("bad"), pools: pools)
      end
    end

    test "fails to start when a pool cannot start" do
      Process.flag(:trap_exit, true)
      name = unique_name("missing")

      assert {:error, {:shutdown, {:failed_to_start_child, {Pool, ^name}, error}}} =
               Image.OCR.Supervisor.start_link(
                 name: unique_name("supervisor"),
                 pools: [[name: name, locale: "fr"]]
               )

      assert %Error{reason: :missing_traineddata} = error
    end

    test "rejects options that are not a keyword list" do
      assert {:error, %Error{reason: :invalid_options}} = Image.OCR.Supervisor.start_link(:nope)
    end
  end

  defp assert_eventually(fun, attempts \\ 50) do
    cond do
      fun.() ->
        true

      attempts == 0 ->
        flunk("condition never became true")

      true ->
        Process.sleep(20)
        assert_eventually(fun, attempts - 1)
    end
  end
end
