import org.jetbrains.kotlin.gradle.dsl.JvmTarget

// The Kotlin port of HadithCore. Plain Kotlin on the JVM: no Android classes,
// so every rule is tested with `./gradlew :core:test` on any machine.
plugins {
    alias(libs.plugins.kotlin.jvm)
    alias(libs.plugins.kotlin.serialization)
}

java {
    sourceCompatibility = JavaVersion.VERSION_17
    targetCompatibility = JavaVersion.VERSION_17
}

kotlin {
    compilerOptions {
        jvmTarget.set(JvmTarget.JVM_17)
    }
}

dependencies {
    api(libs.kotlinx.serialization.json)
    testImplementation(kotlin("test"))
    testImplementation(libs.junit)
}

tasks.test {
    systemProperty("mdh.repoRoot", rootProject.projectDir.parentFile.absolutePath)
}
