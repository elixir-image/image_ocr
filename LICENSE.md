# License

## image_ocr

`image_ocr` is licensed under the Apache License, Version 2.0.

```text
                                 Apache License
                           Version 2.0, January 2004
                        http://www.apache.org/licenses/

Copyright 2026 Kip Cole

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

    http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.
```

## Bundled trained data

The package bundles `priv/tessdata/eng.traineddata`, the English model from the tesseract-ocr project's [`tessdata_fast`](https://github.com/tesseract-ocr/tessdata_fast) repository (`main` branch, SHA-256 `7d4322bd2a7749724879683fc3912cb542f19906c83bcc1a52132556427170b2`). All data in that repository are licensed under the Apache License, Version 2.0, the same licence as `image_ocr` above; the full text is at [apache.org](https://www.apache.org/licenses/LICENSE-2.0).
