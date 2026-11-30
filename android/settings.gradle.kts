pluginManagement {
    val flutterSdkPath =
        run {
            val properties = java.util.Properties()
            file("local.properties").inputStream().use { properties.load(it) }
            val flutterSdkPath = properties.getProperty("flutter.sdk")
            require(flutterSdkPath != null) { "flutter.sdk not set in local.properties" }
            flutterSdkPath
        }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    // AGP 8.11.1 — pinned for v1.2.0 migration branch (Phase 1)
    id("com.android.application") version "8.11.1" apply false
    // Kotlin 2.2.20 — aligned with JVM target 17 & Compose K2 compiler
    id("org.jetbrains.kotlin.android") version "2.2.20" apply false
}

include(":app")
