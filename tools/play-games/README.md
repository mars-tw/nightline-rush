# Google Play Games for Android

[Android privacy policy](https://mars-tw.github.io/nightline-rush/android-privacy.html)

This optional Godot 4.7.2 plugin supports authentication, three achievements, a leaderboard and player-confirmed backup and restore. The leaderboard tracks **challenges cleared**. The achievement thresholds are 1, 5, 20. Offline play stays available.

The adapter uses the existing device career import command. Android hosts must implement that command and supply the local career file. The iOS simulator and web builds cannot authenticate with this plugin.

## Build from a disposable copy

1. Use a clean working copy. Install the Godot Android Gradle build template under `app` and prepare the existing native host, if applicable. Use Android API 24 or higher.
2. From the repository root, run `python tools/play-games/install.py app` after any template replacements. The default build leaves Play Games network access disabled. Reimport the Godot project before exporting with Gradle.
3. For a connected build, create a Play Games project for your app and its signing certificate. Enable Saved Games, create a higher-is-better leaderboard and three achievements, and authorize a test player. In your private copy of `games.json`, enter your numeric project ID as a string, leaderboard ID and three achievement IDs in threshold order. Set `approvedConfig` to true only after checking these values. Keep the same package across your Android export, the configuration key and `install.py`. For a fork, update the package allowlist and key together.
4. Run the installer again with `--live` in a fresh copy. Verify the exported package, then test online and offline, including a canceled restore, before distribution. If cloud versions conflict, this integration leaves both untouched and reports the conflict. Do not put credentials or signing files in this repository.

The Android SDK is resolved by Gradle. The code follows the repository's license. No signing credentials, account data or store configuration are included.
