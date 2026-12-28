# The text recognition plugin mentions scripts that this app does not include:
# number plates use Latin letters only.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# ML Kit creates these by name. Without their constructors every reading fails,
# in release builds only.
-keep class * implements com.google.firebase.components.ComponentRegistrar { void <init>(); }
