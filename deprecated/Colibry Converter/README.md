# Colibry Converter

Colibry Converter is an Android audio-download and conversion app. Paste a supported YouTube video or playlist link, inspect the retrieved tracks, select an available output format, and start a conversion. Conversion history and user settings are saved locally.

The Android media engine uses yt-dlp for source retrieval and selects an available MediaCodec or FFmpeg encoder for conversion. Supported formats depend on what the device and bundled native components actually report; unavailable formats must not be presented as working. Network service changes, content restrictions, or missing codecs can prevent a conversion. Only download or convert material you have the right to use.

The app preserves its existing package and user data. Android device testing is required for codec support, permissions, downloads, cancellation, and output-file access; Flutter host tests do not establish that a native media conversion works. No app build was run for this pass.
