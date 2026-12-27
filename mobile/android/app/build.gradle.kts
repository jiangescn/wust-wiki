import java.util.Base64

plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}
// A local visual preview can be installed alongside the signed Wiki app.
val previewBuild = providers.environmentVariable("WIKI_ANDROID_PREVIEW").orNull == "true"
// Use a single Flutter flag for the application id, launcher label, signing
// and the in-app updater so a preview can coexist with an installed release.
val previewFlag = Base64.getEncoder().encodeToString("WIKI_UX_PREVIEW=true".toByteArray())
val uxPreview = previewFlag in providers.gradleProperty("dart-defines").orNull.orEmpty().split(',')
val releaseSigning = listOf(
    "ANDROID_KEYSTORE_PATH",
    "ANDROID_STORE_PASSWORD",
    "ANDROID_KEY_ALIAS",
    "ANDROID_KEY_PASSWORD",
).associateWith { if (uxPreview||previewBuild) null else System.getenv(it)?.takeIf(String::isNotBlank) }
val hasReleaseSigning = releaseSigning.values.any { it != null }
if (hasReleaseSigning) {
    require(releaseSigning.values.all { it != null }) { "Android release signing requires all four settings." }
}

// Publish the reader as individual APK assets. Android can then stream any
// article straight from the signed package without a second on-device ZIP.
val wikiAssets = layout.buildDirectory.dir("generated/wikiAssets")
val stageWikiAssets by tasks.registering(Sync::class) {
    val input = file("src/main/assets")
    from(input) { exclude("wiki-reader.zip") }
    from(file("../../../assets/campus-card")) { into("campus-card") }
    from(zipTree(input.resolve("wiki-reader.zip"))) {
        // Also exclude the images when rebuilding from a pre-0.6.33 local ZIP.
        exclude("images/campus/huangjiahu-campus-map.jpg", "images/campus/teach1.png")
        includeEmptyDirs = false
        eachFile {
            // Prefix every segment so aapt keeps _nuxt and _fonts. The neutral
            // extension allows aapt to compress the packaged reader resources.
            path = "wiki-reader/r" + path.replace("/", "/r") + ".bin"
        }
    }
    into(wikiAssets)
}
tasks.named("preBuild").configure { dependsOn(stageWikiAssets) }

android {
    sourceSets.getByName("main").assets.setSrcDirs(listOf(wikiAssets))
    namespace = "com.wustacm.wiki"
    compileSdk = 36
    ndkVersion = "28.2.13676358"
    defaultConfig {
        require(!uxPreview || !previewBuild) { "Select one preview variant." }
        applicationId = if (uxPreview) "com.wustacm.wiki.ux" else "com.wustacm.wiki"
        manifestPlaceholders["wikiLabel"] = if (previewBuild) "武科大 Wiki 预览" else if (uxPreview) "Wiki 体验版" else "武科大 Wiki"
        if (previewBuild) {
            applicationIdSuffix = ".preview"
            versionNameSuffix = "-campus-card.11"
        }
        minSdk = 24
        targetSdk = 36
        versionCode = if (previewBuild) flutter.versionCode + 19 else flutter.versionCode
        versionName = if (uxPreview) "${flutter.versionName}-ux" else flutter.versionName
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    signingConfigs {
        if (hasReleaseSigning) {
            create("wikiRelease") {
                storeFile = file(releaseSigning.getValue("ANDROID_KEYSTORE_PATH")!!)
                storePassword = releaseSigning.getValue("ANDROID_STORE_PASSWORD")
                keyAlias = releaseSigning.getValue("ANDROID_KEY_ALIAS")
                keyPassword = releaseSigning.getValue("ANDROID_KEY_PASSWORD")
            }
        }
    }
    buildTypes {
        getByName("release") {
            proguardFile("campus-card-rules.pro")
            signingConfig = signingConfigs.getByName(if (hasReleaseSigning) "wikiRelease" else "debug")
        }
    }
    // The card adapter uses the lightweight engines only. R8 removes the
    // unused Picnic classes but leaves their 1.2 MB of lookup tables behind.
    packaging.resources.excludes.add("org/bouncycastle/pqc/crypto/picnic/lowmc*.bin.properties")
    packaging { jniLibs {
        useLegacyPackaging = true
        // Use the normal NDK release symbol stripping; retain the runtime libraries.
        excludes.add("**/armeabi-v7a/**")
        excludes.add("**/x86/**")
    } }
}
kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter { source = "../.." }
dependencies {
    testImplementation("junit:junit:4.13.2")
    implementation("com.google.zxing:core:3.5.3")
    implementation("com.microsoft.onnxruntime:onnxruntime-android:1.23.2")
    implementation("org.bouncycastle:bcprov-jdk18on:1.83")
}
