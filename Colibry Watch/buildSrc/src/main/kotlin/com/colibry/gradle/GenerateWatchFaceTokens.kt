package com.colibry.gradle

import com.google.android.wearable.watchface.validator.client.DwfValidatorFactory
import org.gradle.api.DefaultTask
import org.gradle.api.GradleException
import org.gradle.api.file.DirectoryProperty
import org.gradle.api.file.RegularFileProperty
import org.gradle.api.provider.Property
import org.gradle.api.tasks.Input
import org.gradle.api.tasks.InputDirectory
import org.gradle.api.tasks.OutputFile
import org.gradle.api.tasks.PathSensitive
import org.gradle.api.tasks.PathSensitivity
import org.gradle.api.tasks.TaskAction

/**
 * Validates every Watch Face Format APK and writes the tokens Watch Face Push
 * requires to install them. The validator is the official Google artifact.
 */
abstract class GenerateWatchFaceTokens : DefaultTask() {
    @get:InputDirectory
    @get:PathSensitive(PathSensitivity.RELATIVE)
    abstract val apkDirectory: DirectoryProperty

    /** Package name of the app that calls Watch Face Push (the Wear bridge). */
    @get:Input
    abstract val marketplacePackage: Property<String>

    @get:OutputFile
    abstract val outputFile: RegularFileProperty

    @TaskAction
    fun generate() {
        val validator = DwfValidatorFactory.create()
        val apks = apkDirectory.get().asFile
            .walkTopDown()
            .filter { file -> file.isFile && file.extension == "apk" }
            .sortedBy { it.name }
            .toList()
        if (apks.isEmpty()) {
            throw GradleException("No watch face APKs found in ${apkDirectory.get().asFile}")
        }
        val entries = apks.map { apk ->
            val result = validator.validate(apk, marketplacePackage.get())
            val failures = result.failures()
            if (failures.isNotEmpty()) {
                val error = GradleException("Watch face validation failed for ${apk.name}")
                failures.forEach { failure ->
                    error.addSuppressed(SecurityException(failure.toString()))
                }
                throw error
            }
            val token = result.validationToken()
            if (token.isEmpty()) {
                throw GradleException("No validation token generated for ${apk.name}")
            }
            val face = apk.nameWithoutExtension
                .split('-')
                .firstOrNull { it != "watchface" && it != "release" }
                ?: apk.nameWithoutExtension
            "\"$face\": \"$token\""
        }
        val output = outputFile.get().asFile
        output.parentFile.mkdirs()
        output.writeText("{\n  " + entries.joinToString(",\n  ") + "\n}\n")
        logger.lifecycle("Validated ${apks.size} watch face package(s).")
    }
}
