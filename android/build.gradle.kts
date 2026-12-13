allprojects {
    repositories {
        google()
        mavenCentral()
        maven {
            url = uri("https://github.com/jitsi/jitsi-maven-repository/raw/master/releases")
            content {
                includeGroupByRegex("org\\.jitsi.*")
                includeGroup("com.facebook.react")
                includeGroup("com.giphy.sdk")
                includeGroup("io.github.webrtc-sdk")
            }
        }
        maven {
            url = uri("https://www.jitpack.io")
            content {
                includeGroupByRegex("com\\.github\\..*")
            }
        }
    }
    configurations.all {
        resolutionStrategy {
            eachDependency {
                if (requested.group == "org.jetbrains.kotlin") {
                    useVersion("2.3.20")
                }
            }
        }
    }
}

val newBuildDir: Directory = rootProject.layout.projectDirectory.dir("../build")
rootProject.layout.buildDirectory.value(newBuildDir)

extra["compileSdkVersion"] = 37
extra["compileSdk"] = 37
extra["targetSdkVersion"] = 37
extra["targetSdk"] = 37

fun enforceCompileSdk(p: Project) {
    p.extra["compileSdkVersion"] = 37
    p.extra["compileSdk"] = 37
    p.extra["targetSdkVersion"] = 37
    p.extra["targetSdk"] = 37

    val commonExt = p.extensions.findByType(com.android.build.api.dsl.CommonExtension::class.java)
    if (commonExt != null) {
        commonExt.compileSdk = 37
    }

    val appExt = p.extensions.findByType(com.android.build.api.dsl.ApplicationExtension::class.java)
    if (appExt != null) {
        appExt.compileSdk = 37
    }

    val libExt = p.extensions.findByType(com.android.build.api.dsl.LibraryExtension::class.java)
    if (libExt != null) {
        libExt.compileSdk = 37
    }
}

gradle.afterProject {
    repositories.withType(MavenArtifactRepository::class.java).configureEach {
        val repoUrl = url.toString()
        if (repoUrl.contains("jitpack.io", ignoreCase = true)) {
            content {
                includeGroupByRegex("com\\.github\\..*")
            }
        } else if (repoUrl.contains("jitsi", ignoreCase = true)) {
            content {
                includeGroupByRegex("org\\.jitsi.*")
                includeGroup("com.facebook.react")
                includeGroup("com.giphy.sdk")
                includeGroup("io.github.webrtc-sdk")
            }
        }
    }
    if (plugins.hasPlugin("com.android.application") || plugins.hasPlugin("com.android.library")) {
        enforceCompileSdk(this)
    }
}

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}

subprojects {
    if (project.name != "app") {
        project.evaluationDependsOn(":app")
    }

    plugins.withId("com.android.application") { enforceCompileSdk(project) }
    plugins.withId("com.android.library") { enforceCompileSdk(project) }

    tasks.withType<org.jetbrains.kotlin.gradle.tasks.KotlinCompile>().configureEach {
        compilerOptions {
            freeCompilerArgs.add("-Xskip-metadata-version-check")
        }
    }

    tasks.withType<JavaCompile>().configureEach {
        options.compilerArgs.add("-Xlint:-options")
    }

    tasks.matching {
        (it.name.contains("verify") && it.name.contains("Resources")) ||
                it.name.contains("lint") ||
                it.name.contains("Lint") ||
                it.name.contains("DuplicateClasses")
    }.configureEach {
        enabled = false
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
