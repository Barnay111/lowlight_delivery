import java.util.Properties

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
}

android {
    namespace = "kz.fangapp.delivery"
    compileSdk = 34

    defaultConfig {
        applicationId = "kz.fangapp.delivery"
        minSdk = 24
        targetSdk = 34
        versionCode = 1
        versionName = "1.0"

        // 2GIS Catalog API key: `dgis.apiKey=...` in local.properties (gitignored)
        val localProps = Properties().apply {
            rootProject.file("local.properties").takeIf { it.exists() }?.inputStream()?.use { load(it) }
        }
        val dgisKey = (localProps.getProperty("dgis.apiKey") ?: System.getenv("DGIS_API_KEY") ?: "").trim()
        buildConfigField("String", "DGIS_API_KEY", "\"$dgisKey\"")

        // Backend base URL (`api.baseUrl`) and Google OAuth *web* client ID (`google.webClientId`,
        // the same audience the backend checks in GOOGLE_CLIENT_ID). Both live in local.properties.
        val apiBase = (localProps.getProperty("api.baseUrl") ?: "http://10.0.2.2:8081").trim()
        buildConfigField("String", "API_BASE_URL", "\"$apiBase\"")
        val googleClientId = (localProps.getProperty("google.webClientId") ?: System.getenv("GOOGLE_WEB_CLIENT_ID") ?: "").trim()
        buildConfigField("String", "GOOGLE_WEB_CLIENT_ID", "\"$googleClientId\"")
        // Site hosting /terms, /privacy and /consent (`legal.baseUrl` in local.properties)
        val legalBase = (localProps.getProperty("legal.baseUrl") ?: "https://lowlight.kz").trim()
        buildConfigField("String", "LEGAL_BASE_URL", "\"$legalBase\"")

        vectorDrawables {
            useSupportLibrary = true
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = false
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions {
        jvmTarget = "17"
    }
    buildFeatures {
        compose = true
        buildConfig = true
    }
    packaging {
        resources {
            excludes += "/META-INF/{AL2.0,LGPL2.1}"
        }
    }
}

dependencies {
    val composeBom = platform("androidx.compose:compose-bom:2024.06.00")
    implementation(composeBom)
    androidTestImplementation(composeBom)

    implementation("androidx.core:core-ktx:1.13.1")
    implementation("androidx.lifecycle:lifecycle-runtime-ktx:2.8.4")
    implementation("androidx.activity:activity-compose:1.9.1")

    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.ui:ui-graphics")
    implementation("androidx.compose.ui:ui-tooling-preview")
    implementation("androidx.compose.material3:material3:1.2.1")
    implementation("androidx.compose.material:material-icons-extended")

    implementation("androidx.navigation:navigation-compose:2.7.7")
    implementation("androidx.lifecycle:lifecycle-viewmodel-compose:2.8.4")
    
    // Map view for the 2GIS tile layer
    implementation("org.osmdroid:osmdroid-android:6.1.20")

    // Sign in with Google (Credential Manager)
    implementation("androidx.credentials:credentials:1.3.0")
    implementation("androidx.credentials:credentials-play-services-auth:1.3.0")
    implementation("com.google.android.libraries.identity.googleid:googleid:1.1.1")

    // Remote images (venue/dish photos served by the backend from /catalog/*)
    implementation("io.coil-kt:coil-compose:2.6.0")

    // Coroutines
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.8.1")

    debugImplementation("androidx.compose.ui:ui-tooling")
    debugImplementation("androidx.compose.ui:ui-test-manifest")
}
