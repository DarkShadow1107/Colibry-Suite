plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.colibry.center"
    sourceSets.getByName("main") {
        java.srcDir("../../../packages/center_android/kotlin")
        res.srcDir("../../../packages/center_android/res")
    }
    compileSdk = 36
    ndkVersion = flutter.ndkVersion
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
    defaultConfig {
        applicationId = "com.colibry.center"
        minSdk = 26
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }
    val signingPath = System.getenv("ZENITH_KEYSTORE_PATH")
    signingConfigs {
        if (signingPath != null) create("release") {
            storeFile = file(signingPath)
            storePassword = System.getenv("ZENITH_KEYSTORE_PASSWORD")
            keyAlias = System.getenv("ZENITH_KEY_ALIAS")
            keyPassword = System.getenv("ZENITH_KEY_PASSWORD")
        }
    }
    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (signingPath == null) "debug" else "release")
        }
    }
}

flutter { source = "../.." }
dependencies {
    implementation("androidx.work:work-runtime:2.10.1")
    implementation("androidx.core:core-ktx:1.15.0")
}
