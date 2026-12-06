# VT Rides Release R8 / ProGuard Rules

-keepattributes *Annotation*
-keepattributes Signature,InnerClasses,EnclosingMethod

# Flutter & app package
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.embedding.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class ng.com.victoriatravels.vtrides.** { *; }

# Flutter Play Store deferred components (optional, not bundled)
-dontwarn com.google.android.play.core.**

# Google Play Services / Google Sign-In / Firebase
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.android.gms.**
-keep class com.google.firebase.** { *; }
-dontwarn com.google.firebase.**

# Google ML Kit (Face Detection)
-keep class com.google.mlkit.** { *; }
-dontwarn com.google.mlkit.**

# Local notifications (scheduled jobs)
-keep class com.dexterous.** { *; }
-dontwarn com.dexterous.**

# Flutter Secure Storage / Tink / Conscrypt
-keep class com.it_nomads.fluttersecurestorage.** { *; }
-keep class com.google.crypto.tink.** { *; }
-dontwarn com.google.crypto.tink.**
-dontwarn org.conscrypt.**
-dontwarn org.bouncycastle.**
-dontwarn org.openjsse.**
-dontwarn javax.annotation.**
