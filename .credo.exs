# Credo configuration for image_ocr.
#
# `mix credo --strict` runs the default checks, ExSlop's recommended
# checks, and the house checks under `credo/checks/`, copied from
# Localize: no `try`/`rescue` as control flow, errors returned as
# exceptions, no atoms created from untrusted strings, locales compared as
# language tags, and structs built by their constructors.
#
# `Design.AliasUsage` is disabled, as in Localize. Localize's
# `CldrCalendarType` check is not copied: image_ocr takes no calendars.
%{
  configs: [
    %{
      name: "default",
      strict: true,
      files: %{
        included: ["lib/", "test/", "credo/"],
        excluded: []
      },
      plugins: [{ExSlop, []}],
      requires: ["credo/checks/*.ex"],
      checks: %{
        disabled: [
          {Credo.Check.Design.AliasUsage, []}
        ],
        extra:
          [
            {Image.OCR.Credo.NoTryRescue, []},
            {Image.OCR.Credo.ErrorTuple, files: %{included: ["lib/"]}},
            {Image.OCR.Credo.ExistingAtom, files: %{included: ["lib/"]}},
            {Image.OCR.Credo.LocaleAsText, files: %{included: ["lib/"]}},
            {Image.OCR.Credo.StructLiteral, []}
          ] ++ Enum.map(ExSlop.recommended_checks(), &{&1, []})
      }
    }
  ]
}
