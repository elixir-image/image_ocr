defmodule Image.OCRTest do
  use ExUnit.Case, async: true

  import Image.OCR.TestFixtures

  describe "tesseract_version/0" do
    test "returns a 5.x version string" do
      version = Image.OCR.tesseract_version()
      assert is_binary(version)
      assert String.starts_with?(version, "5.")
    end
  end

  describe "new/1" do
    test "creates an instance with default options" do
      assert {:ok, ocr} = Image.OCR.new()
      assert [%Localize.LanguageTag{language: :en}] = ocr.locale
      assert ocr.tesseract_language == "eng"
      assert ocr.psm == :auto
      assert is_reference(ocr.ref)
    end

    test "passes through Tesseract codes verbatim" do
      assert {:ok, ocr} = Image.OCR.new(locale: "eng")
      assert ocr.locale == ["eng"]
      assert ocr.tesseract_language == "eng"
    end

    test "rejects a locale with no trained data" do
      assert {:error, %Image.OCR.LanguageError{reason: :no_mapping}} =
               Image.OCR.new(locale: "qtz")
    end

    test "reports an unknown trained-data name as missing" do
      assert {:error, {:missing_traineddata, ["qq"], _}} = Image.OCR.new(locale: "qq")
    end

    test "records each component of a compound locale" do
      assert {:error, {:missing_traineddata, ["fra"], _}} = Image.OCR.new(locale: "en+fr")
    end

    test "rejects a locale that is not a non-empty string or atom" do
      for locale <- [nil, "", 42] do
        assert {:error, %Image.OCR.LanguageError{reason: :invalid}} =
                 Image.OCR.new(locale: locale)
      end
    end

    test "records an atom or string locale as a language tag" do
      for locale <- [:en, "en", "en-US", Localize.LanguageTag.new!("en")] do
        assert {:ok, %Image.OCR{locale: [%Localize.LanguageTag{language: :en}]} = ocr} =
                 Image.OCR.new(locale: locale)

        assert ocr.tesseract_language == "eng"
      end
    end

    test "errors on missing trained-data" do
      assert {:error, {:missing_traineddata, ["fra"], _}} = Image.OCR.new(locale: "fr")
    end

    test "errors on invalid psm" do
      for psm <- [:nonsense, nil, 3, "auto"] do
        assert {:error, {:invalid_psm, ^psm}} = Image.OCR.new(psm: psm)
      end
    end

    test "applies SetVariable tweakables" do
      assert {:ok, _} = Image.OCR.new(variables: [tessedit_char_whitelist: "0123456789"])
    end

    test "rejects unknown variables" do
      assert {:error, :unknown_variable} =
               Image.OCR.new(variables: [definitely_not_a_real_variable: "x"])
    end
  end

  describe "read_text/3" do
    setup do
      {:ok, ocr} = Image.OCR.new()
      %{ocr: ocr}
    end

    test "recognises text from a Vix.Vips.Image", %{ocr: ocr} do
      image = text_image("Hello, Tesseract!")
      assert {:ok, "Hello, Tesseract!"} = Image.OCR.read_text(ocr, image)
    end

    test "recognises text from a file path", %{ocr: ocr} do
      path = text_image_file("Hello from disk")
      on_exit(fn -> File.rm(path) end)

      assert {:ok, text} = Image.OCR.read_text(ocr, path)
      assert text =~ "Hello from disk"
    end

    test "recognises text from in-memory PNG bytes", %{ocr: ocr} do
      bytes = text_image_png_bytes("In memory binary")
      assert {:ok, text} = Image.OCR.read_text(ocr, bytes)
      assert text =~ "In memory"
    end

    test "rejects unsupported input", %{ocr: ocr} do
      assert {:error, {:unsupported_input, _}} = Image.OCR.read_text(ocr, 42)
    end
  end

  describe "quick_read/2" do
    test "performs OCR without explicitly building an instance" do
      image = text_image("One shot")
      assert {:ok, text} = Image.OCR.quick_read(image)
      assert text =~ "One shot"
    end
  end

  describe "recognize/3" do
    test "returns per-word results with confidence and bbox" do
      {:ok, ocr} = Image.OCR.new()
      image = text_image("Foo Bar")

      assert {:ok, words} = Image.OCR.recognize(ocr, image)
      assert is_list(words)
      assert [_, _ | _] = words

      Enum.each(words, fn word ->
        assert is_binary(word.text)
        assert is_float(word.confidence)
        assert match?({_, _, _, _}, word.bbox)
      end)

      texts = Enum.map(words, & &1.text)
      assert Enum.any?(texts, &(&1 =~ "Foo"))
      assert Enum.any?(texts, &(&1 =~ "Bar"))
    end
  end
end
