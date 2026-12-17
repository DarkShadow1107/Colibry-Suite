import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

val releaseProperties = Properties().apply {
    val source = rootProject.file("keystore.properties")
    if (source.exists()) source.inputStream().use { load(it) }
}

android {
    namespace = "com.colibry.browser"
    compileSdk = 36
    ndkVersion = "28.2.13676358"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "com.colibry.browser"
        minSdk = 26
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        multiDexEnabled = true
    }

    signingConfigs {
        create("release") {
            val path = releaseProperties.getProperty("storeFile") ?: System.getenv("ZENITH_KEYSTORE_PATH")
            if (path != null) {
                storeFile = file(path)
                storePassword = releaseProperties.getProperty("storePassword") ?: System.getenv("ZENITH_KEYSTORE_PASSWORD")
                keyAlias = releaseProperties.getProperty("keyAlias") ?: System.getenv("ZENITH_KEY_ALIAS")
                keyPassword = releaseProperties.getProperty("keyPassword") ?: System.getenv("ZENITH_KEY_PASSWORD")
            }
        }
    }
    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            signingConfig = if (signingConfigs.getByName("release").storeFile != null) signingConfigs.getByName("release") else signingConfigs.getByName("debug")
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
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
}

flutter {
    source = "../.."
}

repositories {
    // Mozilla's Maven repo is the source for GeckoView. We declare it
    // at the project level (not in `settings.gradle.kts`) so the
    // Flutter engine's own Maven repo still resolves for
    // `io.flutter:*`.
    maven { setUrl("https://maven.mozilla.org/maven2/") }
}

dependencies {
    // GeckoView — Mozilla's Android embedder for the Gecko engine.
    // This is the binary AAR that ships the Gecko `.so` files. We do
    // not ship a fork of Gecko. The AAR is downloaded from
    // maven.mozilla.org and packed into the APK as `libgeckoview.so`.
    //
    // Track https://firefox-source-docs.mozilla.org/mobile/android/ for
    // upstream changes. The version string is `<firefox-version>.<build>`.
    // 152.0.x is the latest published stable at the time of writing.
    implementation("org.mozilla.geckoview:geckoview:152.0.20260612001812")
}
