defmodule Image.OCR.LanguageError do
  @moduledoc """
  Exception returned when a language identifier cannot be translated to a
  Tesseract trained-data code.

  It is returned, never raised, by `Image.OCR.Languages.to_tesseract/1` and
  `Image.OCR.new/1`, and raised by `Image.OCR.Languages.to_tesseract!/1`.

  ### Fields

  * `:locale` is the identifier that could not be translated.

  * `:reason` is one of:

    * `:ambiguous` — a Chinese locale with no script subtag.

    * `:unknown` — a two-letter code that is not a known ISO 639-1 code.

    * `:unparseable` — a hyphenated identifier that is not a valid BCP-47
      tag.

    * `:no_mapping` — a valid BCP-47 tag whose language has no Tesseract
      trained data.

    * `:localize_required` — a BCP-47 tag that only the optional
      `:localize` dependency can parse.

    * `:invalid` — a value that is not a non-empty string or atom.

  * `:message` is a human-readable description.

  """

  defexception [:locale, :reason, :message]

  @type reason ::
          :ambiguous | :unknown | :unparseable | :no_mapping | :localize_required | :invalid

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

  defp message(:ambiguous, locale) do
    "ambiguous Chinese locale #{inspect(locale)} — use \"zh-Hans\" (Simplified) " <>
      "or \"zh-Hant\" (Traditional)"
  end

  defp message(:unknown, locale) do
    "unknown ISO 639-1 locale: #{inspect(locale)}"
  end

  defp message(:unparseable, locale) do
    "unparseable BCP-47 locale: #{inspect(locale)}"
  end

  defp message(:no_mapping, locale) do
    "no Tesseract trained-data mapping for locale #{inspect(locale)}"
  end

  defp message(:localize_required, locale) do
    "unknown BCP-47 locale: #{inspect(locale)}. Add the optional `:localize` " <>
      "dependency for full BCP-47 support."
  end

  defp message(:invalid, locale) do
    "invalid language identifier: #{inspect(locale)}. Expected a non-empty string or atom."
  end
end
