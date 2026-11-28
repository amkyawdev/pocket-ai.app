allprojects {
    repositories {
        google()
        mavenCentral()
        // IMG.LY CE.SDK (video/motion/effects editor) artifacts.
        maven { url = uri("https://maven.img.ly/maven") }
    }
}

// Kotlin 2.0+ requires the Compose Compiler Gradle plugin wherever Compose is
// enabled. Some plugins (e.g. imgly_editor) enable Compose but don't apply it;
// apply it build-wide for every Kotlin Android subproject.
subprojects {
    afterEvaluate {
        if (project.name == "imgly_editor" &&
            project.plugins.hasPlugin("org.jetbrains.kotlin.android")) {
            project.pluginManager.apply("org.jetbrains.kotlin.plugin.compose")
        }
    }
}

// Some Flutter plugins shipped with a stale compileSdk (e.g. file_picker's
// android-34) which fails AAR-metadata validation against the Dart side's
// compileSdk 36. Force every Android subproject to compile against the same
// SDK level as the app so the metadata check passes.
subprojects {
    afterEvaluate {
        if (extensions.findByName("android") != null) {
            extensions.configure<com.android.build.gradle.BaseExtension>("android") {
                compileSdkVersion(36)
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
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
