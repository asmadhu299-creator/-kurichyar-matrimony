import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android plugin.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

val targetPlatformsProp = (project.findProperty("target-platform") as? String)
    ?.split(",")
    ?.map { it.trim() }
    ?.filter { it.isNotEmpty() }
    ?: emptyList()
val platformToAbi = mapOf(
    "android-arm" to "armeabi-v7a",
    "android-arm64" to "arm64-v8a",
    "android-x64" to "x86_64"
)
val debugAbis = targetPlatformsProp.mapNotNull { platformToAbi[it] }.ifEmpty { listOf("arm64-v8a") }
val excludedDebugAbis = listOf("armeabi-v7a", "arm64-v8a", "x86", "x86_64").filterNot { it in debugAbis }
val testAdmobApplicationId = "ca-app-pub-3940256099942544~3347511713"
val releaseAdmobApplicationId = providers.gradleProperty("admobApplicationId").orNull
    ?: System.getenv("ADMOB_APPLICATION_ID")

android {
    namespace = "com.kurichiyar.matrimony"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    lint {
        checkReleaseBuilds = false
        abortOnError = false
        ignoreWarnings = true
    }

    packaging {
        resources {
            excludes += listOf(
                "/META-INF/{AL2.0,LGPL2.1}",
                "/META-INF/INDEX.LIST",
                "/META-INF/DEPENDENCIES"
            )
        }
        jniLibs {
            useLegacyPackaging = true
            pickFirsts += listOf(
                "**/libface_detector_v2_jni.so",
                "**/libc++_shared.so",
                "**/libjitsi*.so",
                "**/libwebrtc*.so",
                // Agora SDK native libraries
                "**/libaosl.so",
                "**/libagora*.so",
                "**/libagora-*.so",
                "**/libagora_*.so",
                "lib/**/libaosl.so",
                "lib/**/libagora*.so"
            )
        }
    }

    defaultConfig {
        applicationId = "com.kurichiyar.matrimony"
        minSdk = 26
        targetSdk = flutter.targetSdkVersion
        manifestPlaceholders["admobApplicationId"] = testAdmobApplicationId

        if (!splits.abi.isEnable) {
            ndk {
                // Clear Flutter plugin default ABIs so debug can restrict to arm64-v8a only.
                abiFilters.clear()
            }
        }
        
        // Auto-increment version code & version name logic
        val versionPropsFile = rootProject.file("version.properties")
        if (versionPropsFile.exists()) {
            val versionProps = Properties()
            versionProps.load(FileInputStream(versionPropsFile))
            versionCode = (versionProps.getProperty("VERSION_CODE") ?: "3").toInt()
            val major = versionProps.getProperty("VERSION_MAJOR") ?: "1"
            val minor = versionProps.getProperty("VERSION_MINOR") ?: "0"
            val patch = versionProps.getProperty("VERSION_PATCH") ?: "2"
            versionName = "$major.$minor.$patch"
        } else {
            versionCode = flutter.versionCode
            versionName = flutter.versionName
        }
    }

    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties.getProperty("keyAlias")
            keyPassword = keystoreProperties.getProperty("keyPassword")
            storeFile = keystoreProperties.getProperty("storeFile")?.let { file(it) }
            storePassword = keystoreProperties.getProperty("storePassword")
        }
    }

    buildTypes {
        debug {
            if (!splits.abi.isEnable) {
                ndk {
                    abiFilters += debugAbis
                }
            }
        }
        findByName("profile")?.apply {
            if (!splits.abi.isEnable) {
                ndk {
                    abiFilters += listOf("arm64-v8a", "armeabi-v7a", "x86_64")
                }
            }
        }
        release {
            val configuredAdmobApplicationId = releaseAdmobApplicationId?.trim().orEmpty()
            check(
                configuredAdmobApplicationId.isNotEmpty() &&
                    configuredAdmobApplicationId != testAdmobApplicationId
            ) {
                "Release builds require a real AdMob application ID via -PadmobApplicationId or ADMOB_APPLICATION_ID."
            }
            manifestPlaceholders["admobApplicationId"] = configuredAdmobApplicationId
            isCrunchPngs = false
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
            ndk {
                if (!splits.abi.isEnable) {
                    abiFilters += listOf("arm64-v8a", "armeabi-v7a", "x86_64")
                }
                debugSymbolLevel = "SYMBOL_TABLE"
            }
            val storeFilePath = keystoreProperties.getProperty("storeFile")
            val hasKeystore = storeFilePath != null && file(storeFilePath).exists()
            signingConfig = if (hasKeystore) signingConfigs.getByName("release") else signingConfigs.getByName("debug")
        }
    }

    applicationVariants.all {
        val variantName = name
        outputs.all {
            val output = this as? com.android.build.gradle.internal.api.BaseVariantOutputImpl
            val abiName = output?.getFilter("ABI")?.takeIf { it.isNotBlank() }
                ?: output?.filters?.firstOrNull { it.filterType == "ABI" }?.identifier?.takeIf { it.isNotBlank() }
            if (variantName == "debug") {
                output?.outputFileName = if (abiName != null) {
                    "app-$abiName-debug.apk"
                } else {
                    "app-debug.apk"
                }
            } else if (variantName == "release") {
                output?.outputFileName = if (abiName != null) {
                    "app-$abiName-release.apk"
                } else {
                    "app-release.apk"
                }
            }
        }
    }
}

androidComponents {
    onVariants(selector().withBuildType("debug")) { variant ->
        val appExt = extensions.getByType(com.android.build.api.dsl.ApplicationExtension::class.java)
        if (!appExt.splits.abi.isEnable) {
            excludedDebugAbis.forEach { abi ->
                variant.packaging.jniLibs.excludes.add("**/$abi/**")
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
        freeCompilerArgs.add("-Xskip-metadata-version-check")
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    implementation("androidx.appcompat:appcompat:1.7.0")
    implementation("androidx.concurrent:concurrent-futures:1.2.0")
    implementation("androidx.concurrent:concurrent-futures-ktx:1.2.0")
    compileOnly("org.jspecify:jspecify:1.0.0")
    implementation("org.jspecify:jspecify:1.0.0")
}

configurations.all {
    exclude(group = "com.google.firebase", module = "firebase-iid")
    exclude(group = "androidx.media3", module = "media3-exoplayer-rtsp")
}

tasks.withType<Copy> {
    duplicatesStrategy = DuplicatesStrategy.EXCLUDE
}

tasks.matching { it.name.contains("lint") || it.name.contains("Lint") || it.name.contains("DuplicateClasses") }.configureEach {
    enabled = false
}

