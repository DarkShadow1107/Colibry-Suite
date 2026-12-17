import java.util.Properties

plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.compose)
}

val watchFaceAssets = layout.buildDirectory.dir("generated/watchfaceAssets")

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("keystore.properties")
if (keystorePropertiesFile.exists()) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
}

android {
    namespace = "com.colibry.watch.phone"
    compileSdk {
        version = release(36)
    }
    defaultConfig {
        applicationId = "com.colibry.watch"
        minSdk = 26
        targetSdk = 36
        versionCode = providers.gradleProperty("colibryCode").orNull?.toInt() ?: 95
        versionName = providers.gradleProperty("colibryName").orNull ?: "0.95.0"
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
            signingConfig = if (keystoreProperties["storeFile"] != null || System.getenv("ZENITH_KEYSTORE_PATH") != null)
                signingConfigs.getByName("release") else signingConfigs.getByName("debug")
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
    buildFeatures {
        compose = true
        buildConfig = true
    }
    sourceSets.getByName("main").assets.directories.add(watchFaceAssets.get().asFile.absolutePath)
}

val syncWatchFaceAssets by tasks.registering(Sync::class) {
    dependsOn(":watchface:generateTokens")
    from(rootProject.layout.projectDirectory.dir("watchface/build/outputs/apk")) {
        include("**/*.apk")
        eachFile {
            relativePath = org.gradle.api.file.RelativePath(true, name)
        }
        rename { name ->
            val base = name.removeSuffix(".apk")
            val face = base.split('-').firstOrNull { it != "watchface" && it != "release" } ?: base
            "$face.apk"
        }
    }
    from(rootProject.layout.projectDirectory.file("watchface/build/generated/watchface-tokens/tokens.json"))
    into(watchFaceAssets.map { it.dir("watchfaces") })
}

tasks.named("preBuild") {
    dependsOn(syncWatchFaceAssets)
}

dependencies {
    implementation(project(":shared"))
    implementation(libs.androidx.core.ktx)
    implementation(libs.androidx.activity.compose)
    implementation(libs.androidx.lifecycle.runtime.ktx)
    implementation(platform(libs.androidx.compose.bom))
    implementation(libs.androidx.compose.ui)
    implementation(libs.androidx.compose.ui.graphics)
    implementation(libs.androidx.compose.ui.tooling.preview)
    implementation(libs.androidx.compose.foundation)
    implementation(libs.androidx.compose.animation)
    implementation(libs.androidx.compose.material3)
    implementation(libs.androidx.compose.material.icons.extended)
    implementation(libs.play.services.wearable)
    debugImplementation(libs.androidx.compose.ui.tooling)
}
