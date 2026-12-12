// Root Gradle configuration. No repository is added here that the Flutter
// toolchain does not already use; the app makes no network calls at runtime and
// has no third-party SDK beyond the packages listed in pubspec.yaml.
allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

rootProject.buildDir = file("../build")
subprojects {
    project.buildDir = file("${rootProject.buildDir}/${project.name}")
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.buildDir)
}
