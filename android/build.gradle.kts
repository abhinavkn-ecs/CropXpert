allprojects {
    repositories {
        google()
        mavenCentral()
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
    
    // Fix for AAPT: error: resource android:attr/lStar not found in old plugins
    project.pluginManager.withPlugin("com.android.library") {
        val androidExtension = project.extensions.findByName("android")
        if (androidExtension != null) {
            val baseExtension = androidExtension as com.android.build.gradle.BaseExtension
            baseExtension.compileSdkVersion(34)
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
