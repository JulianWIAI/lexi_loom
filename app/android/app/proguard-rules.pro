# Lexi Loom — R8 / ProGuard keep rules
#
# Applied when minifyEnabled = true (release builds).
# Each section names the library and the reason a keep rule is needed.

# ── Flutter engine ────────────────────────────────────────────────────────────
# Flutter's embedding is called by reflection from the platform. The rules
# below are the minimum required by the Flutter Gradle plugin; they are
# typically handled by the plugin's own consumer-rules, but are listed here
# for auditability.
-keep class io.flutter.** { *; }
-keep class io.flutter.embedding.** { *; }

# ── sqlite3 (native FFI) ──────────────────────────────────────────────────────
# sqlite3 uses Dart FFI; the native .so is loaded at runtime by name.
# No Java/Kotlin classes to keep, but prevent R8 from removing the
# JNI registration bridge that drift/sqlite3 uses.
-keep class com.simolus.** { *; }
-keepclassmembers class * {
    native <methods>;
}

# ── drift (Dart code-gen; sqlite3 bridge) ────────────────────────────────────
# drift generates Dart classes compiled to native; no Java keep needed.
# However, the sqlite3 FFI loaders reference paths by string — keep them.
-keep class org.sqlite.** { *; }

# ── Vosk offline speech (vosk_flutter) ───────────────────────────────────────
# Vosk uses JNI; the Java wrapper and native model loader must survive shrinking.
-keep class org.vosk.** { *; }
-keep class ai.nameta.vosk.** { *; }

# ── ML Kit on-device translation (google_mlkit_translation) ──────────────────
# ML Kit classes are loaded reflectively by the Google Play Services machinery.
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.internal.mlkit_translate.** { *; }

# ── flutter_local_notifications ───────────────────────────────────────────────
# The notification receiver and scheduled-notification service are referenced
# by the Android system via the manifest; R8 must not rename or remove them.
-keep class com.dexterous.flutterlocalnotifications.** { *; }

# ── speech_to_text (platform speech recognition) ─────────────────────────────
-keep class com.csdcorp.speech_to_text.** { *; }

# ── permission_handler ────────────────────────────────────────────────────────
-keep class com.baseflow.permissionhandler.** { *; }

# ── General Android keep rules ────────────────────────────────────────────────
# Prevent R8 from removing classes that are only referenced via getClass().
-keepattributes Signature
-keepattributes *Annotation*
-keepattributes EnclosingMethod
-keepattributes InnerClasses
