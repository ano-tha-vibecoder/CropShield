# TFLite GPU delegate references a class that isn't shipped (we don't use the GPU delegate).
-dontwarn org.tensorflow.lite.gpu.GpuDelegateFactory$Options
# TFLite is reached via JNI/reflection; don't let R8 strip or rename it.
-keep class org.tensorflow.lite.** { *; }
