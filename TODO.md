# TODO

Work tracking for `image_ocr`. Design documents go under `plans/`, and anything longer than a short paragraph belongs there rather than here.

## Open

* [ ] **Errors as exceptions** — `Image.OCR.new/1`, `Image.OCR.Input` and `Image.OCR.Tessdata.Fetcher` still return bare terms such as `{:missing_traineddata, langs, datapath}`, `{:invalid_psm, psm}` and `{:unsupported_input, value}`; only language errors are an exception (`Image.OCR.LanguageError`). Changing them is breaking, so it belongs in 0.3.0 if anywhere.

* [ ] **`Image.OCR.Pool.start_link/1` raises without `:name`** — a missing `:name` raises `ArgumentError` instead of returning `{:error, _}` from `start_link/1`.

* [ ] **Group modules in the docs** — `docs/0` in `mix.exs` has no `groups_for_modules`, so every module lands in ExDoc's catch-all.

* [ ] **0.3.0 release review** — bump `@version`, date the CHANGELOG entry, and change the README install snippet from `{:image_ocr, "~> 0.1.0"}` to the 0.3 requirement.

## Done

* [x] **Credo, pre-commit hook and CI refresh** — `mix credo --strict` with Localize's house checks, `.githooks/pre-commit`, and a CI matrix on the latest patch of every Elixir 1.17–1.20 and OTP 26–29 pair with credo and docs on the lint row. 2026-12-01.

* [x] **Locales compared as language tags** — `Image.OCR.Languages` resolves locales with `Localize.LanguageTag.new/1` and CLDR likely subtags; Localize is required at `~> 1.11`. 2026-12-01.

* [x] **Language errors returned, not raised** — `to_tesseract/1` and `Image.OCR.new/1` return `Image.OCR.LanguageError`; the unmapped-tag test uses the private-use `qtz-AA` instead of the unassigned `qq-XX`. 2026-12-01.
