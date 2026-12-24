import java.util.Base64

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Notifications need this file from the Firebase console. Without it the app
// still builds and runs, only without notifications.
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}

// `--dart-define=APP_BRAND=vibe` builds the same app under its second name. Its
// own ID lets both be installed side by side.
val isVibe = (project.findProperty("dart-defines") as String? ?: "")
    .split(",")
    .any { String(Base64.getDecoder().decode(it)) == "APP_BRAND=vibe" }

android {
    namespace = "com.sapnachat.app"
    // permission_handler 13 is built against API 37.
    compileSdk = maxOf(flutter.compileSdkVersion, 37)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // flutter_local_notifications uses newer Java classes on old phones.
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        applicationId = if (isVibe) "com.vibechat.app" else "com.sapnachat.app"
        manifestPlaceholders["appLabel"] = if (isVibe) "Vibe Chat" else "Sapna Chat"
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

    // The app is in English. Without this, libraries add their texts in 80 more.
    androidResources {
        localeFilters += "en"
    }

    // Compressed native libraries: a much smaller download.
    packaging {
        jniLibs {
            useLegacyPackaging = true
        }
    }

    buildTypes {
        release {
            // Before publishing: add your own signing config here.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

androidComponents {
    onVariants(selector().withBuildType("release")) { variant ->
        // Only emulators use x86.
        variant.packaging.jniLibs.excludes.add("lib/x86*/**")
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}

flutter {
    source = "../.."
}
