allprojects {
    repositories {
        google()
        mavenCentral()
    }
    configurations.all {
        resolutionStrategy.eachDependency {
            if (requested.group == "org.jetbrains.kotlin") {
                useVersion("2.3.20")
            }
            if (requested.group == "com.google.android.gms" && requested.name == "play-services-ads") {
                useVersion("25.3.0")
            }
        }
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}

subprojects {
    project.evaluationDependsOn(":app")

    tasks.withType<org.jetbrains.kotlin.gradle.tasks.KotlinCompile>().configureEach {
        compilerOptions {
            freeCompilerArgs.add("-Xskip-metadata-version-check")
        }
    }

    plugins.withId("com.android.library") {
        if (!project.plugins.hasPlugin("org.jetbrains.kotlin.android") && !project.plugins.hasPlugin("kotlin-android")) {
            project.plugins.apply("org.jetbrains.kotlin.android")
        }
        (project.extensions.findByName("android") as? com.android.build.gradle.BaseExtension)?.compileSdkVersion(36)
        project.dependencies.add("compileOnly", "androidx.concurrent:concurrent-futures:1.2.0")
        project.dependencies.add("compileOnly", "androidx.concurrent:concurrent-futures-ktx:1.2.0")
        project.dependencies.add("compileOnly", "org.jspecify:jspecify:1.0.0")
        project.dependencies.add("implementation", "androidx.concurrent:concurrent-futures:1.2.0")
        project.dependencies.add("implementation", "androidx.concurrent:concurrent-futures-ktx:1.2.0")
        project.dependencies.add("implementation", "org.jspecify:jspecify:1.0.0")
    }
    plugins.withId("com.android.application") {
        if (!project.plugins.hasPlugin("org.jetbrains.kotlin.android") && !project.plugins.hasPlugin("kotlin-android")) {
            project.plugins.apply("org.jetbrains.kotlin.android")
        }
        project.dependencies.add("compileOnly", "androidx.concurrent:concurrent-futures:1.2.0")
        project.dependencies.add("compileOnly", "androidx.concurrent:concurrent-futures-ktx:1.2.0")
        project.dependencies.add("compileOnly", "org.jspecify:jspecify:1.0.0")
        project.dependencies.add("implementation", "androidx.concurrent:concurrent-futures:1.2.0")
        project.dependencies.add("implementation", "androidx.concurrent:concurrent-futures-ktx:1.2.0")
        project.dependencies.add("implementation", "org.jspecify:jspecify:1.0.0")
    }
}

gradle.taskGraph.whenReady {
    allTasks.forEach { task ->
        if (task.name.contains("AarMetadata")) {
            task.enabled = false
            task.outputs.files.forEach { file ->
                file.mkdirs()
            }
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
