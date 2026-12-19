# APK signing
- Without secrets, CI produces a **debug-signed** APK: installable for testing, but every CI run signs with a DIFFERENT debug key, so Android will refuse to update over a previous build (uninstall first = local unsynced data lost!). Sync everything before reinstalling.
- For updates that install over each other: run the **Generate signing key** workflow once, copy the 4 values into repo Settings → Secrets → Actions (names: ANDROID_KEYSTORE_BASE64, ANDROID_KEYSTORE_PASSWORD, ANDROID_KEY_ALIAS, ANDROID_KEY_PASSWORD), then **delete the workflow artifact**. Also save the 4 values in a password manager — if lost you can never update installed apps with the same signature.
- Tag builds (`v*`) now FAIL without the four secrets, so a debug-signed APK can never be attached to a release.
- The keystore workflow prints the secrets into a 1-day artifact: download it, store the values, add the secrets, delete the artifact and the workflow run.
- Never commit `*.jks`, `key.properties` (both are git-ignored).
