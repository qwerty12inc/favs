plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.compose)
    alias(libs.plugins.kotlin.serialization)
}

// Google Maps key (restricted to this app). Comes from the MAPS_API_KEY env var or gradle property,
// never from the repo (it is public). Empty = the map shows no tiles, the rest of the app works.
val mapsApiKey: String = System.getenv("MAPS_API_KEY") ?: (project.findProperty("MAPS_API_KEY") as String?) ?: ""
val firebaseApiKey: String = System.getenv("FIREBASE_API_KEY") ?: (project.findProperty("FIREBASE_API_KEY") as String?) ?: ""
val placesApiKey: String = System.getenv("PLACES_API_KEY") ?: (project.findProperty("PLACES_API_KEY") as String?) ?: ""

android {
    namespace = "website.favs.app"
    // maps-compose 10 needs the Android 17 QPR SDK (37.1).
    compileSdk {
        version = release(37) {
            minorApiLevel = 1
        }
    }

    defaultConfig {
        applicationId = "website.favs.app"
        minSdk = 26
        targetSdk = 36
        versionCode = (System.getenv("VERSION_CODE") ?: "1").toInt()
        versionName = "1.2.0"
        manifestPlaceholders["mapsApiKey"] = mapsApiKey
        buildConfigField("String", "PLACES_API_KEY", "\"$placesApiKey\"")
        buildConfigField("String", "FIREBASE_API_KEY", "\"$firebaseApiKey\"")
    }

    // Upload key (PKCS12, alias "upload"). CI writes it from the ANDROID_UPLOAD_KEYSTORE_B64 secret;
    // the key itself is never in this repo. Without it, release builds are left unsigned.
    val uploadKeystore = rootProject.file("upload.p12")
    val uploadPassword = System.getenv("ANDROID_UPLOAD_KEYSTORE_PASSWORD").orEmpty()
    if (uploadKeystore.exists() && uploadPassword.isNotEmpty()) {
        signingConfigs.create("upload") {
            storeFile = uploadKeystore
            storeType = "pkcs12"
            storePassword = uploadPassword
            keyAlias = "upload"
            keyPassword = uploadPassword
        }
    }

    buildTypes {
        debug {
            // Same key as release, so the SHA-1 registered for Google sign-in and Maps works in test builds too.
            signingConfigs.findByName("upload")?.let { signingConfig = it }
        }
        release {
            signingConfigs.findByName("upload")?.let { signingConfig = it }
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }

    buildFeatures {
        compose = true
        buildConfig = true
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
}

/** Copies the iOS app's bundled catalog into the APK's assets: one offline seed for both apps. */
abstract class CopySeedFile : DefaultTask() {
    @get:InputFile abstract val source: RegularFileProperty
    @get:OutputDirectory abstract val outputDir: DirectoryProperty

    @TaskAction
    fun copy() {
        val file = source.get().asFile
        val out = outputDir.get().asFile.apply { mkdirs() }
        file.copyTo(File(out, file.name), overwrite = true)
    }
}

val copySeedCatalog = tasks.register<CopySeedFile>("copySeedCatalog") {
    source.set(rootProject.file("../ios-native/Favs/Resources/catalog.json"))
}
// Sample guides, debug builds only (iOS shows the same file in TestFlight).
val copyTestGuides = tasks.register<CopySeedFile>("copyTestGuides") {
    source.set(rootProject.file("../ios-native/Favs/Resources/test-guides.json"))
}

androidComponents {
    onVariants { variant ->
        variant.sources.assets?.addGeneratedSourceDirectory(copySeedCatalog, CopySeedFile::outputDir)
        if (variant.buildType == "debug") {
            variant.sources.assets?.addGeneratedSourceDirectory(copyTestGuides, CopySeedFile::outputDir)
        }
    }
}

dependencies {
    implementation(platform(libs.compose.bom))
    implementation(libs.compose.ui)
    implementation(libs.compose.ui.tooling.preview)
    implementation(libs.compose.material3)
    implementation(libs.compose.material.icons)
    implementation(libs.activity.compose)
    implementation(libs.navigation.compose)
    implementation(libs.lifecycle.viewmodel.compose)
    implementation(libs.lifecycle.runtime.compose)
    implementation(libs.kotlinx.serialization.json)
    implementation(libs.kotlinx.coroutines.android)
    implementation(libs.coil.compose)
    implementation(libs.coil.network)
    implementation(libs.maps.compose)
    implementation(libs.maps.compose.utils)
    implementation(libs.splashscreen)
    implementation(platform(libs.firebase.bom))
    implementation(libs.firebase.auth)
    implementation(libs.firebase.firestore)
    implementation(libs.credentials)
    implementation(libs.credentials.play)
    implementation(libs.googleid)
    implementation(libs.kotlinx.coroutines.play.services)
    debugImplementation(libs.compose.ui.tooling)
}
