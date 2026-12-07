defmodule Image.OCR.LanguagesTest do
  use ExUnit.Case, async: true

  doctest Image.OCR.Languages

  alias Image.OCR.{LanguageError, Languages}

  describe "to_tesseract/1 with a locale" do
    test "translates a language subtag, as a string or an atom" do
      assert Languages.to_tesseract("en") == {:ok, "eng"}
      assert Languages.to_tesseract("fr") == {:ok, "fra"}
      assert Languages.to_tesseract("de") == {:ok, "deu"}
      assert Languages.to_tesseract("ja") == {:ok, "jpn"}
      assert Languages.to_tesseract(:en) == {:ok, "eng"}
      assert Languages.to_tesseract(:fr) == {:ok, "fra"}
    end

    test "selects trained data that exists for Kurdish and Tagalog" do
      assert Languages.to_tesseract("ku") == {:ok, "kmr"}
      assert Languages.to_tesseract("tl") == {:ok, "fil"}
      assert Languages.to_tesseract("fil") == {:ok, "fil"}
    end

    test "ignores the territory" do
      assert Languages.to_tesseract("en-US") == {:ok, "eng"}
      assert Languages.to_tesseract("fr-CA") == {:ok, "fra"}
      assert Languages.to_tesseract("pt-BR") == {:ok, "por"}
    end

    test "accepts POSIX and other canonicalisable forms" do
      assert Languages.to_tesseract("pt_BR") == {:ok, "por"}
      assert Languages.to_tesseract("EN-us") == {:ok, "eng"}
      assert Languages.to_tesseract("iw") == {:ok, "heb"}
    end

    test "chooses the script from the explicit subtag" do
      assert Languages.to_tesseract("zh-Hans") == {:ok, "chi_sim"}
      assert Languages.to_tesseract("zh-Hant") == {:ok, "chi_tra"}
      assert Languages.to_tesseract("zh-Hans-CN") == {:ok, "chi_sim"}
      assert Languages.to_tesseract("zh-Hant-TW") == {:ok, "chi_tra"}
      assert Languages.to_tesseract("sr-Latn") == {:ok, "srp_latn"}
      assert Languages.to_tesseract("sr-Cyrl") == {:ok, "srp"}
      assert Languages.to_tesseract("sr-Latn-RS") == {:ok, "srp_latn"}
      assert Languages.to_tesseract("az-Cyrl") == {:ok, "aze_cyrl"}
      assert Languages.to_tesseract("uz-Cyrl") == {:ok, "uzb_cyrl"}
    end

    test "chooses the script CLDR's likely subtags give" do
      assert Languages.to_tesseract("zh") == {:ok, "chi_sim"}
      assert Languages.to_tesseract("zh-CN") == {:ok, "chi_sim"}
      assert Languages.to_tesseract("zh-TW") == {:ok, "chi_tra"}
      assert Languages.to_tesseract("zh-HK") == {:ok, "chi_tra"}
      assert Languages.to_tesseract("sr") == {:ok, "srp"}
      assert Languages.to_tesseract("az") == {:ok, "aze"}
      assert Languages.to_tesseract("uz") == {:ok, "uzb"}
    end

    test "accepts a language tag" do
      tag = Localize.LanguageTag.new!("zh-TW")
      assert Languages.to_tesseract(tag) == {:ok, "chi_tra"}
    end

    test "rejects a valid locale with no trained data" do
      # `qaa`–`qtz` is the private-use language range: valid, but with no
      # trained data.
      for code <- ["qtz-AA", "qaa-XX", "qtz"] do
        assert {:error, %LanguageError{reason: :no_mapping, locale: ^code} = error} =
                 Languages.to_tesseract(code)

        assert Exception.message(error) =~ "no Tesseract trained-data mapping"
      end
    end

    test "rejects a language tag with no trained data" do
      tag = Localize.LanguageTag.new!("qtz")

      assert {:error, %LanguageError{reason: :no_mapping, locale: ^tag}} =
               Languages.to_tesseract(tag)
    end
  end

  describe "to_tesseract/1 with a trained-data name" do
    test "passes Tesseract's published codes through" do
      for code <- ["eng", "chi_sim", "chi_tra_vert", "deu_latf", "osd", "equ", "script/Latin"] do
        assert Languages.to_tesseract(code) == {:ok, code}
      end
    end

    test "prefers a published code over a language of the same spelling" do
      # `frk` is Frankish and `osd` Ossetic (Digor) as language codes.
      assert Languages.to_tesseract("frk") == {:ok, "frk"}
      assert Languages.to_tesseract("osd") == {:ok, "osd"}
      assert Languages.to_tesseract("enm") == {:ok, "enm"}
    end

    test "passes any other well-formed name through" do
      for code <- ["mymodel", "my_model_2", "qq", "script/MyScript"] do
        assert Languages.to_tesseract(code) == {:ok, code}
      end
    end

    test "rejects a name that could reach outside the data directory" do
      for code <- ["../eng", "/etc/passwd", "a/b", "script/../eng", "eng.traineddata"] do
        assert {:error, %LanguageError{reason: :invalid, locale: ^code}} =
                 Languages.to_tesseract(code)
      end
    end

    test "rejects a name Localize would read as a POSIX locale value" do
      for code <- ["my_model.traineddata", "en_US.UTF-8", "de_DE@euro", "fra.x"] do
        assert {:error, %LanguageError{reason: :invalid, locale: ^code}} =
                 Languages.to_tesseract(code)
      end
    end
  end

  describe "to_tesseract/1 with a compound identifier" do
    test "translates each component" do
      assert Languages.to_tesseract("en+fr") == {:ok, "eng+fra"}
      assert Languages.to_tesseract("zh-Hans+en") == {:ok, "chi_sim+eng"}
      assert Languages.to_tesseract("eng+frk") == {:ok, "eng+frk"}
    end

    test "reports the first component that fails" do
      assert {:error, %LanguageError{reason: :no_mapping, locale: "qtz"}} =
               Languages.to_tesseract("en+qtz+qq-XX")
    end
  end

  describe "to_tesseract/1 with invalid input" do
    test "rejects hyphenated identifiers that are not locales" do
      for code <- ["qq-XX", "en-", "-en", "e-n-g-l-i-s-h-x"] do
        assert {:error, %LanguageError{reason: :invalid, locale: ^code}} =
                 Languages.to_tesseract(code)
      end
    end

    test "rejects values that are not a non-empty string, atom or tag" do
      for code <- [nil, true, false, :"", "", "+", "++", 42, 1.5, [], %{}, {"en"}, ~c"en"] do
        assert {:error, %LanguageError{reason: :invalid, locale: ^code}} =
                 Languages.to_tesseract(code)
      end
    end

    test "tolerates an over-long string" do
      code = String.duplicate("a", 10_000)
      assert Languages.to_tesseract(code) == {:ok, code}

      long_tag = "en-" <> String.duplicate("x", 10_000)
      assert {:error, %LanguageError{reason: :invalid}} = Languages.to_tesseract(long_tag)
    end
  end

  describe "to_tesseract!/1" do
    test "returns the Tesseract code" do
      assert Languages.to_tesseract!("en+fr") == "eng+fra"
    end

    test "raises Image.OCR.LanguageError" do
      assert_raise LanguageError, ~r/no Tesseract trained-data mapping/, fn ->
        Languages.to_tesseract!("qtz")
      end

      # Through a comprehension, so the type checker does not reject the
      # deliberately wrong argument.
      for code <- [nil] do
        assert_raise LanguageError, ~r/invalid language identifier/, fn ->
          Languages.to_tesseract!(code)
        end
      end
    end
  end

  describe "from_tesseract/1" do
    test "returns ISO 639-1 when known" do
      assert Languages.from_tesseract("eng") == "en"
      assert Languages.from_tesseract("fra") == "fr"
      assert Languages.from_tesseract("jpn") == "ja"
      assert Languages.from_tesseract("nor") == "no"
      assert Languages.from_tesseract("fil") == "fil"
    end

    test "passes unknown codes through unchanged" do
      assert Languages.from_tesseract("frk") == "frk"
      assert Languages.from_tesseract("chi_sim") == "chi_sim"
      assert Languages.from_tesseract("osd") == "osd"
    end
  end
end
