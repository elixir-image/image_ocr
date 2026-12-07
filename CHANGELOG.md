
# Changelog

## [0.3.0] 2026-12-07

### Breaking changes

* `Image.OCR.Languages.to_tesseract/1` returns `{:ok, code}` or `{:error, %Image.OCR.LanguageError{}}` instead of raising `ArgumentError`; `to_tesseract!/1` raises.

* `Image.OCR.new/1` returns that error for a bad `:locale` instead of raising.

* Every other error is an `Image.OCR.Error` with a `:reason` and `:value` (`:missing_traineddata`, `:invalid_psm`, `:unsupported_input`, …) instead of a bare term; bad `:datapath`, `:variables` and instance arguments now return one instead of raising.

* `:localize` is now a required dependency at `~> 1.12`. Every locale is validated as a `Localize.LanguageTag`, with CLDR likely subtags, so `"zh"` now means Simplified Chinese instead of being rejected.

* `Image.OCR.new/1` records `ocr.locale` as a list of resolved components (language tags or trained-data codes) instead of the caller's string.

* `Image.OCR.Tessdata.datapath/1`, `installed_languages/1` and `language_file/2` return `{:ok, value}` or `{:error, exception}` instead of a bare value, and no longer raise on a bad `:datapath`, options or language.

### Added

* `Image.OCR.Supervisor`, started by the new `:image_ocr` application, runs the pools named in `config :image_ocr, pools: [...]`; a host can set `runtime: false` and start it, or a pool, in its own tree.

### Fixed

* A language name holding a `.` or an `@` is refused under Localize 1.12, which reads it as a POSIX locale value, so `"my_model.traineddata"` is not taken for Burmese.

* `Image.OCR.Pool.start_link/1` returns `{:error, %Image.OCR.Error{}}` for a missing `:name` or bad options, and checks the OCR options and trained data before starting workers; pools have distinct child ids.

* `"ku"` now selects `kmr` and `"tl"` selects `fil`; the `kur` and (outside the legacy repository) `tgl` trained data do not exist. A trained-data name containing a path separator is refused.

## [0.2.0] 2026-05-04

### Bug Fixes

* Fix the source link

## [0.1.0] 2026-05-03

### Core

* NIF binding to Tesseract 5.x (`tesseract::TessBaseAPI`) built with `elixir_make`. Refuses to build against Tesseract < 5.0.

* All recognition entry points are dirty-CPU-bound NIFs and do not block normal schedulers.

* Per-instance `ErlNifMutex` so accidental concurrent use of a single instance degrades to serialisation rather than undefined behaviour.

### API

* `Image.OCR.new/1` — build a reusable OCR instance with `:locale`, `:datapath`, `:psm`, `:variables` options.

* `Image.OCR.read_text/3` — recognise text into a UTF-8 string.

* `Image.OCR.recognize/3` — per-word results with confidence and bounding boxes.

* `Image.OCR.quick_read/2` — one-shot convenience.

* `Image.OCR.tesseract_version/0` — linked Tesseract library version.

### Inputs

* `Image.OCR.Input` accepts `Vix.Vips.Image.t()`, file paths, charlists, and in-memory binaries of encoded image data (PNG, JPEG, TIFF, …).

* Auto-normalisation of pixel format (cast to 8-bit, RGBA flatten, band reduction) before recognition.

### Concurrency

* `Image.OCR.Pool` — `NimblePool`-backed pool of OCR instances. One `TessBaseAPI*` per worker for true parallelism. Pool size defaults to `System.schedulers_online()`.

### Locales

* The `:locale` option on `Image.OCR.new/1` accepts ISO 639-1 codes (`"en"`, `:fr`), BCP-47 region/script tags (`"zh-Hans"`, `"sr-Latn"`), Tesseract codes verbatim (`"frk"`, `"osd"`), and `+`-joined combinations (`"en+fr"`).

* `"zh"` is rejected as ambiguous — callers must use `"zh-Hans"` or `"zh-Hant"`.

* Optional [`:localize`](https://hex.pm/packages/localize) dependency enables full BCP-47 parsing (`"en-US"`, `"fr-CA"`, `"zh-Hans-CN"`, `"sr-Latn-RS"`). Compile-fenced — Localize is not required.

### Trained data

* `Image.OCR.Tessdata` resolves the trained-data directory in this order: explicit `:datapath` option → `:image_ocr, :tessdata_path` config → `TESSDATA_PREFIX` env → vendored `priv/tessdata/`.

* English (`eng`) `tessdata_fast` is vendored so the package is usable out of the box.

* Mix tasks: `image.ocr.tessdata.{add,update,list,remove}` accept the same language identifiers as the runtime API. `--variant` selects `fast` (default), `best`, or `legacy`.

### Tooling

* CI matrix across Elixir 1.17 / 1.18 / 1.19 / 1.20-rc and OTP 26 / 27 / 28. Lint cell runs `mix format --check-formatted` and `mix dialyzer`.

* Dialyzer configured with `plt_add_apps: [:mix, :inets, :ssl, :public_key, :ex_unit]`.

* Demo Livebook at `livebooks/demo.livemd`.
