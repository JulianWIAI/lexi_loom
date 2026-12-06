plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.julianwiai.lexiloom"
    // permission_handler_android ^14.1.1 (overridden to fix vosk_flutter's v1-embedding
    // transitive dep) requires compileSdk >= 37.  flutter.compileSdkVersion is 36; override here.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // flutter_local_notifications v18+ requires Java 8 desugaring for the
        // java.time APIs it uses on API < 26. Without this the AAR metadata
        // check fails with "core library desugaring to be enabled".
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.julianwiai.lexiloom"
        // minSdk 21 (Android 5.0) is the minimum required by flutter_tts
        // and Flutter itself since v3.3. See docs/DECISIONS.md.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Replace with a production keystore before distributing the APK.
            // Signing with the debug keys for now so `flutter run --release` works
            // for sideload testing. See docs/HANDOFF_app.md "Release / signing" section.
            signingConfig = signingConfigs.getByName("debug")

            // Enable R8 code shrinking and resource shrinking for release APKs.
            // Keep rules for Vosk, ML Kit, drift/sqlite3 and notifications are in
            // proguard-rules.pro.  The Flutter Gradle plugin adds its own
            // consumer rules automatically.
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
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
    // Required by isCoreLibraryDesugaringEnabled above (flutter_local_notifications).
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
