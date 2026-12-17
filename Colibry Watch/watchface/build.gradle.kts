import com.colibry.gradle.GenerateWatchFaceTokens

plugins {
    id("com.android.application")
}

/**
 * Watch Face Format packages published through Watch Face Push.
 *
 * Every flavor is a complete WFF watch face APK with its own package name
 * (`com.colibry.watch.watchfacepush.<face>`), matching the package of the Wear
 * bridge that calls the Watch Face Push API. The APKs contain no code.
 */
android {
    namespace = "com.colibry.watch.watchface"
    compileSdk = 36

    defaultConfig {
        applicationId = "com.colibry.watch.watchfacepush.default"
        minSdk = 33
        targetSdk = 36
        versionCode = providers.gradleProperty("colibryCode").orNull?.toInt() ?: 95
        versionName = providers.gradleProperty("colibryName").orNull ?: "0.95.0"
    }

    enableKotlin = false

    flavorDimensions += "face"
    productFlavors {
        listOf(
            "tetris", "flip", "aurora", "orbit", "analog",
            "digital", "equalizer", "starfield", "matrix", "tetromino",
        ).forEach { face ->
            create(face) {
                dimension = "face"
                applicationId = "com.colibry.watch.watchfacepush.$face"
            }
        }
    }

    buildTypes {
        release {
            // The watch face packages must use a different signing key than
            // the Wear bridge. Debug signing provides that separation for local
            // builds; supply a dedicated watch-face keystore for production.
            signingConfig = signingConfigs.getByName("debug")
            // Strips the dex output so the package contains only manifest,
            // resources and META-INF, as Watch Face Push requires.
            isMinifyEnabled = true
            isShrinkResources = false
        }
        debug {
            isMinifyEnabled = true
        }
    }
}

tasks.register<Sync>("publishWatchFaces") {
    from(layout.buildDirectory.dir("outputs/apk")) {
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
    into(rootProject.layout.projectDirectory.dir("dist/watchfaces"))
}

tasks.matching { it.name == "assembleRelease" }.configureEach {
    finalizedBy("publishWatchFaces")
}

val generateTokens by tasks.registering(GenerateWatchFaceTokens::class) {
    dependsOn("assembleRelease")
    apkDirectory.set(layout.buildDirectory.dir("outputs/apk"))
    marketplacePackage.set("com.colibry.watch")
    outputFile.set(layout.buildDirectory.file("generated/watchface-tokens/tokens.json"))
}
