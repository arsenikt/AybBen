import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Постоянный ключ подписи лежит вне репозитория, в закрытой папке AybBenManager (см. tools/signing/create_key.ps1).
val managerDir = System.getenv("AYBBEN_MANAGER")?.let { file(it) } ?: rootProject.file("../../AybBenManager")
val keyFile = managerDir.resolve("keys/key.properties")
// Только для переходной версии 1.0.3: она должна встать поверх 1.0.2, подписанной отладочным ключом.
val legacySigning = System.getenv("AYBBEN_LEGACY_SIGNING") == "1"
val keyProps = Properties().apply { if (keyFile.exists()) keyFile.inputStream().use { load(it) } }

android {
    namespace = "com.aybben.aybben"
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
        applicationId = "com.aybben.aybben"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (keyFile.exists()) {
            create("release") {
                storeFile = file(keyProps.getProperty("storeFile"))
                storePassword = keyProps.getProperty("storePassword")
                keyAlias = keyProps.getProperty("keyAlias")
                keyPassword = keyProps.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName(if (legacySigning) "debug" else "release")
        }
    }
}

// Без ключа релиз не собирается: молча подписать его отладочным ключом нельзя.
gradle.taskGraph.whenReady {
    val release = allTasks.any { it.project == project && it.name in setOf("packageRelease", "packageReleaseBundle") }
    if (release && legacySigning && android.defaultConfig.versionName != "1.0.3") {
        throw GradleException("Старой подписью можно собрать только 1.0.3")
    }
    if (release && !legacySigning && !keyFile.exists()) {
        throw GradleException("Нет ${keyFile}. Один раз запустите tools/signing/create_key.ps1")
    }
}

flutter {
    source = "../.."
}
