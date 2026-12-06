// The sample app, built from one unzipped Android package and nothing else of the repository:
//
//   ./gradlew :app:assembleDebug -Pcadaclysm=<path to cadaclysm-<v>-android[-<flavour>]>
//
// The package's jniLibs/ and kotlin/ are the app's; its BUILD file names the flavour, which
// picks the demo (src/<flavour>/): full opens a STEP file and models a part with the kernel,
// formats opens the file, kernel models the part. Each logs one line under the tag
// `cadaclysm-sample` -- `ok flavour=...` -- and `drew` after the View's first frame, which is
// what scripts/release-gate.py's mobile-sdk check reads.
//
// The debug build is signed with the Android SDK's own debug key; nothing here reads a
// signing config or credential of anyone's.
plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

val pkgPath: String = (findProperty("cadaclysm") as String?)?.takeIf { it.isNotBlank() }
    ?: throw GradleException("-Pcadaclysm=<path to an unzipped cadaclysm-<v>-android package> is required")
val pkg: File = file(pkgPath)
val buildFile = pkg.resolve("BUILD")
if (!buildFile.isFile) throw GradleException("$pkg: no BUILD file -- not an unzipped Android package")
val flavour: String = Regex("flavour=(\\w+)").find(buildFile.readText())?.groupValues?.get(1)
    ?: throw GradleException("$buildFile: no flavour=")
val abis = pkg.resolve("jniLibs").listFiles()?.filter { it.isDirectory }?.map { it.name } ?: emptyList()

val repo: File = rootDir.resolve("../..")
val sampleAssets = layout.buildDirectory.dir("generated/sample-assets")
val copySampleAssets by tasks.registering(Copy::class) {
    // Our own revolute arm (samples/mechanism-solid.py).
    from(repo.resolve("samples/mechanism-solid.stp"))
    into(sampleAssets)
}

android {
    namespace = "studio.blitter.cadaclysm.sample"
    compileSdk = 36

    defaultConfig {
        applicationId = "studio.blitter.cadaclysm.sample"
        minSdk = 31
        targetSdk = 36
        versionCode = 1
        versionName = "1"
        ndk { abiFilters += abis }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }

    sourceSets["main"].jniLibs.srcDir(pkg.resolve("jniLibs"))
    sourceSets["main"].java.srcDir(pkg.resolve("kotlin"))
    sourceSets["main"].java.srcDir("src/$flavour/kotlin")
    sourceSets["main"].assets.srcDir(sampleAssets)
    packaging { jniLibs { useLegacyPackaging = false } }
}

tasks.named("preBuild") { dependsOn(copySampleAssets) }
