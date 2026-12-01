# TODO

Work tracking for `image_ocr`. Design documents go under `plans/`, and anything longer than a short paragraph belongs there rather than here.

## Done

* [x] **0.3.0 release review** — version, CHANGELOG date, hex install snippet, versioned package links, `LICENSE.md` with the bundled model's licence, README in the house layout. 2026-12-01, v0.3.0.

* [x] **Docs grouped** — `groups_for_modules` puts every public module under Recognition, Pools and supervision, Trained data or Errors, with `Image.OCR` at the top level. 2026-12-01.

* [x] **Trained-data paths return errors** — `Image.OCR.Tessdata.datapath/1`, `installed_languages/1` and `language_file/2` return tagged tuples; `language_file/2` refuses names that could leave the directory. 2026-12-01.

* [x] **Pool supervision** — `Image.OCR.Supervisor` runs configured pools under the `:image_ocr` application or a host's own tree (`runtime: false`); `Image.OCR.Pool.start_link/1` returns errors instead of raising. 2026-12-01.

* [x] **Errors as exceptions** — `Image.OCR`, `Image.OCR.Input`, `Image.OCR.Pool` and the trained-data downloader return `Image.OCR.Error` with a `:reason` and `:value`. 2026-12-01.

* [x] **Credo, pre-commit hook and CI refresh** — `mix credo --strict` with Localize's house checks, `.githooks/pre-commit`, and a CI matrix on the latest patch of every Elixir 1.17–1.20 and OTP 26–29 pair with credo and docs on the lint row. 2026-12-01.

* [x] **Locales compared as language tags** — `Image.OCR.Languages` resolves locales with `Localize.LanguageTag.new/1` and CLDR likely subtags; Localize is required at `~> 1.11`. 2026-12-01.

* [x] **Language errors returned, not raised** — `to_tesseract/1` and `Image.OCR.new/1` return `Image.OCR.LanguageError`; the unmapped-tag test uses the private-use `qtz-AA` instead of the unassigned `qq-XX`. 2026-12-01.
