allprojects {
    repositories {
        google()
        mavenCentral()
        // IMG.LY CE.SDK (video/motion/effects editor) artifacts.
        maven { url = uri("https://maven.img.ly/maven") }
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
