# Настройки хранятся через kotlinx.serialization
-keepattributes *Annotation*, InnerClasses
-keep,includedescriptorclasses class com.colibry.island.data.**$$serializer { *; }
-keepclassmembers class com.colibry.island.data.** {
    *** Companion;
}
-keepclasseswithmembers class com.colibry.island.data.** {
    kotlinx.serialization.KSerializer serializer(...);
}
