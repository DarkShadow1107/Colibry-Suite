import java.util.Properties

plugins {
    alias(libs.plugins.android.application)
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("keystore.properties")
if (keystorePropertiesFile.exists()) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
}

android {
    namespace = "com.colibry.watch.wear"
    compileSdk {
        version = release(36)
    }
    defaultConfig {
        // Must match the phone companion: the Wear Data Layer only pairs apps
        // with the same package name and signing certificate.
        applicationId = "com.colibry.watch"
        // Watch Face Push's library requires 33; the API itself needs Wear OS 6.
        minSdk = 33
        targetSdk = 36
        if (providers.gradleProperty("colibryArm64").orNull == "true") {
            ndk { abiFilters.add("arm64-v8a") }
        }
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
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    buildFeatures {
        buildConfig = true
    }
}

dependencies {
    implementation(project(":shared"))
    implementation(libs.androidx.core.ktx)
    implementation(libs.play.services.wearable)
    implementation(libs.androidx.wear)
    implementation(libs.androidx.wear.watchfacepush)
    implementation(libs.kotlinx.coroutines.android)
}

// The wear component is not part of the per-ABI phone artifact set, so publish
// its universal release APK to the app's dist folder for adb/Play deployment.
val copyWearRelease by tasks.registering(Copy::class) {
    group = "build"
    description = "Copies the Wear OS APK to the Colibry Watch dist folder."
    val apkDir = layout.buildDirectory.dir("outputs/apk/release")
    from(apkDir.map { it.file("wear-release.apk").asFile })
    into(rootProject.layout.projectDirectory.dir("dist"))
    rename { "Colibry-Watch-wear.apk" }
}

tasks.matching { it.name == "assembleRelease" }.configureEach {
    finalizedBy(copyWearRelease)
}
