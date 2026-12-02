import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val releaseKeys: Properties? = rootProject.file("key.properties").takeIf { it.exists() }?.let { file ->
    Properties().apply { file.inputStream().use { load(it) } }
}
/** ABIs named by Flutter's `-Ptarget-platform=android-arm64,...`, if given. */
fun targetAbis(): List<String> {
    val platforms = project.findProperty("target-platform") as String? ?: return emptyList()
    val byPlatform = mapOf(
        "android-arm" to "armeabi-v7a",
        "android-arm64" to "arm64-v8a",
        "android-x64" to "x86_64",
    )
    return platforms.split(",").mapNotNull { byPlatform[it.trim()] }
}

if (releaseKeys == null) {
    logger.warn("android/key.properties not found: release builds are signed with the debug key.")
}

android {
    namespace = "com.team503.messenger_mini"
    // permission_handler_android needs SDK 37 to compile against (targetSdk stays Flutter's).
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.team503.messenger_mini"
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

    // Release signing comes from android/key.properties (git-ignored, see
    // key.properties.example). Without it the release build is signed with
    // the debug key, which is fine for trying it but not for distributing.
    signingConfigs {
        if (releaseKeys != null) {
            create("release") {
                storeFile = rootProject.file(releaseKeys.getProperty("storeFile"))
                storePassword = releaseKeys.getProperty("storePassword")
                keyAlias = releaseKeys.getProperty("keyAlias")
                keyPassword = releaseKeys.getProperty("keyPassword")
            }
        }
    }

    // Smaller APK: drop native libraries the app never loads. Agora ships its
    // optional extensions (AI noise/echo, beauty, background segmentation,
    // face tracking, lip sync, spatial audio, AV1, screen sharing, ...) in
    // full-sdk; calls only use the core SDK (rtc-sdk, ffmpeg, fdkaac,
    // soundtouch, aosl, video encoder/decoder), which stay. Agora loads
    // extensions only when a feature asks for one. The Vulkan validation
    // layer is a debugging aid of the Flutter engine.
    packaging {
        jniLibs {
            excludes += listOf(
                "lib/*/libagora_ai_echo_cancellation_extension.so",
                "lib/*/libagora_ai_noise_suppression_extension.so",
                "lib/*/libagora_audio_beauty_extension.so",
                "lib/*/libagora_clear_vision_extension.so",
                "lib/*/libagora_content_inspect_extension.so",
                "lib/*/libagora_face_capture_extension.so",
                "lib/*/libagora_face_detection_extension.so",
                "lib/*/libagora_lip_sync_extension.so",
                "lib/*/libagora_screen_capture_extension.so",
                "lib/*/libagora_segmentation_extension.so",
                "lib/*/libagora_spatial_audio_extension.so",
                "lib/*/libagora_video_av1_encoder_extension.so",
                "lib/*/libagora_video_quality_analyzer_extension.so",
                "lib/*/libVkLayer_khronos_validation.so",
            )
            // `flutter run` (and `--target-platform`) builds Dart for the
            // device's ABI only; leave out the other ABIs' native libraries
            // too (Agora alone is ~50 MB per ABI). The Flutter plugin resets
            // ndk.abiFilters, so this is done when packaging. Not with
            // --split-per-abi, which picks ABIs itself.
            val keep = targetAbis()
            if (keep.isNotEmpty() && !project.hasProperty("split-per-abi")) {
                excludes += listOf("armeabi-v7a", "arm64-v8a", "x86", "x86_64")
                    .filterNot { it in keep }
                    .map { "lib/$it/**" }
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (releaseKeys != null) "release" else "debug")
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

dependencies {
    // flutter_local_notifications uses java.time on older Android versions.
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
