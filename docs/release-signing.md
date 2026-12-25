# Android release signing

Release builds of both apps need an upload key. Without one they stop with `Release signing is not configured`.
Debug and profile builds are signed with the local debug key and need nothing.

## Create the upload key once

```
keytool -genkeypair -v -keystore upload.jks -alias upload -keyalg RSA -keysize 4096 -validity 10000
```

Keep the keystore and its passwords outside the repository, with a backup. Losing them means asking Google to
reset the upload key.

## Give it to a build

Either `mobile/<app>/android/key.properties` (git-ignored):

```
storeFile=D:/secure/upload.jks
storePassword=...
keyAlias=upload
keyPassword=...
```

or the environment variables `ANDROID_KEYSTORE_FILE`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` and
`ANDROID_KEY_PASSWORD`. A value in `key.properties` wins. A relative `storeFile` is read from `android/`.

Then:

```
flutter build appbundle --release --dart-define-from-file=env/prod.json
```

Check a built APK with `apksigner verify --print-certs <apk>`: it must show your certificate, not
`CN=Android Debug`.
