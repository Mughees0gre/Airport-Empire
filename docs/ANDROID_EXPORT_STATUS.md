# Android Export Status (branch `m2-gates`)

Checked on 2026-12-30. Export was not attempted because the SDK is not set up.

## What is missing

1. **Godot export templates for 4.8.** The folder
   `%APPDATA%/Godot/export_templates/` is empty.
2. **Android SDK packages.** `%LOCALAPPDATA%/Android/sdk` exists but is empty.
   There is no `build-tools`, no `platforms`, no `platform-tools` (`adb`), and no
   `cmdline-tools`.
3. **Godot Android SDK path.** `editor_settings-4.8.tres` has no
   `export/android/android_sdk_path` value.
4. **Export presets.** The project has no `export_presets.cfg`, so there is no
   Android preset, package name, or screen orientation setting yet.
5. **A named phone for frame-rate testing.** No device is connected (`adb` is not
   installed) and no target phone model is recorded.

## What exists

- Java is installed (Java 25).
- A debug keystore exists at `~/.android/debug.keystore`.

## Steps to unblock

1. Install Godot 4.8 export templates from the editor (Editor > Manage Export Templates).
2. Install Android Studio or Android SDK command-line tools, then install
   `platform-tools`, `build-tools`, and a `platforms;android-XX` package.
3. Set the Android SDK path in Godot Editor Settings.
4. Add an Android export preset (landscape, package name, debug keystore).
5. Export the APK, install it on a named phone, and record the frame rate of the
   hero slice.
