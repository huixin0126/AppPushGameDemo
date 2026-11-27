plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    // FCM：读取 android/app/google-services.json
    id("com.google.gms.google-services")
}

android {
    namespace = "com.aurora.app_push_game_demo"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // ⚠️ 必须和 google-services.json 里的 package_name、EngageLab 控制台里的包名完全一致
        applicationId = "com.enterprise.jpushdemo"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion // EngageLab 插件要求
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        // EngageLab 配置。插件的 AndroidManifest 会引用这些占位符，不用的厂商通道也要留空字符串。
        manifestPlaceholders += mapOf(
            "ENGAGELAB_PRIVATES_APPKEY" to "5eb4c3f2a984cc961e486a26",
            "ENGAGELAB_PRIVATES_CHANNEL" to "developer",
            "ENGAGELAB_PRIVATES_PROCESS" to ":remote",
            "XIAOMI_APPID" to "", "XIAOMI_APPKEY" to "",
            "MEIZU_APPID" to "", "MEIZU_APPKEY" to "",
            "OPPO_APPID" to "", "OPPO_APPKEY" to "", "OPPO_APPSECRET" to "",
            "VIVO_APPID" to "", "VIVO_APPKEY" to "",
            "HONOR_APPID" to "",
            "APP_TCP_SSL" to "",
            "APP_DEBUG" to "true",
            "COUNTRY_CODE" to "",
        )
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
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
