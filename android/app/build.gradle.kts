import groovy.json.JsonSlurper
import java.util.Base64

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// "flutter run" lancé depuis le terminal ignore les profils Android Studio.
// Pour ce seul cas, le poste peut autoriser une cible de développement
// dans .env.dev.target, fichier local ignoré par Git, distinct du JSON.
// Ne rien importer si Flutter a reçu une configuration, même incomplète.
fun hasExplicitTarget(): Boolean {
    val defines = providers.gradleProperty("dart-defines").orNull ?: return false
    return defines.split(',').any { encoded ->
        val name = runCatching {
            String(Base64.getDecoder().decode(encoded), Charsets.UTF_8).substringBefore('=')
        }.getOrNull()
        name == null || name in setOf(
            "ROLEAP_ENV", "ROLEAP_TARGET", "SUPABASE_PROJECT_REF", "SUPABASE_PUBLISHABLE_KEY"
        )
    }
}

fun localDevConfig(): Pair<String, String>? {
    if (hasExplicitTarget()) return null
    val root = rootProject.layout.projectDirectory
    val target = providers.fileContents(root.file("../.env.dev.target")).asText
        .orNull?.trim() ?: return null
    if (!target.matches(Regex("dev:[a-z0-9]{20}"))) return null

    val json = providers.fileContents(root.file("../.env.dev.json")).asText.orNull ?: return null
    val config = runCatching { JsonSlurper().parseText(json) as? Map<*, *> }.getOrNull()
        ?: return null
    if (config["ROLEAP_ENV"] != "dev" || config["SUPABASE_PROJECT_REF"] != target.removePrefix("dev:")) {
        return null
    }
    val key = config["SUPABASE_PUBLISHABLE_KEY"] as? String ?: return null
    if (!key.matches(Regex("sb_publishable_[A-Za-z0-9_-]{16,}"))) return null
    // Seuls la cible validée et le paramètre publiable vont dans l'APK de debug.
    // Le fichier JSON n'est jamais ajouté aux ressources de l'application.
    return target to key
}

android {
    namespace = "com.example.roleap"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion
    buildFeatures { buildConfig = true }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        buildConfigField("String", "ROLEAP_DEV_TARGET", "\"\"")
        buildConfigField("String", "ROLEAP_DEV_KEY", "\"\"")
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.roleap"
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

    buildTypes {
        getByName("debug") {
            localDevConfig()?.let { (target, key) ->
                buildConfigField("String", "ROLEAP_DEV_TARGET", "\"$target\"")
                buildConfigField("String", "ROLEAP_DEV_KEY", "\"$key\"")
            }
        }
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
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
