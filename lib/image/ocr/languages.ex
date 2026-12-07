defmodule Image.OCR.Languages do
  @moduledoc """
  Translation between user-facing language identifiers and Tesseract's
  trained-data filename codes.

  All public `Image.OCR` and mix-task language arguments accept any of:

  * A locale, as a string, an atom or a `t:Localize.LanguageTag.t/0`:
    `"en"`, `:fr`, `"en-US"`, `"pt_BR"`, `"zh-Hant-TW"`, `"sr-Latn"`. The
    locale is validated with `Localize.LanguageTag.new/1`, which adds the
    likely subtags, so `"zh"` resolves to Simplified Chinese and `"zh-HK"`
    to Traditional Chinese exactly as CLDR defines them. Its language and
    script subtags then select the trained data; the territory is ignored,
    since Tesseract does not distinguish by territory.

  * One of Tesseract's published trained-data codes, passed through
    verbatim: `"eng"`, `"chi_sim"`, `"frk"` (German Fraktur), `"osd"`
    (orientation and script detection), `"script/Latin"`. These are matched
    before any locale, because several of them (`"frk"`, `"osd"`) are also
    valid language codes with a different meaning.

  * The name of any other trained-data file, such as a custom-trained
    `"mymodel"`, made of letters, digits and underscores, optionally
    prefixed by `script/`. Such a name is passed through, and
    `Image.OCR.new/1` reports it if the file is not installed.

  * A `+`-joined combination of any of the above: `"en+fr"`,
    `"chi_sim+eng"`.

  ## Errors

  `to_tesseract/1` returns `{:error, %Image.OCR.LanguageError{}}` for an
  identifier it cannot translate, and `to_tesseract!/1` raises it.

  """

  alias Image.OCR.LanguageError
  alias Localize.LanguageTag

  # Every trained-data code published in tesseract-ocr's `tessdata`,
  # `tessdata_best` and `tessdata_fast` repositories. These are file
  # names, not locales, and are matched exactly.
  @tesseract_codes ~w(
    afr amh ara asm aze aze_cyrl bel ben bod bos bre bul cat ceb ces
    chi_sim chi_sim_vert chi_tra chi_tra_vert chr cos cym dan dan_frak deu
    deu_frak deu_latf div dzo ell eng enm epo equ est eus fao fas fil fin
    fra frk frm fry gla gle glg grc guj hat heb hin hrv hun hye iku ind isl
    ita ita_old jav jpn jpn_vert kan kat kat_old kaz khm kir kmr kor
    kor_vert lao lat lav lit ltz mal mar mkd mlt mon mri msa mya nep nld nor
    oci ori osd pan pol por pus que ron rus san sin slk slk_frak slv snd spa
    spa_old sqi srp srp_latn sun swa swe syr tam tat tel tgk tgl tha tir ton
    tur uig ukr urd uzb uzb_cyrl vie yid yor
  )

  @tesseract_scripts ~w(
    Arabic Armenian Bengali Canadian_Aboriginal Cherokee Cyrillic Devanagari
    Ethiopic Fraktur Georgian Greek Gujarati Gurmukhi HanS HanS_vert HanT
    HanT_vert Hangul Hangul_vert Hebrew Japanese Japanese_vert Kannada Khmer
    Lao Latin Malayalam Myanmar Oriya Sinhala Syriac Tamil Telugu Thaana
    Thai Tibetan Vietnamese
  )

  @known_codes MapSet.new(@tesseract_codes ++ Enum.map(@tesseract_scripts, &("script/" <> &1)))

  # A trained-data file name that is neither a published code nor a
  # locale: letters, digits and underscores, optionally under `script/`.
  # Anything else (a path separator, `..`, a hyphen) is refused, so a
  # caller-supplied value cannot name a file outside the data directory.
  @trained_data_name ~r/\A(?:script\/)?[A-Za-z0-9_]+\z/

  # Trained data chosen by a locale's language and script subtags, for the
  # languages Tesseract trains per script. Looked up before the
  # language-only table.
  @by_language_and_script %{
    {:zh, :Hans} => "chi_sim",
    {:zh, :Hant} => "chi_tra",
    {:sr, :Cyrl} => "srp",
    {:sr, :Latn} => "srp_latn",
    {:az, :Cyrl} => "aze_cyrl",
    {:uz, :Cyrl} => "uzb_cyrl",
    {:de, :Latf} => "deu_latf"
  }

  # Trained data chosen by a locale's language subtag alone. Chinese is
  # absent on purpose: it is only ever chosen with its script.
  @by_language %{
    af: "afr",
    am: "amh",
    ar: "ara",
    as: "asm",
    az: "aze",
    be: "bel",
    bg: "bul",
    bn: "ben",
    bo: "bod",
    br: "bre",
    bs: "bos",
    ca: "cat",
    ceb: "ceb",
    chr: "chr",
    co: "cos",
    cs: "ces",
    cy: "cym",
    da: "dan",
    de: "deu",
    dv: "div",
    dz: "dzo",
    el: "ell",
    en: "eng",
    enm: "enm",
    eo: "epo",
    es: "spa",
    et: "est",
    eu: "eus",
    fa: "fas",
    fi: "fin",
    fil: "fil",
    fo: "fao",
    fr: "fra",
    frm: "frm",
    fy: "fry",
    ga: "gle",
    gd: "gla",
    gl: "glg",
    grc: "grc",
    gu: "guj",
    he: "heb",
    hi: "hin",
    hr: "hrv",
    ht: "hat",
    hu: "hun",
    hy: "hye",
    id: "ind",
    is: "isl",
    it: "ita",
    iu: "iku",
    ja: "jpn",
    jv: "jav",
    ka: "kat",
    kk: "kaz",
    km: "khm",
    kn: "kan",
    ko: "kor",
    ku: "kmr",
    ky: "kir",
    la: "lat",
    lb: "ltz",
    lo: "lao",
    lt: "lit",
    lv: "lav",
    mi: "mri",
    mk: "mkd",
    ml: "mal",
    mn: "mon",
    mr: "mar",
    ms: "msa",
    mt: "mlt",
    my: "mya",
    nb: "nor",
    ne: "nep",
    nl: "nld",
    nn: "nor",
    no: "nor",
    oc: "oci",
    or: "ori",
    pa: "pan",
    pl: "pol",
    ps: "pus",
    pt: "por",
    qu: "que",
    ro: "ron",
    ru: "rus",
    sa: "san",
    sd: "snd",
    si: "sin",
    sk: "slk",
    sl: "slv",
    sq: "sqi",
    sr: "srp",
    su: "sun",
    sv: "swe",
    sw: "swa",
    syr: "syr",
    ta: "tam",
    te: "tel",
    tg: "tgk",
    th: "tha",
    ti: "tir",
    tl: "fil",
    to: "ton",
    tr: "tur",
    tt: "tat",
    ug: "uig",
    uk: "ukr",
    ur: "urd",
    uz: "uzb",
    vi: "vie",
    yi: "yid",
    yo: "yor"
  }

  @reverse for {language, code} <- @by_language,
               language not in [:nb, :nn, :tl],
               into: %{},
               do: {code, Atom.to_string(language)}

  @typedoc """
  One component of a language identifier once resolved: a validated
  `t:Localize.LanguageTag.t/0` for a locale, or the trained-data code for
  a component given as one.
  """
  @type component :: LanguageTag.t() | String.t()

  @doc """
  Translates a user-supplied language identifier to the corresponding
  Tesseract trained-data code (the basename of the `.traineddata` file).

  Compound `+`-joined identifiers are translated component-wise, and the
  first component that cannot be translated is reported.

  ### Arguments

  * `code` is a string, an atom or a `t:Localize.LanguageTag.t/0`
    describing one or more languages. See the moduledoc for the accepted
    forms.

  ### Returns

  * `{:ok, tesseract_code}` where `tesseract_code` is a string such as
    `"eng"`, `"chi_sim+eng"` or `"frk"`, or

  * `{:error, %Image.OCR.LanguageError{}}` when a locale's language has
    no Tesseract trained data, or the identifier is not a locale, a
    trained-data name or a `+`-joined combination of them.

  ### Examples

      iex> Image.OCR.Languages.to_tesseract(:en)
      {:ok, "eng"}

      iex> Image.OCR.Languages.to_tesseract("zh-HK")
      {:ok, "chi_tra"}

      iex> Image.OCR.Languages.to_tesseract("en+fr")
      {:ok, "eng+fra"}

      iex> Image.OCR.Languages.to_tesseract("frk")
      {:ok, "frk"}

      iex> {:error, error} = Image.OCR.Languages.to_tesseract("qtz")
      iex> error.reason
      :no_mapping

  """
  @spec to_tesseract(atom() | String.t() | LanguageTag.t()) ::
          {:ok, String.t()} | {:error, LanguageError.t()}
  def to_tesseract(code) do
    case resolve(code) do
      {:ok, resolved} -> {:ok, join_codes(resolved)}
      {:error, _exception} = error -> error
    end
  end

  @doc """
  Translates a user-supplied language identifier to the corresponding
  Tesseract trained-data code, raising on failure.

  ### Arguments

  * `code` is a string, an atom or a `t:Localize.LanguageTag.t/0`
    describing one or more languages. See the moduledoc for the accepted
    forms.

  ### Returns

  * The Tesseract trained-data code, such as `"eng"` or `"chi_sim+eng"`.

  * Raises `Image.OCR.LanguageError` when `to_tesseract/1` would return an
    error.

  ### Examples

      iex> Image.OCR.Languages.to_tesseract!("sr-Latn")
      "srp_latn"

  """
  @spec to_tesseract!(atom() | String.t() | LanguageTag.t()) :: String.t() | no_return()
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

  # Whether `name` is a well-formed trained-data file name: letters,
  # digits and underscores, optionally under `script/`. Such a name cannot
  # reach outside the trained-data directory.
  @doc false
  @spec trained_data_name?(term()) :: boolean()
  def trained_data_name?(name) when is_binary(name) do
    Regex.match?(@trained_data_name, name)
  end

  def trained_data_name?(_name) do
    false
  end

  # Resolves an identifier into `{component, tesseract_code}` pairs, one
  # per `+`-joined component, for `Image.OCR.new/1` to record.
  @doc false
  @spec resolve(term()) :: {:ok, [{component(), String.t()}, ...]} | {:error, LanguageError.t()}
  def resolve(%LanguageTag{} = tag) do
    case tesseract_code_for(tag) do
      {:ok, tesseract_code} -> {:ok, [{tag, tesseract_code}]}
      :error -> {:error, LanguageError.exception(locale: tag, reason: :no_mapping)}
    end
  end

  def resolve(code) when is_atom(code) and code not in [nil, true, false, :""] do
    resolve(Atom.to_string(code))
  end

  def resolve(code) when is_binary(code) do
    case String.split(code, "+", trim: true) do
      [] ->
        {:error, LanguageError.exception(locale: code, reason: :invalid)}

      [_ | _] = components ->
        resolve_all(components)
    end
  end

  def resolve(code) do
    {:error, LanguageError.exception(locale: code, reason: :invalid)}
  end

  defp resolve_all(components) do
    components
    |> Enum.reduce_while({:ok, []}, &resolve_component/2)
    |> reverse_resolved()
  end

  defp resolve_component(component, {:ok, resolved}) do
    case resolve_one(component) do
      {:ok, pair} -> {:cont, {:ok, [pair | resolved]}}
      {:error, _exception} = error -> {:halt, error}
    end
  end

  defp reverse_resolved({:ok, resolved}) do
    {:ok, Enum.reverse(resolved)}
  end

  defp reverse_resolved(error) do
    error
  end

  defp join_codes(resolved) do
    Enum.map_join(resolved, "+", fn {_component, tesseract_code} -> tesseract_code end)
  end

  # A published trained-data code wins over a locale of the same spelling,
  # then a locale, then any other well-formed trained-data name.
  defp resolve_one(component) do
    if MapSet.member?(@known_codes, component) do
      {:ok, {component, component}}
    else
      resolve_name(component)
    end
  end

  # A `.` or an `@` is in no BCP 47 tag and in no trained-data name, but
  # Localize reads it as the codeset or modifier of a POSIX locale value, so
  # "my_model.traineddata" would be Burmese. Such a name is refused, as it
  # always was, by the trained-data name check.
  defp resolve_name(component) do
    if String.contains?(component, [".", "@"]) do
      resolve_trained_data_name(component)
    else
      resolve_locale(component)
    end
  end

  defp resolve_locale(component) do
    case LanguageTag.new(component) do
      {:ok, tag} -> resolve_tag(tag, component)
      {:error, _reason} -> resolve_trained_data_name(component)
    end
  end

  defp resolve_tag(tag, component) do
    case tesseract_code_for(tag) do
      {:ok, tesseract_code} -> {:ok, {tag, tesseract_code}}
      :error -> {:error, LanguageError.exception(locale: component, reason: :no_mapping)}
    end
  end

  defp resolve_trained_data_name(component) do
    if trained_data_name?(component) do
      {:ok, {component, component}}
    else
      {:error, LanguageError.exception(locale: component, reason: :invalid)}
    end
  end

  defp tesseract_code_for(%LanguageTag{language: language, script: script}) do
    case Map.fetch(@by_language_and_script, {language, script}) do
      {:ok, tesseract_code} -> {:ok, tesseract_code}
      :error -> Map.fetch(@by_language, language)
    end
  end
end
