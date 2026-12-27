#!/bin/sh
# Package the release APK without the packager running out of memory.
#
# The problem: when Godot drives gradle, the Kotlin compiler runs inside the same
# JVM, and its memory is never given back before packageStandardRelease, so the
# packager dies at ~1.1 GB on a 1.9 GB box.
#
# The fix: let Godot do its part (assets, manifest, resources), then run the
# gradle packaging in a fresh JVM where the Kotlin tasks are already UP-TO-DATE.
# No Kotlin compiler in the JVM that packages means it fits, every time.
set -e
cd "$(dirname "$0")/.."
GODOT=${GODOT:-$HOME/godot/Godot_v4.7.2-stable_linux.x86_64}
export ANDROID_HOME=${ANDROID_HOME:-$HOME/android-sdk}
export JAVA_HOME=${JAVA_HOME:-$HOME/dl/jdk-17.0.21.1+2}
OUT=${1:-build/CityDrive.apk}

./tools/stamp_build.sh

if [ ! -f android/build/build.gradle ]; then
  echo "installing the android build template"
  "$GODOT" --headless --path . --install-android-build-template --quit
fi

mkdir -p android/build/src/main/java/com/citydrive/updater
cp android_src/com/citydrive/updater/Updater.kt android/build/src/main/java/com/citydrive/updater/Updater.kt

M=android/build/src/main/AndroidManifest.xml
if ! grep -q "REQUEST_INSTALL_PACKAGES" "$M"; then
  python3 - "$M" <<'PY'
import sys
p=sys.argv[1]; s=open(p).read()
perm='''    <uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES" />
    <uses-permission android:name="android.permission.UPDATE_PACKAGES_WITHOUT_USER_ACTION" />
'''
s=s.replace('    <uses-feature', perm+'    <uses-feature',1)
meta='''        <meta-data android:name="org.godotengine.plugin.v2.Updater" android:value="com.citydrive.updater.Updater" />
'''
s=s.replace('    </application>', meta+'    </application>',1)
open(p,'w').write(s)
print("manifest patched")
PY
fi

# step 1: Godot writes the assets, the manifest and the resources. It will fail
# at the packaging step on this box, which is expected and not an error here.
echo "step 1: godot export (packaging may fail here by design)"
"$GODOT" --headless --path . --export-release "Android" "$OUT" || true

# step 2: package in a fresh JVM. The -P names and the "|" ABI separator are
# Godot's own contract with its build template.
echo "step 2: gradle packaging in a fresh JVM"
cd android/build
./gradlew :assembleStandardRelease \
  -Paddons_directory="$(cd ../.. && pwd)/addons" \
  -Pexport_package_name="$(sed -n 's/^package\/unique_name="\(.*\)"$/\1/p' ../../export_presets.cfg | head -1)" \
  -Pexport_version_code="$(sed -n 's/^version\/code=\([0-9]*\)$/\1/p' ../../export_presets.cfg | head -1)" \
  -Pexport_version_name="$(sed -n 's/^version\/name="\(.*\)"$/\1/p' ../../export_presets.cfg | head -1)" \
  -Pexport_version_min_sdk=24 \
  -Pexport_version_target_sdk=36 \
  "-Pexport_enabled_abis=$(sed -n 's/^architectures\/\(.*\)=true$/\1/p' ../../export_presets.cfg | head -2 | paste -sd '|' -)" \
  -Pplugins_local_binaries= -Pplugins_remote_binaries= -Pplugins_maven_repos= \
  -Pperform_zipalign=true -Pperform_signing=true \
  -Pcompress_native_libraries=false \
  -Prelease_keystore_file="$(cd ../.. && pwd)/build/keys/citydrive.keystore" \
  -Prelease_keystore_alias="$(sed -n 's/^keystore\/release_user="\(.*\)"$/\1/p' ../../export_presets.cfg | head -1)" \
  -Prelease_keystore_password="$(sed -n 's/^keystore\/release_password="\(.*\)"$/\1/p' ../../export_presets.cfg | head -1)" \
  --console=plain
cd ../..

cp android/build/build/outputs/apk/standard/release/android_release.apk "$OUT"
echo "built $OUT ($(stat -c%s "$OUT") bytes)"
