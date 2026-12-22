# Release shrinking rules for ResumeCraft AI.

# ML Kit text recognition: the app uses only the Latin (English) recognizer.
# The optional Chinese, Devanagari, Japanese and Korean recognizers are not
# bundled, so their option classes are expected to be missing.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
