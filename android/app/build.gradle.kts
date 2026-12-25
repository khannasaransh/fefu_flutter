import java.util.Properties

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The owner's key, which only the owner has: upload.jks in the project folder,
// and its passwords in local.properties. README.md says how to make it.
val uploadKey = rootProject.file("../upload.jks")
val localPropertiesFile = rootProject.file("local.properties")
val localProperties = Properties().apply {
    if (localPropertiesFile.exists()) localPropertiesFile.inputStream().use { load(it) }
}
val keyProblem: String? =
    if (!uploadKey.exists()) {
        "upload.jks is missing in the project folder"
    } else {
        listOf("KEYSTORE_PASSWORD", "KEY_ALIAS", "KEY_PASSWORD")
            .filter { localProperties.getProperty(it).isNullOrBlank() }
            .takeIf { it.isNotEmpty() }
            ?.let { "android/local.properties has no ${it.joinToString()}" }
    }

android {
    namespace = "com.app.fefu"
    // flutter_local_notifications needs 37, ahead of the Flutter default.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // Needed by flutter_local_notifications for scheduling on older Android.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Final: the stores never let it change (docs/adr/0027-name-and-icon.md).
        applicationId = "com.app.fefu"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (keyProblem == null) {
            create("release") {
                storeFile = uploadKey
                storePassword = localProperties.getProperty("KEYSTORE_PASSWORD")
                keyAlias = localProperties.getProperty("KEY_ALIAS")
                keyPassword = localProperties.getProperty("KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release")
        }
    }
}

// Before anything is compiled, instead of a file that no store and no phone
// takes. The debug key is never used in its place.
if (keyProblem != null) {
    tasks.matching { it.name == "preReleaseBuild" }.configureEach {
        doFirst {
            throw GradleException(
                "A release build needs your signing key, but $keyProblem. " +
                    "See \"Sign the Android app\" in README.md. " +
                    "To try the app on a phone without it, use: flutter run --profile"
            )
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}
