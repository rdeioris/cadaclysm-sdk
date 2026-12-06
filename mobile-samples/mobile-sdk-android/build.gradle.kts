// The smallest app built on a release's Android package (cadaclysm-<v>-android[-<flavour>].zip):
// a Kotlin activity, the package's jniLibs and Kotlin wrapper, nothing else of the repository.
plugins {
    id("com.android.application") version "8.13.0" apply false
    id("org.jetbrains.kotlin.android") version "2.0.21" apply false
}
