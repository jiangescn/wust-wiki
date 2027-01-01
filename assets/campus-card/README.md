# 一卡通验证码识别资源

本目录存放 Android 端一卡通登录验证码本地识别所用的模型、字符表与许可证文件，直接取自 MIT 许可的 [ddddocr](https://github.com/sml2h3/ddddocr) 固定提交 `db75d4ac99166d81f0bf0b94554f9c44c069e6f5`。

## 文件说明

- `common.onnx`：上游旧版默认模型 `ddddocr/common_old.onnx`（注意不是上游的 beta 版 `common.onnx`）。
- `charset.json`：从同一提交源码中通过 Python AST 提取的配套字符表。
- `manifest.json`：记录模型与字符表的 SHA-256 校验值、输入输出规格及验证状态。
- `LICENSE-ddddocr.txt`：上游 MIT 许可证文本，随 APK 或服务端打包分发时需一并附带。

## 推理与接入要点

- **预处理参数**：Android 构建时直接打包上述固定文件。输入图片采用旧版模型的 `[-1, 1]` 归一化、RGB Lanczos3 缩放与灰度转换（接入细节见 [一卡通首次接入记录](../../mobile/migration/archive/services/campus-card-2071.md)）。
- **输出解码**：原模型文件里的输出维度元数据仍标为二维，但实际运行输出张量为 `Float32 [time, 1, 8210]`。解码时按实际三维张量读取，先合并相邻重复字符，再移除索引为 `0` 的 CTC blank。
- **准确率标记**：`manifest.json` 中保留 `accuracyVerified: false`。模型能正常推理输出 4 位字符只代表链路跑通，针对武科大一卡通验证码的实际识别率仍需通过人工标注样本集与真机测试单独评估。
