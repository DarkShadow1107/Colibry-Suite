import java.util.Properties
import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
}

val signing = Properties().apply {
    rootProject.file("keystore.properties").takeIf { it.isFile }?.inputStream()?.use { load(it) }
}
fun secret(key: String, env: String): String? =
    signing.getProperty(key) ?: System.getenv("ZENITH_KEYSTORE_$env")

android {
    namespace = "com.colibry.ui"
    compileSdk = 36
    defaultConfig {
        applicationId = "com.colibry.ui"
        minSdk = 31
        targetSdk = 36
        versionCode = providers.gradleProperty("colibryCode").orNull?.toInt() ?: 1
        versionName = providers.gradleProperty("colibryName").orNull ?: "0.1.0"
    }
    buildFeatures { compose = true }
    sourceSets.getByName("main").assets.srcDir(rootProject.file("../packages/zenith_ui/assets/fonts"))
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    splits.abi {
        isEnable = true
        reset()
        include("armeabi-v7a", "arm64-v8a", "x86_64")
        isUniversalApk = false
    }
    signingConfigs.create("release") {
        secret("storeFile", "PATH")?.let { storeFile = file(it) }
        storePassword = secret("storePassword", "PASSWORD")
        keyAlias = signing.getProperty("keyAlias") ?: System.getenv("ZENITH_KEY_ALIAS")
        keyPassword = signing.getProperty("keyPassword") ?: System.getenv("ZENITH_KEY_PASSWORD")
    }
    buildTypes.getByName("release") {
        isMinifyEnabled = true
        isShrinkResources = true
        proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"))
        signingConfig = signingConfigs.getByName(if (secret("storeFile", "PATH") == null) "debug" else "release")
    }
}

kotlin { compilerOptions { jvmTarget.set(JvmTarget.JVM_17) } }

dependencies {
    implementation(platform("androidx.compose:compose-bom:2025.10.01"))
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.material:material-icons-extended:1.7.8")
    implementation("androidx.activity:activity-compose:1.11.0")
    implementation("androidx.lifecycle:lifecycle-runtime-compose:2.9.4")
    implementation("androidx.core:core-ktx:1.17.0")
}
