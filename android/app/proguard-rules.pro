# R8 runs on every release build with proguard-android-optimize.txt.
#
# No app-specific keep rules are needed today:
# - kotlinx.serialization: models use the compiler plugin's generated serializers
#   (reified decodeFromString/encodeToString), and the library's bundled consumer
#   rules keep the generated serializer() accessors. JSON keys come from the
#   generated descriptors, so renaming does not change stored state.
# - Manifest components (MainActivity, TanglesActivity, the FileProvider) are
#   kept by AAPT's generated rules.
# - androidx.graphics.path's JNI methods are kept by the default
#   "keepclasseswithmembernames ... native <methods>" rule.
# - No Class.forName, ServiceLoader, Resources.getIdentifier or other reflection.
#
# Add a precise -keep rule here, with a reason, if that changes.

# Tangles' web view calls TanglesActivity.Bridge.share() from JavaScript by
# name (mandaza-shell.js), so R8 must keep the @JavascriptInterface methods.
-keepclassmembers class com.lukesteuber.mandaza.TanglesActivity$Bridge {
    @android.webkit.JavascriptInterface <methods>;
}
