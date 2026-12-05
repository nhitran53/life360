# Google sign-in on a new Android development machine

Google Sign-In checks both the app's package name and the signing certificate
fingerprint. Every debug keystore is machine-specific, so a new teammate must
register their debug fingerprints with the Firebase project before **Continue
with Google** works on their builds.

This is a one-time setup per machine, not something to configure in the Flutter
app code.

## 1. Get the debug fingerprints

From the repository root:

```bash
cd android
./gradlew signingReport
```

On Windows PowerShell or Command Prompt, run `.\gradlew.bat signingReport`
instead.

Find the `debug` variant and its `debug` config in the report. Copy its
**SHA-1** and **SHA-256** values. The package name used by the app is
`com.nhitran.life360`.

The debug keystore itself is normally at `~/.android/debug.keystore`
(`%USERPROFILE%\.android\debug.keystore` on Windows). Never commit that keystore,
its private key, or its passwords. Only the fingerprint values belong in the
Firebase console and in the setup discussion.

## 2. Add them to Firebase

A Firebase project editor or owner should:

1. Open **Project settings** → **Your apps** → the Android app with package
   name `com.nhitran.life360`.
2. Choose **Add fingerprint**, paste the SHA-1 value, and save.
3. Repeat for the SHA-256 value.
4. If Firebase offers an updated `google-services.json`, download it and use it
   for the next local build. Coordinate before committing a replacement so
   teammates do not repeatedly overwrite each other's OAuth client entries.

A debug fingerprint only covers debug builds. Release and CI signing
certificates need their own fingerprints when those builds use Google Sign-In.

## 3. Verify on an emulator or device

1. Run `flutter pub get` from the repository root.
2. Start an Android emulator with Google Play services, or use a physical
   device.
3. Run the app and choose **Continue with Google**.
4. Select a Google account and confirm that the app reaches the onboarding or
   circle screen.

If sign-in fails with `ApiException: 10` or `DEVELOPER_ERROR`, check that:

- the fingerprint came from the same `debug` variant used by `flutter run`;
- both SHA-1 and SHA-256 were added to the correct Firebase Android app;
- the application ID is `com.nhitran.life360`;
- the latest `google-services.json` is present, and the app was rebuilt after
  replacing it (`flutter clean` followed by `flutter run` if necessary).

These checks establish the machine setup; they do not replace the normal
`flutter analyze` and `flutter test` checks before a pull request.
