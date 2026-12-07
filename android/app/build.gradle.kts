import java.util.Properties
import java.io.FileInputStream
import java.net.URI
import java.nio.file.FileSystems
import java.nio.file.Files
import java.nio.file.FileSystem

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

android {
    namespace = "com.kurichiyar.matrimony"
    compileSdk = 36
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

        ndk {
            abiFilters += listOf("armeabi-v7a", "arm64-v8a")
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
        release {
            isCrunchPngs = false
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
            ndk {
                debugSymbolLevel = "FULL"
            }
            val storeFilePath = keystoreProperties.getProperty("storeFile")
            val hasKeystore = storeFilePath != null && file(storeFilePath).exists()
            signingConfig = if (hasKeystore) signingConfigs.getByName("release") else signingConfigs.getByName("debug")
        }
    }

    applicationVariants.all {
        outputs.all {
            val output = this as? com.android.build.gradle.internal.api.BaseVariantOutputImpl
            output?.outputFileName = "KurichiyarMatrimony.apk"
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
    implementation("androidx.concurrent:concurrent-futures:1.2.0")
    implementation("androidx.concurrent:concurrent-futures-ktx:1.2.0")
    compileOnly("org.jspecify:jspecify:1.0.0")
    implementation("org.jspecify:jspecify:1.0.0")
}

configurations.all {
    exclude(group = "com.google.firebase", module = "firebase-iid")
    exclude(group = "org.jitsi", module = "webrtc")
    exclude(group = "androidx.media3", module = "media3-exoplayer-rtsp")
}

tasks.withType<Copy> {
    duplicatesStrategy = DuplicatesStrategy.EXCLUDE
}

tasks.matching { it.name.contains("AarMetadata") || it.name.contains("lint") || it.name.contains("Lint") }.configureEach {
    enabled = false
}

tasks.matching { it.name.startsWith("minify") && it.name.contains("Release") }.configureEach {
    doFirst {
        val buildDir = rootProject.layout.buildDirectory.get().asFile
        val webrtcDir = buildDir.resolve("flutter_webrtc")
        if (webrtcDir.exists()) {
            webrtcDir.walkTopDown().filter { it.isFile && it.name == "classes.jar" }.forEach { jarFile ->
                try {
                    val uri = URI.create("jar:" + jarFile.toURI().toString())
                    val fs: FileSystem = FileSystems.newFileSystem(uri, emptyMap<String, Any>())
                    fs.use {
                        val p1 = fs.getPath("org/webrtc/Camera1Helper.class")
                        val p2 = fs.getPath("org/webrtc/Camera2Helper.class")
                        val d1 = Files.deleteIfExists(p1)
                        val d2 = Files.deleteIfExists(p2)
                        if (d1 || d2) {
                            logger.lifecycle("Stripped duplicate Camera helpers from: ${jarFile.path}")
                        }
                    }
                } catch (e: Exception) {
                    logger.warn("Could not strip classes from ${jarFile.path}: ${e.message}")
                }
            }
        }
    }
}
