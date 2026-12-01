defmodule Image.OCR.Supervisor do
  @moduledoc """
  The `:image_ocr` runtime supervisor.

  It runs the `Image.OCR.Pool` processes named in the `:pools`
  configuration, each under a `:one_for_one` strategy so that a pool that
  crashes is restarted without disturbing the others. `Image.OCR.new/1`,
  `Image.OCR.read_text/3` and the rest of the API start no processes and
  need none of this; the supervisor exists for the pools.

  ## The default: started by the application

  The `:image_ocr` OTP application starts this supervisor when it boots,
  with the pools configured for it:

      # config/config.exs
      config :image_ocr,
        pools: [
          [name: MyApp.OCR, locale: "en", pool_size: 4],
          [name: MyApp.ArabicOCR, locale: "ar", pool_size: 2]
        ]

  With no `:pools` configured it runs with no children, so adding the
  dependency starts nothing expensive.

  ## Owning the supervision yourself

  Mark the dependency `runtime: false` so its application is not started,
  and add the supervisor to your own tree:

      # mix.exs
      def deps do
        [
          {:image_ocr, "~> 0.3", runtime: false}
        ]
      end

      # lib/my_app/application.ex
      children = [
        {Image.OCR.Supervisor, pools: [[name: MyApp.OCR, locale: "en"]]}
      ]

      Supervisor.start_link(children, strategy: :one_for_one)

  A single pool can equally be listed directly as
  `{Image.OCR.Pool, name: MyApp.OCR, locale: "en"}`.

  ## Start order

  * `:vix` must be loaded before a pool starts, since every worker hands
    its images to libvips. As a dependency it is started first by default;
    when it too is host-owned, start it before this supervisor.

  * `:localize` resolves each pool's `:locale`. When Localize is also
    host-owned (`runtime: false`), list `Localize.Supervisor` before
    `Image.OCR.Supervisor`.

  * A pool checks its options and looks for its trained data before any
    worker starts. A pool whose trained data is not installed therefore
    fails to start with an `Image.OCR.Error`, and with it this supervisor
    and, when the application owns it, the `:image_ocr` application.
    Install trained data with `mix image.ocr.tessdata.add` before
    configuring a pool for it.

  """

  use Supervisor

  alias Image.OCR.Error

  @doc """
  Starts the `:image_ocr` supervisor.

  ### Arguments

  * `options` is a keyword list. See the options below.

  ### Options

  * `:pools` is a list of `Image.OCR.Pool` option lists, each started as
    a child. Defaults to the `:pools` value configured for the
    `:image_ocr` application, or `[]`.

  * `:name` is the name the supervisor is registered under. Defaults to
    `Image.OCR.Supervisor`.

  ### Returns

  * `{:ok, pid}` on success, or

  * `{:error, %Image.OCR.Error{reason: :invalid_pool_option}}` if `:pools`
    is not a list of keyword lists, each with a distinct `:name`, or

  * `{:error, reason}` if the supervisor or one of its pools cannot start.

  ### Examples

      iex> {:ok, pid} = Image.OCR.Supervisor.start_link(name: :ocr_doc_supervisor, pools: [])
      iex> Supervisor.which_children(pid)
      []

  """
  @spec start_link(keyword()) :: Supervisor.on_start() | {:error, Error.t()}
  def start_link(options \\ []) do
    with {:ok, options} <- validate_options(options),
         {:ok, pools} <- validate_pools(Keyword.get_lazy(options, :pools, &configured_pools/0)) do
      Supervisor.start_link(__MODULE__, pools, name: Keyword.get(options, :name, __MODULE__))
    end
  end

  @impl Supervisor
  def init(pools) do
    pools
    |> Enum.map(&{Image.OCR.Pool, &1})
    |> Supervisor.init(strategy: :one_for_one)
  end

  defp configured_pools do
    Application.get_env(:image_ocr, :pools, [])
  end

  defp validate_options(options) do
    if Keyword.keyword?(options) do
      {:ok, options}
    else
      {:error, Error.exception(reason: :invalid_options, value: options)}
    end
  end

  defp validate_pools(pools) when is_list(pools) do
    names =
      pools
      |> Enum.filter(&Keyword.keyword?/1)
      |> Enum.map(&Keyword.get(&1, :name))

    cond do
      not Enum.all?(pools, &Keyword.keyword?/1) ->
        invalid_pools(pools)

      Enum.uniq(names) != names ->
        invalid_pools(pools)

      true ->
        {:ok, pools}
    end
  end

  defp validate_pools(pools) do
    invalid_pools(pools)
  end

  defp invalid_pools(pools) do
    {:error, Error.exception(reason: :invalid_pool_option, value: {:pools, pools})}
  end
end
