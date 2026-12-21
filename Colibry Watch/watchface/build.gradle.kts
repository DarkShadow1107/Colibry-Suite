import com.colibry.gradle.GenerateWatchFaceTokens

plugins {
    id("com.android.application")
}

// A pushed package cannot read the companion's preferences. Bake each palette
// into its own validated variant, retaining the original IDs for Midnight.
val faces = listOf("tetris", "flip", "aurora", "orbit", "analog",
    "digital", "equalizer", "starfield", "matrix", "tetromino",
    "pulse", "stride", "summit", "relay", "tempo", "oxygen",
    "lanes", "target", "vitals", "trail", "studio", "circuit",
    "eclipse", "ridge", "metro", "vinyl")
val palettes = listOf("", "emerald", "solar", "cyberpunk", "nothing")
val layoutsByKey = faces.flatMap { face -> palettes.map { (face + it) to face } }.toMap()
val dials = rootProject.layout.projectDirectory.dir("app/src/main/assets/dials")
android {
    namespace = "com.colibry.watch.watchface"
    compileSdk = 36

    defaultConfig {
        applicationId = "com.colibry.watch.watchfacepush.default"
        minSdk = 33
        targetSdk = 36
        versionCode = providers.gradleProperty("colibryCode").orNull?.toInt() ?: 101
        versionName = providers.gradleProperty("colibryName").orNull ?: "0.96.1"
    }

    enableKotlin = false

    flavorDimensions += "face"
    for (key in layoutsByKey.keys) {
        productFlavors.create(key) {
            dimension = "face"
            applicationId = "com.colibry.watch.watchfacepush.$key"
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

androidComponents.onVariants { variant ->
    val key = variant.productFlavors.single { it.first == "face" }.second
    val face = layoutsByKey.getValue(key)
    // Midnight already includes src/<face>/res as its default flavor directory.
    val res = checkNotNull(variant.sources.res)
    if (key != face) res.addStaticSourceDirectory("src/$face/res")
    res.addStaticSourceDirectory(dials.dir(key).asFile.absolutePath)
}

val publishWatchFaces by tasks.registering(Sync::class) {
    dependsOn("assembleRelease")
    from(layout.buildDirectory.dir("outputs/apk")) {
        for (key in layoutsByKey.keys) {
            include("$key/release/watchface-$key-release.apk")
        }
        includeEmptyDirs = false
        eachFile {
            relativePath = org.gradle.api.file.RelativePath(true, name)
        }
        rename { it.removePrefix("watchface-").removeSuffix("-release.apk") + ".apk" }
    }
    into(rootProject.layout.projectDirectory.dir("dist/watchfaces"))
}

tasks.matching { it.name == "assembleRelease" }.configureEach {
    finalizedBy("publishWatchFaces")
}

val generateTokens by tasks.registering(GenerateWatchFaceTokens::class) {
    dependsOn(publishWatchFaces)
    // The Wear companion is copied into dist/ as well. Its Copy task owns the
    // whole dist directory as an output, so tell Gradle the ordering is
    // intentional instead of failing on an implicit-dependency check.
    mustRunAfter(":wear:copyWearRelease")
    apkDirectory.set(rootProject.layout.projectDirectory.dir("dist/watchfaces"))
    expectedCount.set(faces.size * palettes.size)
    marketplacePackage.set("com.colibry.watch")
    outputFile.set(layout.buildDirectory.file("generated/watchface-tokens/tokens.json"))
}
