import java.util.Properties

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The owner's key, which only the owner has. README.md says how to make it.
val keyFile = rootProject.file("key.properties")
val key = Properties().apply { if (keyFile.exists()) keyFile.inputStream().use { load(it) } }
val keyProblem: String? = when {
    !keyFile.exists() -> "android/key.properties is missing"
    else -> listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
        .filter { key.getProperty(it).isNullOrBlank() }
        .takeIf { it.isNotEmpty() }
        ?.let { "android/key.properties has no ${it.joinToString()}" }
        ?: key.getProperty("storeFile").takeUnless { rootProject.file(it).exists() }
            ?.let { "there is no key at $it, which android/key.properties names" }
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
                storeFile = rootProject.file(key.getProperty("storeFile"))
                storePassword = key.getProperty("storePassword")
                keyAlias = key.getProperty("keyAlias")
                keyPassword = key.getProperty("keyPassword")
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
