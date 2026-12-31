import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val releaseKeys = Properties().apply {
    val local = rootProject.file("key.properties")
    if (local.isFile) local.inputStream().use { load(it) }
}
fun signingValue(property: String, variable: String) =
    providers.environmentVariable(variable).orNull ?: releaseKeys.getProperty(property)

val releaseStore = signingValue("storeFile", "SOLFEGE_STORE_FILE")
val releaseAlias = signingValue("keyAlias", "SOLFEGE_KEY_ALIAS")
val releaseStorePassword = signingValue("storePassword", "SOLFEGE_STORE_PASSWORD")
val releaseKeyPassword = signingValue("keyPassword", "SOLFEGE_KEY_PASSWORD")
val signingReady = listOf(releaseStore, releaseAlias, releaseStorePassword, releaseKeyPassword)
    .all { !it.isNullOrBlank() } &&
    !releaseAlias.equals("androiddebugkey", ignoreCase = true) &&
    !releaseStore.orEmpty().endsWith("debug.keystore", ignoreCase = true)

android {
    namespace = "com.example.solfege_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.solfege_app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            storeFile = releaseStore?.let { rootProject.file(it) }
            storePassword = releaseStorePassword
            keyAlias = releaseAlias
            keyPassword = releaseKeyPassword
        }
    }

    buildTypes {
        release {
            // The original template described the debug fallback below.
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("release")
        }
    }
}

// Preserve existing development installs and their local progress.
androidComponents.onVariants(androidComponents.selector().withBuildType("release")) { variant ->
    variant.applicationId.set("io.github.axmadjan777.solfege")
}

tasks.matching { it.name == "preReleaseBuild" }.configureEach {
    doFirst {
        check(signingReady) {
            "Configure a dedicated release keystore in android/key.properties or SOLFEGE_* signing variables. See README.md."
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
