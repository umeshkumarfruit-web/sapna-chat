#!/bin/sh
# Packs an APK more tightly and signs it again. The content stays the same.
# Usage, after `flutter build apk`: sh tool/shrink_apk.sh in.apk out.apk
# Signs with the debug key, like android/app/build.gradle.kts.
set -e
sdk="${ANDROID_HOME:-$HOME/AppData/Local/Android/Sdk}"
tools=$(ls -d "$sdk"/build-tools/* | tail -1)
signer="$tools/apksigner"
[ -f "$signer" ] || signer="$signer.bat"
"$tools/zipalign" -f -z -p 4 "$1" "$2"
"$signer" sign --ks "$HOME/.android/debug.keystore" --ks-pass pass:android \
  --key-pass pass:android --v4-signing-enabled false "$2"
"$signer" verify "$2"
