# The local editor calls this method by name through WebView.
-keepattributes RuntimeVisibleAnnotations
-keepclassmembers class com.colibry.coder.MainActivity$EditorApi {
    @android.webkit.JavascriptInterface <methods>;
}
