import java.util.Base64
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing comes from android/key.properties (git-ignored) or from the environment.
// Neither the keystore nor its passwords belong in the repository. See docs/release-signing.md.
val keyProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}

fun signingValue(property: String, variable: String): String? =
    (keyProperties.getProperty(property) ?: System.getenv(variable))?.takeIf { it.isNotBlank() }

val signing = listOf(
    "storeFile" to "ANDROID_KEYSTORE_FILE",
    "storePassword" to "ANDROID_KEYSTORE_PASSWORD",
    "keyAlias" to "ANDROID_KEY_ALIAS",
    "keyPassword" to "ANDROID_KEY_PASSWORD",
).associate { (property, variable) -> property to signingValue(property, variable) }

// A relative storeFile is read from the android/ directory.
val releaseStore = signing["storeFile"]?.let { rootProject.file(it) }
val signingProblem: String? = when {
    signing.values.any { it == null } ->
        "missing " + signing.filterValues { it == null }.keys.joinToString()
    releaseStore?.isFile != true -> "no keystore at $releaseStore"
    else -> null
}

// The Maps key comes from MAPS_ANDROID_KEY or android/local.properties (git-ignored), never from env/*.json.
val localProperties = Properties().apply {
    val file = rootProject.file("local.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}
val mapsAndroidKey: String =
    System.getenv("MAPS_ANDROID_KEY") ?: localProperties.getProperty("MAPS_ANDROID_KEY") ?: ""

// Flutter passes --dart-define values to Gradle as comma-separated base64.
val mapsEnabled: Boolean = (project.findProperty("dart-defines") as String?)
    ?.split(",")
    ?.any { String(Base64.getDecoder().decode(it)) == "MAPS_ENABLED=true" } == true

android {
    namespace = "com.takemyhelp.customer"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.takemyhelp.customer"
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
        manifestPlaceholders["mapsAndroidKey"] = mapsAndroidKey
    }

    signingConfigs {
        if (signingProblem == null) {
            create("release") {
                storeFile = releaseStore
                storePassword = signing["storePassword"]
                keyAlias = signing["keyAlias"]
                keyPassword = signing["keyPassword"]
            }
        }
    }

    buildTypes {
        release {
            // Never the debug key. Without a configuration the check below stops the build.
            signingConfig = signingConfigs.findByName("release")
        }
    }
}

val checkReleaseSigning = tasks.register("checkReleaseSigning") {
    val problem = signingProblem
    doLast {
        if (problem != null) {
            throw GradleException(
                "Release signing is not configured: $problem. " +
                    "Add android/key.properties or the ANDROID_KEYSTORE_* variables " +
                    "(docs/release-signing.md). Debug builds do not need it.",
            )
        }
    }
}
tasks.matching { it.name == "preReleaseBuild" }.configureEach { dependsOn(checkReleaseSigning) }

// A build with the map switched on but no key would ship a blank map.
val checkMapsKey = tasks.register("checkMapsKey") {
    val missing = mapsEnabled && mapsAndroidKey.isBlank()
    doLast {
        if (missing) {
            throw GradleException(
                "MAPS_ENABLED is true but there is no Maps key. Set MAPS_ANDROID_KEY in " +
                    "android/local.properties or the environment (docs/maps-integration-setup.md).",
            )
        }
    }
}
tasks.matching { it.name == "preBuild" }.configureEach { dependsOn(checkMapsKey) }

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
