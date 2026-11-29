#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ -z "${JAVA_HOME:-}" ]]; then
    for candidate in .tools/android/jdk-*/Contents/Home; do
        if [[ -x "$candidate/bin/java" ]]; then export JAVA_HOME="$PWD/$candidate"; break; fi
    done
fi
export ANDROID_HOME="${ANDROID_HOME:-$PWD/.tools/android/sdk}"
export GRADLE_USER_HOME="${GRADLE_USER_HOME:-$PWD/.tools/android/gradle-cache}"
test -x "${JAVA_HOME:?JDK 17의 JAVA_HOME을 지정하세요}/bin/java"
test -d "$ANDROID_HOME/platforms/android-36"
key=.tools/android/project-cp-debug.keystore
if [[ ! -f "$key" ]]; then
    "$JAVA_HOME/bin/keytool" -genkeypair -keystore "$key" -storepass android -keypass android \
        -alias androiddebugkey -keyalg RSA -keysize 2048 -validity 10000 \
        -dname 'CN=project-cp local testing' > /dev/null
fi
.tools/android/gradle-8.11.1/bin/gradle -p android --no-daemon assembleDebug lintDebug "$@"
python3 tools/verify-android-linkage.py
mkdir -p builds/android
cp android/app/build/outputs/apk/debug/app-debug.apk builds/android/project-cp.apk
"$ANDROID_HOME/build-tools/35.0.1/apksigner" verify --verbose --print-certs builds/android/project-cp.apk
(cd builds/android && shasum -a 256 project-cp.apk > project-cp.apk.sha256)
python3 tools/prepare-android-links.py
