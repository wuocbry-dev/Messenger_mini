// Older plugins (agora_rtc_engine) read these from the root project and
// otherwise compile against SDK 31, which current AndroidX libraries refuse.
// Same SDK as the app (see app/build.gradle.kts).
extra["compileSdkVersion"] = 37
extra["minSdkVersion"] = 24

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
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
