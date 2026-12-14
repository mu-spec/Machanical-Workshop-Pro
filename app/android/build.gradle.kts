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

// Deliberately two separate subprojects blocks, relocation first: every
// project's build directory must be in place before anything can trigger
// another project's evaluation. Combined in one block, the evaluation
// trigger could run against :app while its build directory was still the
// default, and AGP 9 then resolved the default ProGuard file under the
// unrelocated android/app/build — failing :app:minifyReleaseWithR8 with
// "Supplied proguard configuration does not exist: .../default_proguard_
// files/global/proguard-android-optimize.txt-9.3.1".
subprojects {
    project.buildDir = file("${rootProject.buildDir}/${project.name}")
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.buildDir)
}
