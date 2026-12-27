# Campus-card OCR assets

MIT-licensed ddddocr default model, pinned to upstream commit `db75d4ac99166d81f0bf0b94554f9c44c069e6f5`.

- `common.onnx` is upstream `ddddocr/common_old.onnx`, **not** the beta `common.onnx`.
- `charset.json` is the corresponding default table extracted from the pinned source by Python AST.
- `manifest.json` binds the model and character table checksums.
- `LICENSE-ddddocr.txt` must accompany redistributions, including APK and server packages.

The Android build stages these pinned files directly. Model input uses the pinned legacy `[-1,1]` normalization, RGB Lanczos3 resize and grayscale. See [the Android integration notes](../../mobile/migration/campus-card-2071.md) for scope and verification.

Actual model output is Float32 `[time,1,8210]` despite stale two-dimensional output metadata in the original artifact. Decode the actual tensor. Adjacent CTC repeats merge before removal of blank index zero.

`accuracyVerified: false` is intentional. A model being installed or emitting a four-character prediction does not establish WUST CAPTCHA accuracy. Independent human-labelled holdout testing and Android device acceptance are still required.
