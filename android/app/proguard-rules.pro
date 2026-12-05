# mobile_scanner 5.2.3 only keeps com.google.mlkit.* (one package level).
# ML Kit loads components from nested packages at runtime. R8 full mode must
# retain those classes, otherwise BarcodeScanning.getClient() can fail on start.
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_barcode.** { *; }
