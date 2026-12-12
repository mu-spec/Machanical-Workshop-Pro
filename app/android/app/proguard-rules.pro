# Flutter / embedding
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# sqlite3_flutter_libs ships native code; the JNI bridge must survive shrinking.
-keep class com.tekartik.** { *; }

# Drift uses generated classes referenced reflectively in a few places.
-keep class com.mwp.workshop.data.database.** { *; }

# Strip logging in release.
-assumenosideeffects class android.util.Log {
    public static *** d(...);
    public static *** v(...);
}
