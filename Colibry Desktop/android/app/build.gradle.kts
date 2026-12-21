import java.util.Properties
import java.io.File
import java.io.FileInputStream
import java.security.MessageDigest

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("keystore.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
}

// A local, pinned native runtime can be packaged without importing pr's
// separate Android app, terminal UI or Gradle modules.
val fedoraRuntime = providers.environmentVariable("COLIBRY_PROOT_CHECKOUT").orNull?.let { checkout ->
    val source = File(checkout).canonicalFile
    val binaries = source.resolve("android/proot-engine/src/main/jniLibs")
    val hashes = mapOf(
        "libpr-cli.so" to "aedcd12ac05b56b9a86357a7fd7a58f80b2fde7786313adf06fe08add3c8d42f",
        "libproot-loader.so" to "bb6a367bdce77a5778f8462b2f0fb46d03bf3c1ef4779ff463b06339ab08f607",
        "libproot.so" to "7cfa5d44c7b263ce25bf4433cd4911fb2a61a483189b08fffe4dca23f916a9c4",
    )
    require(source.resolve("LICENSE").isFile) { "The pinned PRoot checkout is missing its license" }
    require(binaries.list()?.toSet() == setOf("arm64-v8a") &&
        binaries.resolve("arm64-v8a").list()?.toSet() == hashes.keys) {
        "Use the pinned Colibry PRoot checkout described in FEDORA.md"
    }
    for ((name, expected) in hashes) {
        val binary = binaries.resolve("arm64-v8a/$name")
        val digest = MessageDigest.getInstance("SHA-256").digest(binary.readBytes())
            .joinToString("") { "%02x".format(it) }
        require(digest == expected) { "Unexpected Fedora runtime binary: $name" }
    }
    binaries
}

android {
    namespace = "com.colibry.desktop"
    compileSdk = 36
    ndkVersion = "28.2.13676358"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    buildFeatures {
        compose = true
    }

    defaultConfig {
        applicationId = "com.colibry.desktop"
        minSdk = 34
        targetSdk = 36
        versionCode = providers.gradleProperty("colibryCode").orNull?.toInt() ?: 100
        versionName = providers.gradleProperty("colibryName").orNull ?: "0.96.0"
    }

    signingConfigs {
        create("release") {
            if (keystoreProperties["storeFile"] != null) {
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
            } else if (System.getenv("ZENITH_KEYSTORE_PATH") != null) {
                storeFile = file(System.getenv("ZENITH_KEYSTORE_PATH"))
                storePassword = System.getenv("ZENITH_KEYSTORE_PASSWORD")
                keyAlias = System.getenv("ZENITH_KEY_ALIAS")
                keyPassword = System.getenv("ZENITH_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
            signingConfig = if (keystoreProperties["storeFile"] != null || System.getenv("ZENITH_KEYSTORE_PATH") != null) signingConfigs.getByName("release") else signingConfigs.getByName("debug")
        }
    }

    splits {
        abi {
            isEnable = true
            reset()
            include("armeabi-v7a", "arm64-v8a", "x86_64")
            isUniversalApk = true
        }
    }

    packaging {
        if (fedoraRuntime != null) {
            jniLibs.useLegacyPackaging = true
            jniLibs.keepDebugSymbols += setOf("**/libpr-cli.so", "**/libproot*.so")
        }
        resources {
            excludes += "/META-INF/{AL2.0,LGPL2.1}"
        }
    }
    if (fedoraRuntime != null) sourceSets.getByName("main").jniLibs.srcDir(fedoraRuntime)
}

dependencies {
    val composeBom = platform("androidx.compose:compose-bom:2024.10.00")
    implementation(composeBom)
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.ui:ui-tooling-preview")
    implementation("androidx.compose.material3:material3:1.3.1")
    implementation("androidx.activity:activity-compose:1.9.3")
    implementation("androidx.fragment:fragment:1.8.5")
    implementation("androidx.lifecycle:lifecycle-runtime-compose:2.8.7")
    implementation("androidx.navigation:navigation-compose:2.8.5")

    // Cast SDK for Chromecast (B)
    implementation("com.google.android.gms:play-services-cast-framework:21.4.0")
    implementation("androidx.mediarouter:mediarouter:1.7.0")

    // Coroutines
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.8.1")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-play-services:1.8.1")

    // Lifecycle
    implementation("androidx.lifecycle:lifecycle-service:2.8.7")

    debugImplementation("androidx.compose.ui:ui-tooling")
}
