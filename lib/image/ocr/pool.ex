defmodule Image.OCR.Pool do
  @moduledoc """
  A `NimblePool`-backed pool of `Image.OCR` instances for concurrent OCR.

  Each pool worker owns one `Image.OCR` instance — and therefore one
  `tesseract::TessBaseAPI*`. Because each instance is single-threaded, the
  pool is the simplest way to get parallel recognition across many processes
  without sharing state.

  ## Sizing

  The default pool size is `System.schedulers_online()`, matching the number
  of dirty-CPU schedulers Tesseract recognition runs on. Each worker holds
  the loaded language model in memory (typically 2–50 MB depending on the
  language and trained-data variant), so size the pool deliberately.

  ## Supervision

  A pool is a process and runs under a supervisor. Either list it in the
  `:pools` configuration that `Image.OCR.Supervisor` starts, or add it to
  your own supervision tree:

      children = [
        {Image.OCR.Pool, name: MyOcr, locale: "en", pool_size: 4}
      ]

      Supervisor.start_link(children, strategy: :one_for_one)

      {:ok, text} = Image.OCR.Pool.read_text(MyOcr, "page.png")

  The options are checked, and the trained data looked for, before any
  worker starts, so a misconfigured pool fails to start with an
  `Image.OCR.Error` or `Image.OCR.LanguageError` instead of crashing its
  workers.

  """

  @behaviour NimblePool

  @default_checkout_timeout 30_000

  @doc """
  Starts a pool linked to the calling process.

  ### Arguments

  * `options` is a keyword list. See the options below.

  ### Options

  * `:name` is the name the pool is registered under: an atom, or a
    `{:global, term}` or `{:via, module, term}` tuple. Required.

  * `:pool_size` is the number of worker processes (and therefore Tesseract
    instances) to run. Defaults to `System.schedulers_online()`.

  * `:lazy` is `true` to start workers only when they are first checked
    out. Defaults to `false`.

  * Remaining options are passed straight to `Image.OCR.new/1` (`:locale`,
    `:datapath`, `:psm`, `:variables`).

  ### Returns

  * `{:ok, pid}` on success.

  * `{:error, %Image.OCR.Error{reason: :invalid_pool_option}}` if `:name`,
    `:pool_size` or `:lazy` is missing or invalid, or

  * `{:error, exception}` for any error `Image.OCR.new/1` would return for
    the remaining options, or

  * `{:error, reason}` if the pool process cannot start.

  ### Examples

      iex> {:error, error} = Image.OCR.Pool.start_link(pool_size: 2)
      iex> {error.reason, error.value}
      {:invalid_pool_option, {:name, nil}}

  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(options) do
    with {:ok, pool_options, ocr_options} <- split_options(options),
         {:ok, _config} <- Image.OCR.prepare(ocr_options) do
      NimblePool.start_link([{:worker, {__MODULE__, ocr_options}} | pool_options])
    end
  end

  defp split_options(options) do
    if Keyword.keyword?(options) do
      {pool_options, ocr_options} = Keyword.split(options, [:name, :pool_size, :lazy])

      with {:ok, name} <- validate_name(Keyword.get(pool_options, :name)),
           {:ok, pool_size} <- validate_pool_size(pool_options),
           {:ok, lazy} <- validate_lazy(pool_options) do
        {:ok, [name: name, pool_size: pool_size, lazy: lazy], ocr_options}
      end
    else
      {:error, Image.OCR.Error.exception(reason: :invalid_options, value: options)}
    end
  end

  defp validate_name(name) when is_atom(name) and name not in [nil, true, false] do
    {:ok, name}
  end

  defp validate_name({:global, _term} = name) do
    {:ok, name}
  end

  defp validate_name({:via, module, _term} = name) when is_atom(module) do
    {:ok, name}
  end

  defp validate_name(name) do
    invalid_option(:name, name)
  end

  defp validate_pool_size(options) do
    case Keyword.get(options, :pool_size, System.schedulers_online()) do
      pool_size when is_integer(pool_size) and pool_size > 0 -> {:ok, pool_size}
      pool_size -> invalid_option(:pool_size, pool_size)
    end
  end

  defp validate_lazy(options) do
    case Keyword.get(options, :lazy, false) do
      lazy when is_boolean(lazy) -> {:ok, lazy}
      lazy -> invalid_option(:lazy, lazy)
    end
  end

  defp invalid_option(name, value) do
    {:error, Image.OCR.Error.exception(reason: :invalid_pool_option, value: {name, value})}
  end

  @doc """
  Returns a child specification for starting a pool under a supervisor.

  ### Arguments

  * `options` is the keyword list `start_link/1` takes.

  ### Returns

  * A child specification whose `:id` is `{Image.OCR.Pool, name}`, so that
    pools with different names can run under one supervisor.

  ### Examples

      iex> Image.OCR.Pool.child_spec(name: MyOcr).id
      {Image.OCR.Pool, MyOcr}

  """
  @spec child_spec(keyword()) :: Supervisor.child_spec()
  def child_spec(options) do
    %{
      id: {__MODULE__, pool_name(options)},
      start: {__MODULE__, :start_link, [options]},
      type: :worker
    }
  end

  @doc """
  Recognises text in `input` using a worker checked out from `pool`.

  ### Arguments

  * `pool` is the registered name of the pool.

  * `input` is any value accepted by `Image.OCR.read_text/2`.

  * `options` accepts `:timeout` (defaults to 30_000 ms).

  ### Returns

  * `{:ok, text}` on success.

  * `{:error, %Image.OCR.Error{}}` on failure. See
    `Image.OCR.read_text/3`.

  ### Examples

      iex> {:ok, _pid} = Image.OCR.Pool.start_link(name: :read_text_doc_pool, pool_size: 1)
      iex> {:error, error} = Image.OCR.Pool.read_text(:read_text_doc_pool, 42)
      iex> error.reason
      :unsupported_input

  """
  @spec read_text(NimblePool.pool(), Image.OCR.Input.t(), keyword()) ::
          {:ok, String.t()} | {:error, Image.OCR.Error.t()}
  def read_text(pool, input, options \\ []) do
    timeout = Keyword.get(options, :timeout, @default_checkout_timeout)

    NimblePool.checkout!(
      pool,
      :checkout,
      fn _from, instance ->
        {Image.OCR.read_text(instance, input), :ok}
      end,
      timeout
    )
  end

  @doc """
  Recognises `input` using a worker checked out from `pool` and returns
  each word with its confidence and bounding box.

  ### Arguments

  * `pool` is the registered name of the pool.

  * `input` is any value accepted by `Image.OCR.recognize/3`.

  * `options` accepts `:timeout` (defaults to 30_000 ms).

  ### Returns

  * `{:ok, [word_result]}` as `Image.OCR.recognize/3` returns, or

  * `{:error, %Image.OCR.Error{}}` on failure. See
    `Image.OCR.recognize/3`.

  ### Examples

      iex> {:ok, _pid} = Image.OCR.Pool.start_link(name: :recognize_doc_pool, pool_size: 1)
      iex> {:error, error} = Image.OCR.Pool.recognize(:recognize_doc_pool, nil)
      iex> error.reason
      :unsupported_input

  """
  @spec recognize(NimblePool.pool(), Image.OCR.Input.t(), keyword()) ::
          {:ok, [Image.OCR.word_result()]} | {:error, Image.OCR.Error.t()}
  def recognize(pool, input, options \\ []) do
    timeout = Keyword.get(options, :timeout, @default_checkout_timeout)

    NimblePool.checkout!(
      pool,
      :checkout,
      fn _from, instance ->
        {Image.OCR.recognize(instance, input), :ok}
      end,
      timeout
    )
  end

  defp pool_name(options) do
    if Keyword.keyword?(options) do
      Keyword.get(options, :name)
    else
      nil
    end
  end

  # NimblePool callbacks

  @impl NimblePool
  def init_pool(options), do: {:ok, options}

  @impl NimblePool
  def init_worker(options) do
    case Image.OCR.new(options) do
      {:ok, instance} -> {:ok, instance, options}
      {:error, reason} -> {:stop, {:image_ocr_init_failed, reason}}
    end
  end

  @impl NimblePool
  def handle_checkout(:checkout, _from, instance, options) do
    {:ok, instance, instance, options}
  end

  @impl NimblePool
  def handle_checkin(:ok, _from, instance, options) do
    {:ok, instance, options}
  end

  @impl NimblePool
  def terminate_worker(_reason, _instance, options) do
    # The TessBaseAPI is freed in the NIF resource destructor when the
    # instance is garbage-collected — nothing to do here.
    {:ok, options}
  end
end
