# Keep Flutter engine & native bridge classes intact during R8 shrinking/obfuscation
-keep class io.flutter.** { *; }
-keep class com.volley.scoreboard.volley_scoreboard.MainActivity { *; }
-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod
-dontwarn io.flutter.embedding.**
-dontwarn com.google.errorprone.annotations.**
-assumenosideeffects class android.util.Log {
    public static int v(...);
    public static int d(...);
    public static int i(...);
}
