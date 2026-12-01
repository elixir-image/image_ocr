defmodule Image.OCR.Languages do
  @moduledoc """
  Translation between user-facing language identifiers and Tesseract's
  trained-data filename codes.

  All public `Image.OCR` and mix-task language arguments accept any of:

  * An ISO 639-1 two-letter code, as a string or atom: `"en"`, `:en`,
    `"fr"`, `:de`.

  * A BCP-47 tag for region- or script-specific variants where ISO 639-1
    alone is ambiguous: `"zh-Hans"`, `"zh-Hant"`, `"sr-Latn"`,
    `"az-Cyrl"`.

  * A Tesseract trained-data code passed through verbatim, for languages or
    artefacts ISO 639-1 cannot express: `"eng"`, `"chi_sim"`, `"frk"`
    (German Fraktur), `"osd"` (orientation/script detection),
    `"script/Latin"`.

  * A `+`-joined combination of any of the above: `"en+fr"`, `"chi_sim+eng"`.

  ## Ambiguous codes

  ISO 639-1 `zh` does not specify a script and is rejected — use `"zh-Hans"`
  for Simplified Chinese or `"zh-Hant"` for Traditional Chinese.

  ## Errors

  `to_tesseract/1` returns `{:error, %Image.OCR.LanguageError{}}` for an
  identifier it cannot translate, and `to_tesseract!/1` raises it.

  """

  alias Image.OCR.LanguageError

  # Unambiguous ISO 639-1 → Tesseract code mappings.
  @iso639_1 %{
    "af" => "afr",
    "am" => "amh",
    "ar" => "ara",
    "as" => "asm",
    "az" => "aze",
    "be" => "bel",
    "bg" => "bul",
    "bn" => "ben",
    "bo" => "bod",
    "bs" => "bos",
    "ca" => "cat",
    "cs" => "ces",
    "cy" => "cym",
    "da" => "dan",
    "de" => "deu",
    "dz" => "dzo",
    "el" => "ell",
    "en" => "eng",
    "eo" => "epo",
    "es" => "spa",
    "et" => "est",
    "eu" => "eus",
    "fa" => "fas",
    "fi" => "fin",
    "fr" => "fra",
    "ga" => "gle",
    "gd" => "gla",
    "gl" => "glg",
    "gu" => "guj",
    "he" => "heb",
    "hi" => "hin",
    "hr" => "hrv",
    "hu" => "hun",
    "hy" => "hye",
    "id" => "ind",
    "is" => "isl",
    "it" => "ita",
    "iu" => "iku",
    "ja" => "jpn",
    "jv" => "jav",
    "ka" => "kat",
    "kk" => "kaz",
    "km" => "khm",
    "kn" => "kan",
    "ko" => "kor",
    "ku" => "kur",
    "ky" => "kir",
    "la" => "lat",
    "lo" => "lao",
    "lt" => "lit",
    "lv" => "lav",
    "mk" => "mkd",
    "ml" => "mal",
    "mn" => "mon",
    "mr" => "mar",
    "ms" => "msa",
    "mt" => "mlt",
    "my" => "mya",
    "ne" => "nep",
    "nl" => "nld",
    "no" => "nor",
    "or" => "ori",
    "pa" => "pan",
    "pl" => "pol",
    "ps" => "pus",
    "pt" => "por",
    "ro" => "ron",
    "ru" => "rus",
    "si" => "sin",
    "sk" => "slk",
    "sl" => "slv",
    "sq" => "sqi",
    "sr" => "srp",
    "sv" => "swe",
    "sw" => "swa",
    "ta" => "tam",
    "te" => "tel",
    "tg" => "tgk",
    "th" => "tha",
    "ti" => "tir",
    "tk" => "tuk",
    "tl" => "tgl",
    "tr" => "tur",
    "ug" => "uig",
    "uk" => "ukr",
    "ur" => "urd",
    "uz" => "uzb",
    "vi" => "vie",
    "yi" => "yid",
    "yo" => "yor"
  }

  # BCP-47 region/script tags for cases where ISO 639-1 alone is ambiguous.
  @bcp47 %{
    "zh-Hans" => "chi_sim",
    "zh-CN" => "chi_sim",
    "zh-Hant" => "chi_tra",
    "zh-TW" => "chi_tra",
    "zh-HK" => "chi_tra",
    "sr-Cyrl" => "srp",
    "sr-Latn" => "srp_latn",
    "az-Cyrl" => "aze_cyrl",
    "uz-Cyrl" => "uzb_cyrl"
  }

  @reverse for {k, v} <- @iso639_1, into: %{}, do: {v, k}

  @doc """
  Translates a user-supplied language identifier to the corresponding
  Tesseract trained-data code (the basename of the `.traineddata` file).

  Compound `+`-joined identifiers are translated component-wise, and the
  first component that cannot be translated is reported.

  ### Arguments

  * `code` is a string or atom describing one or more languages. See the
    moduledoc for the accepted forms.

  ### Returns

  * `{:ok, tesseract_code}` where `tesseract_code` is a string such as
    `"eng"`, `"chi_sim+eng"` or `"frk"`, or

  * `{:error, %Image.OCR.LanguageError{}}` when the identifier is
    ambiguous, unknown, unparseable, has no Tesseract mapping, or is not a
    non-empty string or atom.

  ### Examples

      iex> Image.OCR.Languages.to_tesseract(:en)
      {:ok, "eng"}

      iex> Image.OCR.Languages.to_tesseract("zh-Hans")
      {:ok, "chi_sim"}

      iex> Image.OCR.Languages.to_tesseract("en+fr")
      {:ok, "eng+fra"}

      iex> Image.OCR.Languages.to_tesseract("frk")
      {:ok, "frk"}

      iex> {:error, error} = Image.OCR.Languages.to_tesseract("zh")
      iex> error.reason
      :ambiguous

  """
  @spec to_tesseract(atom() | String.t()) :: {:ok, String.t()} | {:error, LanguageError.t()}
  def to_tesseract(:"" = code) do
    {:error, LanguageError.exception(locale: code, reason: :invalid)}
  end

  def to_tesseract(code) when is_atom(code) and not is_nil(code) and not is_boolean(code) do
    to_tesseract(Atom.to_string(code))
  end

  def to_tesseract(code) when is_binary(code) do
    case String.split(code, "+", trim: true) do
      [] ->
        {:error, LanguageError.exception(locale: code, reason: :invalid)}

      [_ | _] = components ->
        translate_all(components)
    end
  end

  def to_tesseract(code) do
    {:error, LanguageError.exception(locale: code, reason: :invalid)}
  end

  @doc """
  Translates a user-supplied language identifier to the corresponding
  Tesseract trained-data code, raising on failure.

  ### Arguments

  * `code` is a string or atom describing one or more languages. See the
    moduledoc for the accepted forms.

  ### Returns

  * The Tesseract trained-data code, such as `"eng"` or `"chi_sim+eng"`.

  * Raises `Image.OCR.LanguageError` when `to_tesseract/1` would return an
    error.

  ### Examples

      iex> Image.OCR.Languages.to_tesseract!("sr-Latn")
      "srp_latn"

  """
  @spec to_tesseract!(atom() | String.t()) :: String.t() | no_return()
  def to_tesseract!(code) do
    case to_tesseract(code) do
      {:ok, tesseract_code} -> tesseract_code
      {:error, exception} -> raise exception
    end
  end

  @doc """
  Inverse of `to_tesseract/1`: returns the ISO 639-1 code for a Tesseract
  trained-data code when one exists, otherwise the input unchanged.

  ### Arguments

  * `tess_code` is a Tesseract trained-data code such as `"eng"`.

  ### Returns

  * The ISO 639-1 code, or `tess_code` unchanged when there is none.

  ### Examples

      iex> Image.OCR.Languages.from_tesseract("eng")
      "en"

      iex> Image.OCR.Languages.from_tesseract("frk")
      "frk"

  """
  @spec from_tesseract(String.t()) :: String.t()
  def from_tesseract(tess_code) when is_binary(tess_code) do
    Map.get(@reverse, tess_code, tess_code)
  end

  @doc false
  def known_iso639_1 do
    Map.keys(@iso639_1)
  end

  @doc false
  def known_bcp47 do
    Map.keys(@bcp47)
  end

  defp translate_all(components) do
    components
    |> Enum.reduce_while({:ok, []}, &translate_component/2)
    |> join_components()
  end

  defp translate_component(component, {:ok, translated}) do
    case translate_one(component) do
      {:ok, tesseract_code} -> {:cont, {:ok, [tesseract_code | translated]}}
      {:error, _exception} = error -> {:halt, error}
    end
  end

  defp join_components({:ok, translated}) do
    {:ok,
     translated
     |> Enum.reverse()
     |> Enum.join("+")}
  end

  defp join_components(error) do
    error
  end

  defp translate_one(code) do
    cond do
      Map.has_key?(@bcp47, code) ->
        Map.fetch(@bcp47, code)

      Map.has_key?(@iso639_1, code) ->
        Map.fetch(@iso639_1, code)

      String.contains?(code, "-") ->
        translate_bcp47(code)

      String.length(code) == 2 ->
        translate_unknown_two_letter(code)

      true ->
        # Tesseract code (eng, chi_sim, frk, osd, script/Latin, …) — pass
        # through unchanged.
        {:ok, code}
    end
  end

  defp translate_unknown_two_letter("zh" = code) do
    {:error, LanguageError.exception(locale: code, reason: :ambiguous)}
  end

  defp translate_unknown_two_letter(code) do
    {:error, LanguageError.exception(locale: code, reason: :unknown)}
  end

  # ----------------------------------------------------------------------
  # BCP-47 fallback — compile-fenced on the optional `:localize` dependency.
  # When Localize is available we accept any BCP-47 locale (e.g. "en-US",
  # "fr-CA", "zh-Hans-CN", "sr-Latn-RS"), parse it with
  # `Localize.LanguageTag.parse/1`, and resolve the right Tesseract code
  # from the language + script subtags. Without Localize we only know the
  # short table at the top of this module.
  # ----------------------------------------------------------------------

  if Code.ensure_loaded?(Localize.LanguageTag) do
    @doc false
    def localize_available? do
      true
    end

    defp translate_bcp47(code) do
      case Localize.LanguageTag.parse(code) do
        {:ok, %Localize.LanguageTag{language: language, script: script}} ->
          compose_from_subtags(language, script, code)

        {:error, _reason} ->
          {:error, LanguageError.exception(locale: code, reason: :unparseable)}
      end
    end

    # Map (language, script) atoms returned by Localize into a Tesseract code.
    # When script is required to disambiguate (zh, sr, az, uz) we use it;
    # otherwise we fall back to the language portion alone.
    defp compose_from_subtags(:zh, :Hans, _code) do
      {:ok, "chi_sim"}
    end

    defp compose_from_subtags(:zh, :Hant, _code) do
      {:ok, "chi_tra"}
    end

    defp compose_from_subtags(:zh, nil, code) do
      {:error, LanguageError.exception(locale: code, reason: :ambiguous)}
    end

    defp compose_from_subtags(:sr, :Latn, _code) do
      {:ok, "srp_latn"}
    end

    defp compose_from_subtags(:sr, :Cyrl, _code) do
      {:ok, "srp"}
    end

    defp compose_from_subtags(:az, :Cyrl, _code) do
      {:ok, "aze_cyrl"}
    end

    defp compose_from_subtags(:uz, :Cyrl, _code) do
      {:ok, "uzb_cyrl"}
    end

    defp compose_from_subtags(language, _script, code) when is_atom(language) do
      case Map.fetch(@iso639_1, Atom.to_string(language)) do
        {:ok, tess_code} ->
          {:ok, tess_code}

        :error ->
          {:error, LanguageError.exception(locale: code, reason: :no_mapping)}
      end
    end
  else
    @doc false
    def localize_available? do
      false
    end

    defp translate_bcp47(code) do
      {:error, LanguageError.exception(locale: code, reason: :localize_required)}
    end
  end
end
