import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Where the key for releases is and how to open it. Never in git. Without it the
// build is signed with the debug key, which is only good for trying things out.
val releaseKey = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use(::load)
}

// A copy for trying things out, beside the real app and apart from its data.
val isCheckApp = project.hasProperty("checkApp")
if (!isCheckApp && file("google-services.json").isFile) {
    apply(plugin = "com.google.gms.google-services")
}

// An app for others must have the real key, or it could never be updated:
// flutter build apk --release --android-project-arg=publicRelease=true
if (project.hasProperty("publicRelease")) {
    check(!releaseKey.isEmpty) { "android/key.properties is missing. A public release needs the release key." }
}

android {
    namespace = "io.github.mvrk33.plantcare"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Can never change, or phones would see a different app.
        applicationId = "io.github.mvrk33.plantcare"
        if (isCheckApp) applicationIdSuffix = ".check"
        manifestPlaceholders["appLabel"] = if (isCheckApp) "PlantCare check" else "PlantCare"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Compressed, as everybody downloads the file itself.
    packaging { jniLibs { useLegacyPackaging = true } }

    signingConfigs {
        if (!releaseKey.isEmpty) {
            create("release") {
                storeFile = file(releaseKey.getProperty("storeFile"))
                storePassword = releaseKey.getProperty("storePassword")
                keyAlias = releaseKey.getProperty("keyAlias")
                keyPassword = releaseKey.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (releaseKey.isEmpty || isCheckApp) "debug" else "release")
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

dependencies {
    // For IntentCompat, see Updates.kt.
    implementation("androidx.core:core:1.18.0")
}
