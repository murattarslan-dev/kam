plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.murattarslan.kam"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.murattarslan.kam"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Ortak TEST imza anahtarı (repoda, şifreler açık). CI'daki ve
    // bilgisayarlardaki tüm test APK'ları bununla imzalanır; böylece yeni
    // sürüm eskisinin üstüne kurulur. MAĞAZA sürümü için ayrı, gizli bir
    // yükleme anahtarı oluşturulacak; o anahtar repoya konmaz.
    signingConfigs {
        create("kamTest") {
            storeFile = file("kam-debug.keystore")
            storePassword = "android"
            keyAlias = "kamdebug"
            keyPassword = "android"
        }
    }

    buildTypes {
        debug {
            signingConfig = signingConfigs.getByName("kamTest")
        }
        release {
            signingConfig = signingConfigs.getByName("kamTest")
        }
    }
}

flutter {
    source = "../.."
}
