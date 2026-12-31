# Native preview

Separate Android and iOS applications sharing a Rust marker engine. No Capacitor or WebView. See [prerelease roadmap](PRERELEASE.md).

## Build
From the repository root, run `node native-preview/export-map.mjs` to generate licensed map assets. Use `cargo test --manifest-path native-preview/core/Cargo.toml` to test stable marker selection. Build Rust for `aarch64-apple-ios` and generate the Xcode project with XcodeGen; then build/sign in Xcode. Android requires SDK 35, NDK 27, Java 17, Gradle 8.9 and cargo-ndk. See `../.github/workflows/native-preview.yml` for the reproducible command sequence.

The iOS unsigned IPA and Android debug APK are produced by prerelease CI only when builds pass. Existing application data, application identifiers, and stable releases are not modified.
