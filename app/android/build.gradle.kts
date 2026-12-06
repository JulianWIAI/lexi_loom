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

// vosk_flutter 0.3.x ships with AGP 7.0.3 and omits the `namespace` field
// required by AGP 8+. This hook fires at plugin-apply time (before evaluation)
// and backfills the namespace (= the plugin's declared group) for any library
// subproject that doesn't declare one itself.
allprojects {
    plugins.withId("com.android.library") {
        extensions.findByType(com.android.build.gradle.LibraryExtension::class.java)
            ?.takeIf { it.namespace == null }
            ?.run { namespace = project.group.toString() }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
