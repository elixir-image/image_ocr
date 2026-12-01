defmodule Image.OCR.Error do
  @moduledoc """
  Exception returned by `Image.OCR`, `Image.OCR.Input` and `Image.OCR.Pool`
  when an instance cannot be built or an image cannot be recognised.

  It is returned, never raised. A language identifier that cannot be
  translated returns `Image.OCR.LanguageError` instead.

  ### Fields

  * `:reason` is an atom naming what failed:

    * `:invalid_options` — the options are not a keyword list. `:value`
      is the given options.

    * `:invalid_pool_option` — an `Image.OCR.Pool` or
      `Image.OCR.Supervisor` option is missing or invalid. `:value` is
      `{name, value}`.

    * `:invalid_psm` — `:psm` is not a page-segmentation mode. `:value` is
      the given mode.

    * `:invalid_datapath` — `:datapath` is not a string, or Tesseract
      cannot use it. `:value` is the given path.

    * `:missing_traineddata` — a trained-data file is not installed.
      `:value` is `%{languages: [String.t()], datapath: String.t()}`.

    * `:invalid_variables` — `:variables` is not a keyword list of
      string-convertible values. `:value` is the given variables.

    * `:unknown_variable` — Tesseract has no variable of that name.
      `:value` is `{name, value}`.

    * `:init_failed` — Tesseract could not initialise. `:value` is
      `%{language: String.t(), datapath: String.t()}`.

    * `:invalid_instance` — the first argument is not an `%Image.OCR{}`.
      `:value` is the given argument.

    * `:unsupported_input` — the input is not an image, a path or an
      encoded image binary. `:value` is the given input.

    * `:image_load_failed` — libvips could not load the image. `:value` is
      the libvips error message.

    * `:image_processing_failed` — libvips could not convert the image to
      an 8-bit buffer. `:value` is the libvips error message.

    * `:unsupported_band_count` — the image has no bands Tesseract can
      read. `:value` is the band count.

    * `:invalid_image_geometry`, `:insufficient_pixel_data` or
      `:recognition_failed` — Tesseract rejected the pixel buffer or could
      not recognise it. `:value` is `nil`.

    * `:download_failed` — trained data could not be downloaded. `:value`
      is `%{url: String.t(), status: integer()}` for an HTTP error status,
      or `%{url: String.t(), error: term()}` when the request failed.

  * `:value` is the value that caused the error, as described above.

  * `:message` is a human-readable description.

  """

  defexception [:reason, :value, :message]

  @type reason ::
          :invalid_options
          | :invalid_pool_option
          | :invalid_psm
          | :invalid_datapath
          | :missing_traineddata
          | :invalid_variables
          | :unknown_variable
          | :init_failed
          | :invalid_instance
          | :unsupported_input
          | :image_load_failed
          | :image_processing_failed
          | :unsupported_band_count
          | :invalid_image_geometry
          | :insufficient_pixel_data
          | :recognition_failed
          | :download_failed

  @type t :: %__MODULE__{reason: reason(), value: term(), message: String.t()}

  @impl true
  def exception(options) do
    reason = Keyword.get(options, :reason)
    value = Keyword.get(options, :value)

    struct!(__MODULE__,
      reason: reason,
      value: value,
      message: Keyword.get_lazy(options, :message, fn -> message(reason, value) end)
    )
  end

  defp message(:invalid_options, options) do
    "invalid options #{inspect(options)}. Expected a keyword list"
  end

  defp message(:invalid_pool_option, {name, value}) do
    "invalid pool option #{inspect(name)}: #{inspect(value)}"
  end

  defp message(:invalid_psm, psm) do
    "invalid :psm #{inspect(psm)}. See Image.OCR.psm/0 for the page-segmentation modes"
  end

  defp message(:invalid_datapath, datapath) do
    "invalid :datapath #{inspect(datapath)}. Expected a directory of .traineddata files"
  end

  defp message(:missing_traineddata, %{languages: languages, datapath: datapath}) do
    "trained data for #{Enum.join(languages, ", ")} is not installed in #{datapath}. " <>
      "Install it with mix image.ocr.tessdata.add"
  end

  defp message(:invalid_variables, variables) do
    "invalid :variables #{inspect(variables)}. Expected a keyword list of strings, " <>
      "atoms or numbers"
  end

  defp message(:unknown_variable, {name, _value}) do
    "Tesseract has no variable named #{inspect(name)}"
  end

  defp message(:init_failed, %{language: language, datapath: datapath}) do
    "Tesseract could not initialise #{inspect(language)} from #{datapath}"
  end

  defp message(:invalid_instance, instance) do
    "expected an %Image.OCR{} instance, got #{inspect(instance)}"
  end

  defp message(:unsupported_input, input) do
    "unsupported input #{inspect(input, limit: 5, printable_limit: 64)}. Expected a " <>
      "Vix.Vips.Image, a path or an encoded image binary"
  end

  defp message(:image_load_failed, detail) do
    "the image could not be loaded: #{detail}"
  end

  defp message(:image_processing_failed, detail) do
    "the image could not be converted for recognition: #{detail}"
  end

  defp message(:unsupported_band_count, bands) do
    "an image with #{inspect(bands)} bands cannot be recognised"
  end

  defp message(:download_failed, %{url: url, status: status}) do
    "downloading #{url} failed with HTTP status #{status}"
  end

  defp message(:download_failed, %{url: url, error: error}) do
    "downloading #{url} failed: #{inspect(error)}"
  end

  defp message(reason, _value) do
    "Tesseract failed: #{reason}"
  end
end
