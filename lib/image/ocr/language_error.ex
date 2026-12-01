defmodule Image.OCR.LanguageError do
  @moduledoc """
  Exception returned when a language identifier cannot be translated to a
  Tesseract trained-data code.

  It is returned, never raised, by `Image.OCR.Languages.to_tesseract/1` and
  `Image.OCR.new/1`, and raised by `Image.OCR.Languages.to_tesseract!/1`.

  ### Fields

  * `:locale` is the identifier that could not be translated.

  * `:reason` is one of:

    * `:no_mapping` — a valid locale whose language has no Tesseract
      trained data.

    * `:invalid` — a value that is not a locale, a trained-data name or a
      `+`-joined combination of them.

  * `:message` is a human-readable description.

  """

  defexception [:locale, :reason, :message]

  @type reason :: :no_mapping | :invalid

  @type t :: %__MODULE__{locale: term(), reason: reason(), message: String.t()}

  @impl true
  def exception(options) do
    locale = Keyword.get(options, :locale)
    reason = Keyword.get(options, :reason, :invalid)

    struct!(__MODULE__,
      locale: locale,
      reason: reason,
      message: Keyword.get_lazy(options, :message, fn -> message(reason, locale) end)
    )
  end

  defp message(:no_mapping, locale) do
    "no Tesseract trained-data mapping for locale #{inspect(locale)}"
  end

  defp message(:invalid, locale) do
    "invalid language identifier: #{inspect(locale)}. Expected a locale, a trained-data " <>
      "name, or a +-joined combination of them."
  end
end
