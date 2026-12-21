import com.colibry.gradle.StageWatchFaceAssets
import java.util.Properties

plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.compose)
}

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
        versionCode = providers.gradleProperty("colibryCode").orNull?.toInt() ?: 101
        versionName = providers.gradleProperty("colibryName").orNull ?: "0.96.1"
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
}

// Only the phone needs the catalog. A Wear-only build never stages face packages.
androidComponents.onVariants { variant ->
    val stage = tasks.register<StageWatchFaceAssets>(variant.computeTaskName("stage", "WatchFaceAssets")) {
        dependsOn(":watchface:generateTokens")
        // dist/watchfaces shares dist/ with the Wear companion copy; keep the
        // task order explicit for Gradle's overlapping-output validation.
        mustRunAfter(":wear:copyWearRelease")
        filesToStage.from(
            rootProject.fileTree("dist/watchfaces") { include("*.apk") },
            rootProject.fileTree("watchface/src/main/res/drawable-nodpi") { include("*_hand.png") },
            rootProject.layout.projectDirectory.file("watchface/build/generated/watchface-tokens/tokens.json"),
        )
    }
    checkNotNull(variant.sources.assets).addGeneratedSourceDirectory(stage, StageWatchFaceAssets::outputDirectory)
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
