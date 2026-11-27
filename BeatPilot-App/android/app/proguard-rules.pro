# ==============================================================================
# BeatPilot Android R8 / ProGuard Obfuscation & Shrinking Rules
# ==============================================================================

# Keep Flutter Wrapper & Engine classes
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.**  { *; }
-keep class io.flutter.util.**  { *; }
-keep class io.flutter.view.**  { *; }
-keep class io.flutter.**  { *; }
-keep class io.flutter.plugins.**  { *; }

# Keep native SQLite / SQLCipher / Drift reflection
-keep class net.sqlcipher.** { *; }
-keep class net.sqlcipher.database.** { *; }
-keep class org.sqlite.** { *; }

# Firebase & Google Play Services
-keep class com.google.firebase.** { *; }
-dontwarn com.google.firebase.**
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.android.gms.**
-dontwarn com.google.android.play.core.**
-dontwarn io.flutter.embedding.engine.deferredcomponents.**

# Drift and SQLite / Room
-keep class * extends androidx.room.RoomDatabase
-dontwarn androidx.sqlite.**
-dontwarn net.sqlcipher.**

# Do not obfuscate custom native JNI interfaces
-keepclasseswithmembernames class * {
    native <methods>;
}
