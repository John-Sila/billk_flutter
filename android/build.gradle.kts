import org.gradle.api.tasks.Delete
import org.gradle.api.file.Directory

plugins {
    id("com.android.application") apply false
    id("com.android.library") apply false
    id("org.jetbrains.kotlin.android") apply false
}

allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

// Optional: move build output outside module
val newBuildDir: Directory = rootProject.layout.buildDirectory.dir("../../build").get()
rootProject.layout.buildDirectory.set(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.set(newSubprojectBuildDir)
}

subprojects {
    project.evaluationDependsOn(":app")
}

gradle.beforeProject {
    if (name == "add_2_calendar") {
        plugins.withId("com.android.library") {
            // This plugin pins compileSdk 33, below the minimum required by its AndroidX deps.
            extensions
                .getByType(com.android.build.api.variant.LibraryAndroidComponentsExtension::class.java)
                .finalizeDsl { androidExtension -> androidExtension.compileSdk = 36 }
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
