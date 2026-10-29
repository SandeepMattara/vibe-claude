plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
}

android {
    namespace = "com.leicalook.app"
    compileSdk = 35

    defaultConfig {
        applicationId = "com.leicalook.app"
        minSdk = 29
        targetSdk = 35
        versionCode = 1
        versionName = "1.0"
        ndk { abiFilters += "arm64-v8a" }
    }

    buildTypes {
        release {
            isMinifyEnabled = false
            // Ký bằng debug key để cài thẳng vào máy (không phát hành lên Store).
            signingConfig = signingConfigs.getByName("debug")
        }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
    buildFeatures { compose = true }
    lint { checkReleaseBuilds = false; abortOnError = false }
    packaging {
        resources.excludes += "/META-INF/{AL2.0,LGPL2.1}"
        jniLibs.pickFirsts += listOf("**/libc++_shared.so")
    }
    // model lớn: không nén để cài nhanh và đọc trực tiếp
    androidResources { noCompress += listOf("onnx", "tflite", "data", "task") }
}

dependencies {
    implementation(platform("androidx.compose:compose-bom:2024.12.01"))
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.foundation:foundation")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.material:material-icons-core")
    implementation("androidx.activity:activity-compose:1.9.3")
    implementation("androidx.lifecycle:lifecycle-viewmodel-compose:2.8.7")
    implementation("androidx.lifecycle:lifecycle-runtime-compose:2.8.7")
    implementation("androidx.core:core-ktx:1.15.0")
    implementation("androidx.exifinterface:exifinterface:1.3.7")

    // Quét QR bằng camera (CameraX) + giải mã/tạo QR hoàn toàn cục bộ (ZXing)
    implementation("androidx.camera:camera-core:1.4.1")
    implementation("androidx.camera:camera-camera2:1.4.1")
    implementation("androidx.camera:camera-lifecycle:1.4.1")
    implementation("androidx.camera:camera-view:1.4.1")
    implementation("com.google.zxing:core:3.5.3")

    // OCR chạy hoàn toàn trên máy (model đóng gói sẵn trong APK, không cần mạng) để đọc bảng thông số Lightroom
    implementation("com.google.mlkit:text-recognition:16.0.1")

    // Công cụ đối tượng (tách / đổi màu / kính): tất cả model chạy trên máy
    implementation("com.microsoft.onnxruntime:onnxruntime-android:1.31.1")   // MobileSAM, SegFormer, bầu trời
    implementation("com.google.ai.edge.litert:litert:1.4.1")                 // selfie_multiclass (tóc/da/áo)
    implementation("com.google.mediapipe:tasks-vision:0.10.26")              // điểm mốc khuôn mặt (đặt kính)
}
