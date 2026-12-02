pluginManagement {
    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
    repositories {
        google()
        mavenCentral()
    }
}

rootProject.name = "MyDailyHadith"

// core: the Kotlin port of HadithCore. Plain Kotlin, no Android, tested on the JVM.
// app: the Android app and its home screen widgets.
include(":core", ":app")
