defmodule Image.OCR do
  @moduledoc """
  Idiomatic Elixir interface to the [Tesseract](https://github.com/tesseract-ocr/tesseract)
  OCR engine.

  `Image.OCR` is a thin NIF binding (Tesseract 5.x) that accepts images as
  `Vix.Vips.Image` structs, file paths, or in-memory image binaries and
  returns recognised text.

  ## Quick start

      {:ok, instance} = Image.OCR.new()
      {:ok, text}     = Image.OCR.read_text(instance, "page.png")

  Or, in one shot:

      {:ok, text} = Image.OCR.read_text("page.png")

  ## Concurrency

  A single `Image.OCR` instance wraps one `tesseract::TessBaseAPI`, which is
  not safe for concurrent use. Calls on a shared instance are serialised
  through a per-instance mutex; for true parallelism, build one instance per
  worker — the simplest way is `Image.OCR.Pool`.

  ## Trained-data

  `Image.OCR` ships with English (`eng`) trained-data. To install additional
  languages, see `Mix.Tasks.Image.Ocr.Tessdata.Add`. The trained-data location
  is resolved by `Image.OCR.Tessdata.datapath/1`.

  """

  alias Image.OCR.{Error, Input, Languages, Nif, Tessdata}

  @enforce_keys [:ref, :locale, :tesseract_language]
  defstruct [:ref, :locale, :tesseract_language, :datapath, :psm]

  @typedoc """
  An OCR instance — wraps a single Tesseract API resource.

  * `:locale` — one entry per `+`-joined component of the `:locale`
    option: a validated `t:Localize.LanguageTag.t/0` for a locale, or the
    trained-data code for a component given as one (e.g. `"frk"`).

  * `:tesseract_language` — the resolved Tesseract trained-data code that
    was passed to `TessBaseAPI::Init` (e.g. `"eng"`).
  """
  @type t :: %__MODULE__{
          ref: reference() | binary(),
          locale: [Image.OCR.Languages.component(), ...],
          tesseract_language: String.t(),
          datapath: String.t() | nil,
          psm: psm()
        }

  @typedoc """
  A page-segmentation mode. See `psm/0` for valid values.
  """
  @type psm ::
          :osd_only
          | :auto_osd
          | :auto_only
          | :auto
          | :single_column
          | :single_block_vert_text
          | :single_block
          | :single_line
          | :single_word
          | :circle_word
          | :single_char
          | :sparse_text
          | :sparse_text_osd
          | :raw_line

  @typedoc """
  A recognised word together with its confidence and bounding box.
  """
  @type word_result :: %{
          text: String.t(),
          confidence: float(),
          bbox: {non_neg_integer(), non_neg_integer(), non_neg_integer(), non_neg_integer()}
        }

  @psm_map %{
    osd_only: 0,
    auto_osd: 1,
    auto_only: 2,
    auto: 3,
    single_column: 4,
    single_block_vert_text: 5,
    single_block: 6,
    single_line: 7,
    single_word: 8,
    circle_word: 9,
    single_char: 10,
    sparse_text: 11,
    sparse_text_osd: 12,
    raw_line: 13
  }

  @doc """
  Builds a new OCR instance.

  ### Arguments

  * `options` is an optional keyword list. See the options below.

  ### Options

  * `:locale` is the language to recognise. Accepts a locale as a string,
    atom or `t:Localize.LanguageTag.t/0` (`"en"`, `:fr`, `"en-US"`,
    `"zh-Hant-TW"`, `"sr-Latn"`), a Tesseract trained-data code (`"frk"`,
    `"osd"`), or a `+`-joined combination (`"en+fr"`, `"chi_sim+eng"`).
    Defaults to `"en"`. See `Image.OCR.Languages`.

  * `:datapath` is the directory containing `<language>.traineddata` files.
    Defaults to the value resolved by `Image.OCR.Tessdata.datapath/1`.

  * `:psm` is the page-segmentation mode atom. Defaults to `:auto`. See
    `t:psm/0` for the full list.

  * `:variables` is a keyword list of `SetVariable/2` tweakables, applied
    after initialisation. Example: `[tessedit_char_whitelist: "0123456789"]`.

  ### Returns

  * `{:ok, %Image.OCR{}}` on success.

  * `{:error, %Image.OCR.LanguageError{}}` if `:locale` cannot be
    translated to a Tesseract trained-data code, or

  * `{:error, %Image.OCR.Error{}}` with reason `:invalid_options`,
    `:invalid_psm`, `:invalid_datapath`, `:invalid_variables`, `:missing_traineddata` (the
    most common failure), `:init_failed` or `:unknown_variable`.

  ### Examples

      iex> {:ok, ocr} = Image.OCR.new()
      iex> [tag] = ocr.locale
      iex> {tag.language, ocr.tesseract_language}
      {:en, "eng"}

  """
  @spec new(keyword()) :: {:ok, t()} | {:error, Error.t() | Image.OCR.LanguageError.t()}
  def new(options \\ []) do
    with {:ok, config} <- prepare(options),
         {:ok, ref} <- init(config.tesseract_language, config.datapath, config.psm_int),
         :ok <- apply_variables(ref, config.variables) do
      {:ok,
       struct!(__MODULE__,
         ref: ref,
         locale: config.locale,
         tesseract_language: config.tesseract_language,
         datapath: config.datapath,
         psm: config.psm
       )}
    end
  end

  # Validates the options of `new/1` and checks the trained data is
  # installed, without building a Tesseract instance. `Image.OCR.Pool`
  # calls it so that a misconfigured pool fails to start with an error
  # instead of starting workers that cannot initialise.
  @doc false
  @spec prepare(term()) :: {:ok, map()} | {:error, Error.t() | Image.OCR.LanguageError.t()}
  def prepare(options) do
    with {:ok, options} <- validate_options(options),
         {:ok, resolved} <- Languages.resolve(Keyword.get(options, :locale, "en")),
         tess_language = tesseract_language(resolved),
         psm = Keyword.get(options, :psm, :auto),
         {:ok, psm_int} <- psm_value(psm),
         {:ok, datapath} <- Tessdata.datapath(options),
         {:ok, variables} <- validate_variables(Keyword.get(options, :variables, [])),
         :ok <- assert_languages_installed(tess_language, datapath) do
      {:ok,
       %{
         locale: Enum.map(resolved, &elem(&1, 0)),
         tesseract_language: tess_language,
         psm: psm,
         psm_int: psm_int,
         datapath: datapath,
         variables: variables
       }}
    end
  end

  defp validate_options(options) do
    if Keyword.keyword?(options) do
      {:ok, options}
    else
      {:error, Error.exception(reason: :invalid_options, value: options)}
    end
  end

  defp psm_value(psm) do
    case Map.fetch(@psm_map, psm) do
      {:ok, psm_int} -> {:ok, psm_int}
      :error -> {:error, Error.exception(reason: :invalid_psm, value: psm)}
    end
  end

  defp validate_variables(variables) when is_list(variables) do
    if Enum.all?(variables, &variable?/1) do
      {:ok, Enum.map(variables, fn {name, value} -> {to_string(name), to_string(value)} end)}
    else
      {:error, Error.exception(reason: :invalid_variables, value: variables)}
    end
  end

  defp validate_variables(variables) do
    {:error, Error.exception(reason: :invalid_variables, value: variables)}
  end

  defp variable?({name, value}) when is_atom(name) or is_binary(name) do
    is_binary(value) or is_number(value) or (is_atom(value) and not is_nil(value))
  end

  defp variable?(_other) do
    false
  end

  defp init(language, datapath, psm_int) do
    case Nif.init_nif(language, datapath, psm_int) do
      {:ok, ref} ->
        {:ok, ref}

      {:error, :invalid_datapath} ->
        {:error, Error.exception(reason: :invalid_datapath, value: datapath)}

      {:error, _reason} ->
        value = %{language: language, datapath: datapath}
        {:error, Error.exception(reason: :init_failed, value: value)}
    end
  end

  defp tesseract_language(resolved) do
    Enum.map_join(resolved, "+", &elem(&1, 1))
  end

  @doc """
  Recognises text in `input` using `instance` and returns the result as a
  UTF-8 string.

  ### Arguments

  * `instance` is an `%Image.OCR{}` struct returned by `new/1`.

  * `input` is a `Vix.Vips.Image.t()`, a path to an image file, or a binary
    of encoded image data. See `Image.OCR.Input`.

  * `options` is reserved for future use.

  ### Returns

  * `{:ok, text}` on success, where `text` is the recognised UTF-8 string.

  * `{:error, %Image.OCR.Error{}}` if `instance` is not an `%Image.OCR{}`,
    the input cannot be loaded, or Tesseract cannot recognise it. See
    `Image.OCR.Error` for the reasons.

  ### Examples

      {:ok, ocr}  = Image.OCR.new()
      {:ok, text} = Image.OCR.read_text(ocr, "page.png")

      # Or with a Vix.Vips.Image already in memory:
      {:ok, image} = Vix.Vips.Image.new_from_file("page.png")
      {:ok, text}  = Image.OCR.read_text(ocr, image)

  """
  @spec read_text(t(), Input.t(), keyword()) :: {:ok, String.t()} | {:error, Error.t()}
  def read_text(instance, input, options \\ [])

  def read_text(%__MODULE__{ref: ref}, input, _options) do
    with {:ok, image} <- Input.to_vimage(input),
         {:ok, buf} <- Input.to_pixel_buffer(image),
         {:ok, text} <-
           Nif.recognize_nif(
             ref,
             buf.pixels,
             buf.width,
             buf.height,
             buf.bytes_per_pixel,
             buf.bytes_per_line
           )
           |> recognised() do
      {:ok, String.trim_trailing(text)}
    end
  end

  def read_text(instance, _input, _options) do
    invalid_instance(instance)
  end

  @doc """
  One-shot convenience: builds a default instance, recognises `input`, and
  returns the recognised text.

  Equivalent to `with {:ok, ocr} <- new(options), do: read_text(ocr, input)`.
  Prefer `new/1` + `read_text/3` (or `Image.OCR.Pool`) when calling more than
  once — building a fresh Tesseract instance per call is expensive.

  ### Arguments

  * `input` is any value accepted by `read_text/3`.

  * `options` is forwarded to `new/1`.

  ### Returns

  * `{:ok, text}` on success.

  * `{:error, exception}` where `exception` is any error `new/1` or
    `read_text/3` returns.

  ### Examples

      iex> {:error, error} = Image.OCR.quick_read(42)
      iex> error.reason
      :unsupported_input

  """
  @spec quick_read(Input.t(), keyword()) ::
          {:ok, String.t()} | {:error, Error.t() | Image.OCR.LanguageError.t()}
  def quick_read(input, options \\ []) do
    with {:ok, instance} <- new(options) do
      read_text(instance, input)
    end
  end

  @doc """
  Recognises `input` and returns each word with its confidence and bounding
  box.

  ### Arguments

  * `instance` is an `%Image.OCR{}` struct returned by `new/1`.

  * `input` is any value accepted by `read_text/3`.

  * `options` is reserved for future use.

  ### Returns

  * `{:ok, [word_result]}` where each entry is a map with `:text`,
    `:confidence` (0–100), and `:bbox` (`{x1, y1, x2, y2}`) keys.

  * `{:error, %Image.OCR.Error{}}` if `instance` is not an `%Image.OCR{}`,
    the input cannot be loaded, or Tesseract cannot recognise it. See
    `Image.OCR.Error` for the reasons.

  ### Examples

      iex> {:error, error} = Image.OCR.recognize(nil, "page.png")
      iex> error.reason
      :invalid_instance

  """
  @spec recognize(t(), Input.t(), keyword()) :: {:ok, [word_result()]} | {:error, Error.t()}
  def recognize(instance, input, options \\ [])

  def recognize(%__MODULE__{ref: ref}, input, _options) do
    with {:ok, image} <- Input.to_vimage(input),
         {:ok, buf} <- Input.to_pixel_buffer(image) do
      ref
      |> Nif.recognize_with_boxes_nif(
        buf.pixels,
        buf.width,
        buf.height,
        buf.bytes_per_pixel,
        buf.bytes_per_line
      )
      |> recognised()
    end
  end

  def recognize(instance, _input, _options) do
    invalid_instance(instance)
  end

  defp recognised({:ok, _result} = result) do
    result
  end

  defp recognised(error) do
    recognition_error(error)
  end

  @doc """
  Returns the linked Tesseract library version as a string.

  ### Returns

  * A string such as `"5.5.1"`.

  ### Examples

      iex> Image.OCR.tesseract_version() =~ ~r/^5\./
      true

  """
  @spec tesseract_version() :: String.t()
  def tesseract_version, do: Nif.tesseract_version_nif()

  defp assert_languages_installed(language, datapath) do
    missing =
      language
      |> String.split("+", trim: true)
      |> Enum.reject(&File.exists?(Path.join(datapath, &1 <> ".traineddata")))

    case missing do
      [] ->
        :ok

      languages ->
        value = %{languages: languages, datapath: datapath}
        {:error, Error.exception(reason: :missing_traineddata, value: value)}
    end
  end

  defp apply_variables(_ref, []) do
    :ok
  end

  defp apply_variables(ref, [{name, value} | rest]) do
    case Nif.set_variable_nif(ref, name, value) do
      :ok ->
        apply_variables(ref, rest)

      {:error, :unknown_variable} ->
        {:error, Error.exception(reason: :unknown_variable, value: {name, value})}
    end
  end

  defp recognition_error({:error, reason}) when is_atom(reason) do
    {:error, Error.exception(reason: reason)}
  end

  defp invalid_instance(instance) do
    {:error, Error.exception(reason: :invalid_instance, value: instance)}
  end
end
