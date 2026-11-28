# Pocket AI -- ProGuard rules.

# kotlinx.serialization
-keepattributes *Annotation*, InnerClasses
-dontnote kotlinx.serialization.AnnotationsKt

# Keep generated serializers for @Serializable models.
-keepclasseswithmembers class dev.pocketai.app.** {
    kotlinx.serialization.KSerializer serializer(...);
}
-keepclassmembers class dev.pocketai.app.** {
    *** Companion;
}

# Ktor / OkHttp / Okio
-dontwarn io.ktor.**
-dontwarn okhttp3.**
-dontwarn okio.**

# Room
-keep class androidx.room.** { *; }