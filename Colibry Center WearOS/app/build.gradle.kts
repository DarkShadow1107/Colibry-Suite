plugins {
    alias(libs.plugins.android.application)
}

android {
    // Both clients compile the same Store and update worker, with distinct application IDs.
    namespace = "com.colibry.center"
    compileSdk { version = release(36) }
    defaultConfig {
        applicationId = "com.colibry.center.wear"
        minSdk = 30
        targetSdk = 36
        versionCode = providers.gradleProperty("colibryCode").orNull?.toInt() ?: 100
        versionName = providers.gradleProperty("colibryName").orNull ?: "0.96.0"
    }
    sourceSets.getByName("main") {
        kotlin.srcDir("../../packages/center_android/kotlin")
        kotlin.srcDir("../../packages/wear_common/kotlin")
        res.srcDir("../../packages/center_android/res")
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
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }
    splits {
        abi {
            isEnable = true
            reset()
            include("armeabi-v7a", "arm64-v8a", "x86_64")
            isUniversalApk = false
        }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
}

dependencies {
    implementation("androidx.work:work-runtime:2.10.1")
}
