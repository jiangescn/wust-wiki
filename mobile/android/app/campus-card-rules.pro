# Native ORT code looks up Java classes, fields and constructors by name.
# Keep these in release builds, including types only referenced from JNI.
-keep class ai.onnxruntime.** { *; }
