# Mechanical Workshop Pro
# Android release optimization rules.

# Preserve the generated Flutter plugin registrant.
-keep class io.flutter.plugins.GeneratedPluginRegistrant { *; }

# Optional Google Play deferred-component classes.
# This application does not use deferred component delivery.
-dontwarn com.google.android.play.core.splitcompat.SplitCompatApplication
-dontwarn com.google.android.play.core.splitinstall.SplitInstallException
-dontwarn com.google.android.play.core.splitinstall.SplitInstallManager
-dontwarn com.google.android.play.core.splitinstall.SplitInstallManagerFactory
-dontwarn com.google.android.play.core.splitinstall.SplitInstallRequest
-dontwarn com.google.android.play.core.splitinstall.SplitInstallRequest$Builder
-dontwarn com.google.android.play.core.splitinstall.SplitInstallSessionState
-dontwarn com.google.android.play.core.splitinstall.SplitInstallStateUpdatedListener
-dontwarn com.google.android.play.core.tasks.OnFailureListener
-dontwarn com.google.android.play.core.tasks.OnSuccessListener
-dontwarn com.google.android.play.core.tasks.Task

# google_mlkit_text_recognition dispatches on a runtime script argument and
# references optional non-Latin model classes even in a Latin-only build.
# The only production TextRecognizer construction in this app explicitly
# requests TextRecognitionScript.latin; Identify and Machine Doctor share
# that OcrReader. No non-Latin model is advertised or requested. Do not use
# these rules if another caller or a future feature selects those scripts:
# add the corresponding official bundled model dependencies instead.
# These rules neither keep nor supply the classes and must not be broadened.
-dontwarn com.google.mlkit.vision.text.chinese.ChineseTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.chinese.ChineseTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.devanagari.DevanagariTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.devanagari.DevanagariTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.japanese.JapaneseTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.japanese.JapaneseTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.korean.KoreanTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.korean.KoreanTextRecognizerOptions$Builder

# Preserve existing native and database compatibility rules.
-keep class com.tekartik.** { *; }
-keep class com.mwp.workshop.data.database.** { *; }

# Strip verbose and debug Android logging in release.
-assumenosideeffects class android.util.Log {
    public static *** d(...);
    public static *** v(...);
}