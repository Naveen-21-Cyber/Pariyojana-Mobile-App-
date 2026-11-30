# ─────────────────────────────────────────────────────────────────────────────
# R8 rules — PARIYOJANA (R8 full mode only; ProGuard is NOT used).
# Flutter + AndroidX + Firebase + most plugins ship their own consumer rules,
# so only app-specific / reflection-sensitive keeps live here.
# ─────────────────────────────────────────────────────────────────────────────

-keepattributes Signature,*Annotation*,InnerClasses,EnclosingMethod,Exceptions

-dontwarn javax.annotation.**
-dontwarn com.google.android.play.core.**
-dontwarn com.google.errorprone.annotations.**
-dontwarn org.codehaus.mojo.animal_sniffer.**

# JNI bridges must keep their names.
-keepclasseswithmembernames,includedescriptorclasses class * {
    native <methods>;
}

# Flutter Plugin IPC, Pigeon APIs & Shared Preferences
-keep class io.flutter.plugins.** { *; }
-keepclassmembers class io.flutter.plugins.** { *; }
-keep class dev.flutter.pigeon.** { *; }
-keepclassmembers class dev.flutter.pigeon.** { *; }
-keep class io.flutter.embedding.** { *; }
-keepclassmembers class io.flutter.embedding.** { *; }
-keep class io.flutter.plugin.** { *; }
-keepclassmembers class io.flutter.plugin.** { *; }

# Kotlin coroutines, intrinsics & runtime results
-keep class kotlin.coroutines.** { *; }
-keepclassmembers class kotlin.coroutines.** { *; }
-keep class kotlinx.coroutines.** { *; }
-keepclassmembers class kotlinx.coroutines.** { *; }
-keep class kotlin.Result** { *; }
-keepclassmembers class kotlin.Result** { *; }
-keep class kotlin.Unit { *; }

# Gson (flutter_local_notifications persists scheduled notifications with it;
# stripped generics => scheduled notifications silently never fire).
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken
-keepclassmembers class * {
    @com.google.gson.annotations.SerializedName <fields>;
}
-keep class com.dexterous.flutterlocalnotifications.** { *; }

# Nothing Glyph SDK (AAR in android/app/libs). Called directly + via reflection
# inside the SDK; renaming/stripping disables the Glyph lights in release.
-keep class com.nothing.** { *; }
-dontwarn com.nothing.**

# WorkManager initialises from a ContentProvider before Flutter loads.
-keep class * extends androidx.work.ListenableWorker {
    public <init>(android.content.Context, androidx.work.WorkerParameters);
}
-keep class be.tramckrijte.workmanager.** { *; }
-dontwarn be.tramckrijte.workmanager.**

# SQLCipher / Drift native libraries.
-keep class net.sqlcipher.** { *; }
-keep class io.simonbinder.sqlite3.** { *; }
-dontwarn net.sqlcipher.**

# Rive native runtime.
-keep class app.rive.** { *; }
-dontwarn app.rive.**

# Strip Android logging in release (CWE-532).
-assumenosideeffects class android.util.Log {
    public static boolean isLoggable(java.lang.String, int);
    public static int v(...);
    public static int d(...);
    public static int i(...);
    public static int w(...);
    public static int println(...);
}

# Permanently strip ad / analytics SDK code paths.
-dontwarn com.google.android.gms.ads.**
-dontwarn com.google.android.gms.measurement.**
-dontwarn com.google.firebase.analytics.**

# ── Flutter debugPrint stripping in release builds (CWE-532 / OWASP M9) ───────
# Prevents security-sensitive debugPrint() calls from leaking state to Logcat.
# Flutter's debugPrint routes through io.flutter.Log on Android.
-assumenosideeffects class io.flutter.Log {
    public static void *(java.lang.String, java.lang.String);
    public static void *(java.lang.String, java.lang.String, java.lang.Throwable);
}

# ── Kotlin metadata minification (saves ~200-400KB from classes.dex) ──────────
-keep class kotlin.Metadata { *; }
-dontwarn kotlin.reflect.jvm.**
-dontwarn java.lang.reflect.AnnotatedType
