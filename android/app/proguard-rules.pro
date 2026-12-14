# NewPipeExtractor / Rhino JavaScript engine references desktop JDK classes unavailable on Android
-dontwarn java.beans.**
-dontwarn javax.script.**
-dontwarn jdk.dynalink.**

# Preserve Rhino JS engine and NewPipeExtractor classes used via reflection/JNI
-keep class org.mozilla.javascript.** { *; }
-keep class org.schabi.newpipe.** { *; }
-keep class com.ottomancoder.newpipeextractor_dart.** { *; }

# Preserve audio_service, just_audio, and MediaSession/ExoPlayer components
-keep class com.ryanheise.** { *; }
-keep class androidx.media.** { *; }
-keep class androidx.media3.** { *; }
