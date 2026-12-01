defmodule Image.OCR.ApplicationTest do
  # Stops and restarts the `:image_ocr` application, so it runs alone.
  use ExUnit.Case, async: false

  import Image.OCR.TestFixtures

  alias Image.OCR.Pool

  setup do
    on_exit(fn ->
      Application.stop(:image_ocr)
      Application.delete_env(:image_ocr, :pools)
      {:ok, _started} = Application.ensure_all_started(:image_ocr)
    end)
  end

  test "the application runs the supervisor with no pools by default" do
    assert Supervisor.which_children(Image.OCR.Supervisor) == []
  end

  test "the application starts the configured pools" do
    :ok = Application.stop(:image_ocr)
    Application.put_env(:image_ocr, :pools, [[name: :configured_ocr, pool_size: 1]])
    {:ok, _started} = Application.ensure_all_started(:image_ocr)

    assert [{{Pool, :configured_ocr}, pid, :worker, _modules}] =
             Supervisor.which_children(Image.OCR.Supervisor)

    assert is_pid(pid)
    assert {:ok, text} = Pool.read_text(:configured_ocr, text_image("Configured pool"))
    assert text =~ "Configured"
  end

  test "a host owns the supervisor when the application is not started" do
    # What `runtime: false` gives a host: the code, without the application.
    :ok = Application.stop(:image_ocr)
    assert is_nil(Process.whereis(Image.OCR.Supervisor))

    start_supervised!({Image.OCR.Supervisor, pools: [[name: :host_ocr, pool_size: 1]]})

    assert {:ok, text} = Pool.read_text(:host_ocr, text_image("Host owned"))
    assert text =~ "Host"
    assert {:ok, ocr} = Image.OCR.new()
    assert {:ok, _text} = Image.OCR.read_text(ocr, text_image("Without the app"))
  end

  test "a host can list a pool directly in its own tree" do
    :ok = Application.stop(:image_ocr)

    start_supervised!({Pool, name: :direct_ocr, pool_size: 1})

    assert {:ok, text} = Pool.read_text(:direct_ocr, text_image("Direct pool"))
    assert text =~ "Direct"
  end
end
