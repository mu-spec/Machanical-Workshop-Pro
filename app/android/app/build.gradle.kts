// Android app module configuration.
//
// IMPORTANT: this file has never been executed. Gradle builds are prohibited in
// the authoring workspace, so nothing here is claimed as verified — it is
// prepared for the owner to run locally.

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin
    // plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    // Package identity fixed by the owner. Never derive this from the directory
    // name — it is a store identity and cannot change after release.
    namespace = "com.mwp.workshop"
    compileSdk = 36

    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = "17"
    }

    defaultConfig {
        applicationId = "com.mwp.workshop"

        // Android 7.0. Covers ~98% of active devices; below this, SQLite and
        // the vector rendering stack start costing more than the reach is worth.
        minSdk = 24

        // Owner requirement.
        targetSdk = 36

        versionCode = flutter.versionCode
        versionName = flutter.versionName

        // ARM64 only, as specified. This halves the APK and keeps the build
        // honest about which devices are supported.
        ndk {
            abiFilters += listOf("arm64-v8a")
        }
    }

    // ---------------------------------------------------------------------
    // 16 KB page-size compatibility (Android 15+ requirement, enforced from
    // Android 16 for apps targeting SDK 35+).
    //
    // Two parts, and only one of them can be done from Gradle:
    //
    //  1. Native libraries must be page-size agnostic. Flutter's engine .so
    //     files are already built with 16 KB alignment in current stable
    //     releases, and `sqlite3_flutter_libs` ships its own prebuilt binaries
    //     — those are the ones to watch, because they come from a third party.
    //
    //  2. `android:extractNativeLibs` and uncompressed/zipped .so alignment.
    //     AGP 8.x handles the zip alignment when `useLegacyPackaging` is false,
    //     which is the default.
    //
    // NOT VERIFIED. Confirming this requires a real build and a check of the
    // APK's ELF segment alignment plus a run on a 16 KB-page device. That is
    // recorded as an open item, not a completed task.
    // ---------------------------------------------------------------------
    packaging {
        jniLibs {
            useLegacyPackaging = false
        }
        resources {
            excludes += setOf(
                "META-INF/AL2.0",
                "META-INF/LGPL2.1",
            )
        }
    }

    buildTypes {
        release {
            // Left on for Batch 1 so the owner can profile a realistic build.
            // Enabling R8 from the first release build surfaces keep-rule
            // problems early rather than at submission time.
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
            // Signed with the debug key until the owner supplies a release
            // keystore. This must be changed before any distribution.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}
