import java.io.File
import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// 发布签名：android/key.properties 存在且四个字段齐全时使用独立 release keystore，
// 否则回退到 debug 签名，保证本地调试、外部 PR 与未配置 Secrets 的 CI 仍可构建。
val keystoreProperties = Properties()
val keystorePropertiesFile: File = rootProject.file("key.properties")
val releaseKeystoreFields = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
val hasReleaseKeystore: Boolean = keystorePropertiesFile.exists() &&
    run {
        FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
        releaseKeystoreFields.all { !keystoreProperties.getProperty(it).isNullOrBlank() }
    }

// key.properties 中 storeFile 的相对路径以 android/app/ 为基准（与 Flutter 官方模板一致），
// 也接受绝对路径。
val releaseStoreFile: File? = if (hasReleaseKeystore) {
    val raw = keystoreProperties.getProperty("storeFile").trim()
    val candidate = File(raw)
    if (candidate.isAbsolute) candidate else file(raw)
} else {
    null
}

android {
    namespace = "com.zccc.lyricsbook"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "com.zccc.lyricsbook"
        // 静默打印辅助（PrintDocumentAdapter 直写）与桌面字体栈要求 API 24+
        minSdk = maxOf(flutter.minSdkVersion, 24)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKeystore && releaseStoreFile != null) {
            create("release") {
                storeFile = releaseStoreFile
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (hasReleaseKeystore && releaseStoreFile != null) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

flutter {
    source = "../.."
}
