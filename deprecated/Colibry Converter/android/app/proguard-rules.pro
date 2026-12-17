# Flutter
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class io.flutter.embedding.** { *; }

# Google Play Core
-dontwarn com.google.android.play.core.**
-keep class com.google.android.play.core.** { *; }

# youtubedl-android
-keep class com.yausername.youtubedl_android.** { *; }
-keep class com.yausername.youtubedl_common.** { *; }
-keep class com.yausername.ffmpeg.** { *; }

# Jackson (the ObjectMapper in YoutubeDL.kt needs the entire module intact)
-keep class com.fasterxml.jackson.** { *; }
-keep interface com.fasterxml.jackson.** { *; }
-keep enum com.fasterxml.jackson.** { *; }
-dontwarn com.fasterxml.jackson.**
-keep class com.fasterxml.jackson.databind.** { *; }
-keep class com.fasterxml.jackson.databind.deser.** { *; }
-keep class com.fasterxml.jackson.databind.ser.** { *; }
-keepclassmembers class * {
    @com.fasterxml.jackson.annotation.* <fields>;
    @com.fasterxml.jackson.annotation.* <methods>;
}

# Apache Commons IO
-keep class org.apache.commons.io.** { *; }
-keep interface org.apache.commons.io.** { *; }
-dontwarn org.apache.commons.io.**

# Apache Commons Compress (used internally for unzipping Python/FFmpeg during init)
-keep class org.apache.commons.compress.** { *; }
-keep interface org.apache.commons.compress.** { *; }
-keep enum org.apache.commons.compress.** { *; }
-dontwarn org.apache.commons.compress.**

# Apache Commons Compress synthetic classes (R8 was obfuscating ZipArchiveInputStream etc.
# to single-letter names like "a", causing ClassCastException at runtime)
-keep class org.apache.commons.compress.archivers.** { *; }
-keep class org.apache.commons.compress.archivers.zip.** { *; }
-keep class org.apache.commons.compress.archivers.tar.** { *; }
-keep class org.apache.commons.compress.archivers.sevenz.** { *; }
-keep class org.apache.commons.compress.compressors.** { *; }
-keep class org.apache.commons.compress.utils.** { *; }
-keep class org.apache.commons.compress.archivers.zip.ZipArchiveInputStream { *; }
-keep class org.apache.commons.compress.archivers.zip.ZipFile { *; }
-keep class org.apache.commons.compress.archivers.zip.ZipArchiveEntry { *; }

# Keep the R.raw.ytdlp resource lookup
-keep class **.R$* { *; }
-keepclassmembers class **.R$* {
    public static <fields>;
}
# Specifically keep the library's R class
-keep class com.yausername.youtubedl_android.R$raw { *; }
-keep class com.yausername.ffmpeg.R$* { *; }

# Keep all model classes that Jackson might deserialize
-keep class com.yausername.youtubedl_android.mapper.** { *; }
-keep class * implements java.io.Serializable { *; }
-keepclassmembers class * implements java.io.Serializable {
    static final long serialVersionUID;
    private static final java.io.ObjectStreamField[] serialPersistentFields;
    private void writeObject(java.io.ObjectOutputStream);
    private void readObject(java.io.ObjectInputStream);
    java.lang.Object writeReplace();
    java.lang.Object readResolve();
}

# Prevent R8 from optimizing away the objectMapper field in YoutubeDL
-keepclassmembers class com.yausername.youtubedl_android.YoutubeDL {
    public static <fields>;
    private static <fields>;
}

# Native methods
-keepclasseswithmembernames class * {
    native <methods>;
}

# General
-ignorewarnings
