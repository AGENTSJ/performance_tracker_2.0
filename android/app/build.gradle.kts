plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.agentsj.performancetracker"
    // 36: auth0_flutter v3 (androidx.browser 1.10) needs it; needs AGP 8.9.1+.
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        applicationId = "com.agentsj.performancetracker"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdkVersion(31)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        // Auth0 login redirect (auth0_flutter). Must match AUTH0_DOMAIN and
        // AUTH0_SCHEME in lib/core/auth/auth0.config.dart. The callback URL
        // registered in the Auth0 application is
        // <scheme>://<domain>/android/<applicationId>/callback.
        manifestPlaceholders += mapOf(
            "auth0Domain" to "dev-viu4nlvs6ldrae3n.us.auth0.com",
            "auth0Scheme" to "com.agentsj.performancetracker",
        )
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}
