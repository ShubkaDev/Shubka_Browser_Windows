# Shubka Browser — правила R8/ProGuard
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class com.pichillilorenzo.flutter_inappwebview_android.** { *; }
-keep class ru.shubka.browser.** { *; }
-dontwarn io.flutter.embedding.**
