# R8 koruma kuralları: ada göre (JNI / reflection) erişilen sınıflar korunur.
# ExoPlayer + FFmpeg ses çözücüsü
-keep class androidx.media3.** { *; }
# MPV yedek motoru (media_kit)
-keep class com.alexmercerind.** { *; }
# Arka plan EPG (workmanager)
-keep class dev.fluttercommunity.workmanager.** { *; }
# Native metodu olan sınıflar
-keepclasseswithmembernames,includedescriptorclasses class * {
    native <methods>;
}
-dontwarn androidx.media3.**

-keep class org.videolan.** { *; }
