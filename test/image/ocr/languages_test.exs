defmodule Image.OCR.LanguagesTest do
  use ExUnit.Case, async: true

  doctest Image.OCR.Languages

  alias Image.OCR.{LanguageError, Languages}

  describe "to_tesseract/1" do
    test "translates ISO 639-1 strings" do
      assert Languages.to_tesseract("en") == {:ok, "eng"}
      assert Languages.to_tesseract("fr") == {:ok, "fra"}
      assert Languages.to_tesseract("de") == {:ok, "deu"}
      assert Languages.to_tesseract("ja") == {:ok, "jpn"}
    end

    test "translates ISO 639-1 atoms" do
      assert Languages.to_tesseract(:en) == {:ok, "eng"}
      assert Languages.to_tesseract(:fr) == {:ok, "fra"}
    end

    test "translates BCP-47 region/script tags" do
      assert Languages.to_tesseract("zh-Hans") == {:ok, "chi_sim"}
      assert Languages.to_tesseract("zh-Hant") == {:ok, "chi_tra"}
      assert Languages.to_tesseract("zh-CN") == {:ok, "chi_sim"}
      assert Languages.to_tesseract("zh-TW") == {:ok, "chi_tra"}
      assert Languages.to_tesseract("sr-Latn") == {:ok, "srp_latn"}
      assert Languages.to_tesseract("sr-Cyrl") == {:ok, "srp"}
    end

    test "passes Tesseract codes through unchanged" do
      assert Languages.to_tesseract("eng") == {:ok, "eng"}
      assert Languages.to_tesseract("chi_sim") == {:ok, "chi_sim"}
      assert Languages.to_tesseract("frk") == {:ok, "frk"}
      assert Languages.to_tesseract("osd") == {:ok, "osd"}
    end

    test "translates +-joined compound codes" do
      assert Languages.to_tesseract("en+fr") == {:ok, "eng+fra"}
      assert Languages.to_tesseract("zh-Hans+en") == {:ok, "chi_sim+eng"}
      assert Languages.to_tesseract("eng+frk") == {:ok, "eng+frk"}
    end

    test "rejects ambiguous zh" do
      assert {:error, %LanguageError{reason: :ambiguous, locale: "zh"} = error} =
               Languages.to_tesseract("zh")

      assert Exception.message(error) =~ ~r/ambiguous.*zh/
    end

    test "rejects unknown ISO 639-1 codes" do
      assert {:error, %LanguageError{reason: :unknown, locale: "qq"} = error} =
               Languages.to_tesseract("qq")

      assert Exception.message(error) =~ "unknown ISO 639-1"
    end

    test "reports the first component of a compound code that fails" do
      assert {:error, %LanguageError{reason: :unknown, locale: "qq"}} =
               Languages.to_tesseract("en+qq+zh")
    end

    test "rejects values that are not a non-empty string or atom" do
      for code <- [nil, true, false, :"", "", "+", "++", 42, 1.5, [], %{}, {"en"}, ~c"en"] do
        assert {:error, %LanguageError{reason: :invalid, locale: ^code}} =
                 Languages.to_tesseract(code)
      end
    end
  end

  describe "to_tesseract!/1" do
    test "returns the Tesseract code" do
      assert Languages.to_tesseract!("en+fr") == "eng+fra"
    end

    test "raises Image.OCR.LanguageError" do
      assert_raise LanguageError, ~r/unknown ISO 639-1/, fn ->
        Languages.to_tesseract!("qq")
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

  describe "to_tesseract/1 with Localize" do
    @describetag :localize

    setup do
      unless Languages.localize_available?() do
        flunk("Localize must be loaded for these tests")
      end

      :ok
    end

    test "parses BCP-47 with territory subtag" do
      assert Languages.to_tesseract("en-US") == {:ok, "eng"}
      assert Languages.to_tesseract("fr-CA") == {:ok, "fra"}
      assert Languages.to_tesseract("pt-BR") == {:ok, "por"}
    end

    test "parses BCP-47 with script + territory" do
      assert Languages.to_tesseract("zh-Hans-CN") == {:ok, "chi_sim"}
      assert Languages.to_tesseract("zh-Hant-TW") == {:ok, "chi_tra"}
      assert Languages.to_tesseract("sr-Latn-RS") == {:ok, "srp_latn"}
      assert Languages.to_tesseract("sr-Cyrl-RS") == {:ok, "srp"}
    end

    test "rejects ambiguous zh-* without script" do
      # A private-use subtag adds no script, and Localize does not add
      # likely subtags by default.
      assert {:error, %LanguageError{reason: :ambiguous, locale: "zh-x-private"} = error} =
               Languages.to_tesseract("zh-x-private")

      assert Exception.message(error) =~ "ambiguous Chinese"
    end

    test "rejects valid BCP-47 tags with no Tesseract mapping" do
      # `qaa`–`qtz` is the private-use language range: valid, but with no
      # trained data. (`qq` is not an assigned language code, so a tag
      # built on it is unparseable rather than unmapped.)
      for code <- ["qtz-AA", "qaa-XX"] do
        assert {:error, %LanguageError{reason: :no_mapping, locale: ^code} = error} =
                 Languages.to_tesseract(code)

        assert Exception.message(error) =~ "no Tesseract trained-data mapping"
      end
    end

    test "rejects hyphenated identifiers that are not BCP-47 tags" do
      for code <- ["en-", "-en", "e-n-g-l-i-s-h-x"] do
        assert {:error, %LanguageError{reason: :unparseable, locale: ^code}} =
                 Languages.to_tesseract(code)
      end
    end
  end

  describe "from_tesseract/1" do
    test "returns ISO 639-1 when known" do
      assert Languages.from_tesseract("eng") == "en"
      assert Languages.from_tesseract("fra") == "fr"
      assert Languages.from_tesseract("jpn") == "ja"
    end

    test "passes unknown codes through unchanged" do
      assert Languages.from_tesseract("frk") == "frk"
      assert Languages.from_tesseract("chi_sim") == "chi_sim"
      assert Languages.from_tesseract("osd") == "osd"
    end
  end
end
