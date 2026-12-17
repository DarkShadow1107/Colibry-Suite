plugins {
    `kotlin-dsl`
}

repositories {
    google()
    mavenCentral()
    // Required by the Watch Face Push validator.
    maven {
        url = uri("https://jitpack.io")
        content {
            includeGroup("com.github.xgouchet")
        }
    }
}

dependencies {
    implementation("com.google.android.wearable.watchface.validator:validator-push:1.1.0-alpha01") {
        // The validator ships aapt2-proto 8.7.3, which is older than the one
        // AGP 9.3.2 uses. Mixing them breaks resource linking with a
        // NoSuchMethodError (setSdkVersionMinor).
        exclude(group = "com.android.tools.build", module = "aapt2-proto")
    }
    implementation("com.android.tools.build:aapt2-proto:9.3.2-15703166")
}
