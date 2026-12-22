plugins {
    id("com.android.application")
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

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.murattarslan.kam"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["admobAppId"] =
            System.getenv("KAM_ADMOB_APP_ID")?.takeIf { it.isNotEmpty() }
                ?: "ca-app-pub-3940256099942544~3347511713"
    }

    // Ortak TEST imza anahtarı (repoda, şifreler açık). CI'daki ve
    // bilgisayarlardaki tüm test APK'ları bununla imzalanır; böylece yeni
    // sürüm eskisinin üstüne kurulur. MAĞAZA sürümü ayrı, gizli bir yükleme
    // anahtarıyla imzalanır: anahtarın yolu ve şifresi KAM_UPLOAD_KEYSTORE /
    // KAM_UPLOAD_PASSWORD ortam değişkenleriyle gelir (bkz. tool/play),
    // repoya konmaz.
    val uploadKeystore = System.getenv("KAM_UPLOAD_KEYSTORE")?.takeIf { it.isNotEmpty() }
    signingConfigs {
        create("kamTest") {
            storeFile = file("kam-debug.keystore")
            storePassword = "android"
            keyAlias = "kamdebug"
            keyPassword = "android"
        }
        if (uploadKeystore != null) {
            create("kamUpload") {
                storeFile = file(uploadKeystore)
                storePassword = System.getenv("KAM_UPLOAD_PASSWORD")
                keyAlias = "kam-upload"
                keyPassword = System.getenv("KAM_UPLOAD_PASSWORD")
            }
        }
    }

    buildTypes {
        debug {
            signingConfig = signingConfigs.getByName("kamTest")
        }
        release {
            signingConfig = signingConfigs.getByName(
                if (uploadKeystore != null) "kamUpload" else "kamTest"
            )
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_11
    }
}

flutter {
    source = "../.."
}
