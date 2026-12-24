import java.util.Properties
import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

val signing = Properties().apply {
    rootProject.file("keystore.properties").takeIf { it.isFile }?.inputStream()?.use { load(it) }
}
fun secret(key: String, env: String) = signing.getProperty(key) ?: System.getenv(env)

// Only the build host needs Python and network access. No npm lifecycle scripts.
val toolAssets = layout.buildDirectory.dir("generated/coderAssets")
val prepareTools by tasks.registering(Exec::class) {
    val script = rootProject.file("tools/prepare.py")
    inputs.files(script, rootProject.file("tools/packs.lock"))
    outputs.dir(toolAssets)
    commandLine(System.getenv("CODER_PYTHON") ?: "python", "-B", script.absolutePath,
        toolAssets.get().asFile.absolutePath)
    if (gradle.startParameter.isOffline) args("--offline")
}
tasks.named("preBuild").configure { dependsOn(prepareTools) }

android {
    namespace = "com.colibry.coder"
    compileSdk = 36
    defaultConfig {
        applicationId = "com.colibry.coder"
        minSdk = 31
        targetSdk = 36
        versionCode = providers.gradleProperty("colibryCode").orNull?.toInt() ?: 6
        versionName = providers.gradleProperty("colibryName").orNull ?: "0.6.0"
    }
    sourceSets.getByName("main").assets.apply {
        srcDir(toolAssets)
        srcDir(rootProject.file("../packages/zenith_ui/assets/fonts"))
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    splits.abi {
        isEnable = true
        reset()
        include("arm64-v8a")
        isUniversalApk = false
    }
    signingConfigs.create("release") {
        secret("storeFile", "ZENITH_KEYSTORE_PATH")?.let { storeFile = file(it) }
        storePassword = secret("storePassword", "ZENITH_KEYSTORE_PASSWORD")
        keyAlias = secret("keyAlias", "ZENITH_KEY_ALIAS")
        keyPassword = secret("keyPassword", "ZENITH_KEY_PASSWORD")
    }
    buildTypes.getByName("release") {
        isMinifyEnabled = true
        isShrinkResources = true
        proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        signingConfig = signingConfigs.getByName(if (secret("storeFile", "ZENITH_KEYSTORE_PATH") == null) "debug" else "release")
    }
}

kotlin { compilerOptions { jvmTarget.set(JvmTarget.JVM_17) } }

dependencies {
    implementation("androidx.activity:activity-ktx:1.11.0")
    implementation("androidx.core:core-ktx:1.17.0")
    implementation("androidx.lifecycle:lifecycle-runtime-ktx:2.9.4")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.10.2")
}
