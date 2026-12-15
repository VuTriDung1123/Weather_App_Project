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
    configurations.configureEach {
        resolutionStrategy {
            // Pin androidx.glance and androidx.work because home_widget 0.9.0 declares dynamic
            // versions ("1.+" / "2.+") that pull alpha/JVM-11 artifacts incompatible with AGP 8.11 / JVM 1.8.
            force("androidx.glance:glance:1.1.1")
            force("androidx.glance:glance-appwidget:1.1.1")
            force("androidx.glance:glance-appwidget-proto:1.1.1")
            force("androidx.glance:glance-appwidget-external-protobuf:1.1.1")
            force("androidx.work:work-runtime:2.10.2")
            force("androidx.work:work-runtime-ktx:2.10.2")
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
