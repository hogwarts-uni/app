import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasKeystoreProperties = keystorePropertiesFile.exists()
if (hasKeystoreProperties) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

android {
    namespace = "cc.ebichu.asfaloth"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "cc.ebichu.asfaloth"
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

    signingConfigs {
        getByName("debug") {
            isV1SigningEnabled = true
        }
        if (hasKeystoreProperties) {
            val storePasswordValue = keystoreProperties.getProperty("storePassword")?.takeIf { it.isNotBlank() }
                ?: error("android/key.properties must define storePassword")
            val keyAliasValue = keystoreProperties.getProperty("keyAlias")?.takeIf { it.isNotBlank() }
                ?: error("android/key.properties must define keyAlias")
            val storeFileValue = keystoreProperties.getProperty("storeFile")?.takeIf { it.isNotBlank() }
                ?: error("android/key.properties must define storeFile")
            create("release") {
                keyAlias = keyAliasValue
                keyPassword = keystoreProperties.getProperty("keyPassword")?.takeIf { it.isNotBlank() } ?: storePasswordValue
                storeFile = rootProject.file(storeFileValue)
                storePassword = storePasswordValue
                isV1SigningEnabled = true
            }
        }
    }

    buildTypes {
        debug {
            // Use the stable keystore when configured so CI debug/release APKs can update each other.
            signingConfig =
                if (hasKeystoreProperties) {
                    signingConfigs.getByName("release")
                } else {
                    signingConfigs.getByName("debug")
                }
        }
        release {
            // Falls back to the template debug key for local development when no keystore is configured.
            signingConfig =
                if (hasKeystoreProperties) {
                    signingConfigs.getByName("release")
                } else {
                    signingConfigs.getByName("debug")
                }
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
