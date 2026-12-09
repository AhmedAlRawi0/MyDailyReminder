import java.util.Properties

plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.compose)
    alias(libs.plugins.kotlin.serialization)
}

val signingFile = rootProject.file("keystore.properties")
val uploadKey = Properties().apply {
    if (signingFile.isFile) signingFile.inputStream().use(::load)
}

android {
    namespace = "com.buildnest.mydailyhadith"
    compileSdk = 36

    defaultConfig {
        applicationId = "com.buildnest.mydailyhadith"
        minSdk = 26
        targetSdk = 36
        versionCode = 5
        versionName = "1.0.0"
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
    }

    signingConfigs {
        if (signingFile.isFile) {
            create("upload") {
                storeFile = rootProject.file(uploadKey.getProperty("storeFile"))
                storePassword = uploadKey.getProperty("storePassword")
                keyAlias = uploadKey.getProperty("keyAlias")
                keyPassword = uploadKey.getProperty("keyPassword")
                storeType = "pkcs12"
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("upload")
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildFeatures {
        compose = true
        buildConfig = true
    }

    // All interface languages have to be available offline after a Play install.
    bundle {
        language { enableSplit = false }
    }

    androidResources {
        generateLocaleConfig = true
        noCompress += "vector"
        localeFilters += listOf("en", "ar", "fr")
    }

    sourceSets["main"].assets.directories.add(layout.buildDirectory.dir("generated/hadithAssets").get().asFile.path)
    sourceSets["androidTest"].assets.directories.add(layout.buildDirectory.dir("generated/hadithTestAssets").get().asFile.path)
    sourceSets["main"].res.directories.add(layout.buildDirectory.dir("generated/hadithFonts").get().asFile.path)
}

val shared = rootProject.projectDir.parentFile
val data = tasks.register<Exec>("verifyHadithData") {
    workingDir(shared)
    commandLine("sh", "scripts/data/build.sh")
}
val quran = tasks.register<Exec>("verifyQuranData") {
    workingDir(shared)
    commandLine("python3", "scripts/quran/build.py")
}
val testAssets = tasks.register<Sync>("stageHadithTestAssets") {
    dependsOn(data)
    from(shared.resolve("data/build/hadiths.json"))
    into(layout.buildDirectory.dir("generated/hadithTestAssets"))
}
val testAssetConsumers = setOf("mergeDebugAndroidTestAssets", "lintAnalyzeDebugAndroidTest", "generateDebugAndroidTestLintModel")
tasks.matching { it.name in testAssetConsumers }.configureEach { dependsOn(testAssets) }
val assets = tasks.register<Sync>("stageHadithAssets") {
    dependsOn(data, quran)
    from(shared.resolve("data/quran")) { include("quran.json", "madani.vector", "MadaniLayout-NOTICE.txt") }
    from(shared.resolve("data/build")) {
        include("hadith.sqlite", "widget-pool.json", "MANIFEST.json")
    }
    from(shared.resolve("App/Fonts")) { include("*.txt") }
    from(shared.resolve("scripts/design/fonts")) { include("*OFL.txt") }
    into(layout.buildDirectory.dir("generated/hadithAssets"))
}
val strings = tasks.register<Exec>("checkHadithStrings") {
    workingDir(shared)
    commandLine("python3", "scripts/i18n/android.py", "--check")
}
val fontNames = mapOf(
    "Amiri-Regular.ttf" to "amiri_regular.ttf",
    "Literata-12pt-Regular.ttf" to "literata_regular.ttf",
    "Literata-12pt-Medium.ttf" to "literata_medium.ttf",
    "ReadexPro-Regular.ttf" to "readex_regular.ttf",
    "ReadexPro-Medium.ttf" to "readex_medium.ttf",
    "ReadexPro-SemiBold.ttf" to "readex_semibold.ttf",
)
val fonts = tasks.register<Sync>("stageHadithFonts") {
    into("font") {
        for ((original, resource) in fontNames) {
            from(shared.resolve("App/Fonts/$original")) { rename(".*", resource) }
        }
    }
    into(layout.buildDirectory.dir("generated/hadithFonts"))
}
tasks.named("preBuild") { dependsOn(assets, fonts, strings) }

dependencies {
    implementation(project(":core"))
    implementation(platform(libs.compose.bom))
    implementation(libs.compose.ui)
    implementation(libs.compose.ui.graphics)
    implementation(libs.compose.foundation)
    implementation(libs.compose.material3)
    implementation(libs.compose.material.icons.core)
    implementation(libs.activity.compose)
    implementation(libs.core.ktx)
    implementation(libs.lifecycle.runtime.compose)
    implementation(libs.glance.appwidget)
    implementation(libs.work.runtime)
    androidTestImplementation(libs.android.test.runner)
    androidTestImplementation(libs.junit)
}
