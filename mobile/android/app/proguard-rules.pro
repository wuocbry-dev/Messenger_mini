# Release shrinking (R8) rules.

# Agora RTC: the native SDK calls back into these classes through JNI and
# reflection, so R8 must not rename or drop them.
-keep class io.agora.** { *; }
-dontwarn io.agora.**

# flutter_local_notifications stores notification details with Gson.
-keep class com.dexterous.** { *; }
-keepattributes Signature
-keepattributes *Annotation*

# CallService is started by class name from MainActivity.
-keep class com.team503.messenger_mini.** { *; }
