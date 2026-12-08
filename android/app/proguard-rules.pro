# Flutter Wrapper
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.**  { *; }
-keep class io.flutter.util.**  { *; }
-keep class io.flutter.view.**  { *; }
-keep class io.flutter.**  { *; }
-keep class io.flutter.plugins.**  { *; }
-dontwarn io.flutter.embedding.**

# Keep platform channels and essential method calls
-keep class * implements io.flutter.plugin.common.PluginRegistry$PluginRegistrantCallback { *; }

# Supabase / Connectivity Plus / Google Sign In specific rules
-keep class com.google.android.gms.auth.api.signin.** { *; }
-keep class com.google.android.gms.common.** { *; }
-dontwarn com.google.android.gms.**

# Preserve all native flutter models mapped from Dart
-keepattributes *Annotation*
-keepattributes Signature
-keepattributes InnerClasses

# Strip logs in production
-assumenosideeffects class android.util.Log {
    public static boolean isLoggable(java.lang.String, int);
    public static int v(...);
    public static int i(...);
    public static int w(...);
    public static int d(...);
    public static int e(...);
}

# ML Kit & Firebase missing classes warnings bypass
-dontwarn com.google.firebase.iid.**
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
-dontwarn com.google.mlkit.linkfirebase.internal.**
-dontwarn com.google_mlkit_text_recognition.**

# WebRTC & JNI Zero (Native JNI bindings called from C++)
-keep class org.webrtc.** { *; }
-keepclassmembers class org.webrtc.** { *; }
-keep class org.jni_zero.** { *; }
-keepclassmembers class org.jni_zero.** { *; }
-keep @interface org.jni_zero.** { *; }
-keepclassmembers class * {
    @org.jni_zero.** *;
}
-dontwarn org.webrtc.**
-dontwarn org.jni_zero.**

# React Native & Jitsi Meet SDK
-keep class com.facebook.react.** { *; }
-keep class com.facebook.jni.** { *; }
-keep class com.oney.WebRTCModule.** { *; }
-keep class org.jitsi.react.** { *; }
-keep class org.jitsi.meet.sdk.** { *; }
-keepclassmembers class * implements com.facebook.react.bridge.JavaScriptModule { *; }
-keepclassmembers class * implements com.facebook.react.bridge.NativeModule { *; }
-keepclassmembers class * implements com.facebook.react.uimanager.ViewManager { *; }
-dontwarn com.facebook.react.**
-dontwarn org.jitsi.**

# OTA Update Plugin
-keep class sk.fourq.otaupdate.** { *; }
-dontwarn sk.fourq.otaupdate.**

# Cashfree PG SDK
-keep class com.cashfree.pg.** { *; }
-keepclassmembers class com.cashfree.pg.** { *; }
-dontwarn com.cashfree.pg.**

# Firebase App Check & Google Play Integrity
-keep class com.google.firebase.appcheck.** { *; }
-keepclassmembers class com.google.firebase.appcheck.** { *; }
-dontwarn com.google.firebase.appcheck.**
-keep class com.google.android.play.core.integrity.** { *; }
-dontwarn com.google.android.play.core.integrity.**

# Security & Cryptography Keep Rules
-keep class org.bouncycastle.** { *; }
-dontwarn org.bouncycastle.**

# Flutter Image Compress Keep Rules
-keep class com.flutter_image_compress.** { *; }
-keepclassmembers class com.flutter_image_compress.** { *; }
-dontwarn com.flutter_image_compress.**

# ML Kit Plugin Keep Rules
-keep class com.google_mlkit_commons.** { *; }
-keep class com.google_mlkit_face_detection.** { *; }
-keep class com.google_mlkit_text_recognition.** { *; }
-keep class com.google_mlkit_image_labeling.** { *; }
-keep class com.google_mlkit_pose_detection.** { *; }
-dontwarn com.google_mlkit_**

# Additional Native Plugin Keep Rules
-keep class com.hienwar.flutter_callkit_incoming.** { *; }
-keep class co.apptreesoftware.fluttercontacts.** { *; }
-keep class com.tundralabs.fluttertts.** { *; }
-keep class com.baseflow.** { *; }
-keep class xyz.luan.audioplayers.** { *; }
-keep class com.crazecoder.openfile.** { *; }
-keep class com.kaige.screen_protector.** { *; }
-keep class io.inway.ringtone.player.** { *; }
-keep class dev.fluttercommunity.plus.** { *; }

