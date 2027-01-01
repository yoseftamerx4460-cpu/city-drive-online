#!/bin/sh
# Four checks every APK must pass before it goes to Yosef.
#
# The rule came from four "the build you sent does not work" reports in one week
# across three apps, every one of them catchable before sending. This script runs
# on the file that is about to be uploaded, not on the build folder, and it exits
# non-zero if any check fails. Never ship on a warning.
#
# usage: tools/verify_apk.sh <apk> <min_version_code> [required permission ...]
set -e
APK="$1"
MIN_CODE="${2:-0}"
shift 2 2>/dev/null || shift 1
BT="$(ls -d "$HOME"/android-sdk/build-tools/*/ 2>/dev/null | tail -1)"
AAPT="${BT}aapt2"
[ -x "$AAPT" ] || { echo "FAIL no aapt2 under $BT"; exit 2; }
[ -f "$APK" ] || { echo "FAIL no such file: $APK"; exit 2; }

fail() { echo "FAIL $1"; exit 1; }
ok()   { echo "PASS $1"; }

# 1. content: the game's own files have to be in there. An APK with an empty
#    content tree is the exact failure that shipped before.
ASSETS=$(unzip -Z1 "$APK" | grep -c '^assets/.*' || true)
GAME=$(unzip -Z1 "$APK" | grep -cE '^assets/(\.godot|assets|scripts)/' || true)
[ "$ASSETS" -gt 0 ] || fail "check 1: zero files under assets/ - this build has no content"
[ "$GAME" -gt 0 ] || fail "check 1: no .godot/assets/scripts entries - the game content is missing"
ok "check 1: content present - $ASSETS asset entries, $GAME of them game content"

# 2. manifest parses, and declares what the features need
"$AAPT" dump badging "$APK" > /tmp/_va_badging.txt 2>/tmp/_va_badging.err || {
  cat /tmp/_va_badging.err; fail "check 2: the shipped manifest does not parse"; }
PKG=$(grep -o "name='[^']*'" /tmp/_va_badging.txt | head -1 | cut -d"'" -f2)
CODE=$(grep -o "versionCode='[0-9]*'" /tmp/_va_badging.txt | head -1 | tr -dc '0-9')
[ -n "$PKG" ] || fail "check 2: manifest parsed but declares no package name"
PERMS=$("$AAPT" dump permissions "$APK" 2>/dev/null | awk -F"'" '/uses-permission/{print $2}' | tr '\n' ' ')
ok "check 2: manifest parses - package $PKG, permissions: $PERMS"
for want in "$@"; do
  case "$PERMS" in
    *"$want"*) : ;;
    *) fail "check 2: manifest does not declare $want (has: $PERMS)" ;;
  esac
done

# 3. versionCode must be above what he already runs, and both ABIs must be real
[ -n "$CODE" ] || fail "check 3: no versionCode in the manifest"
[ "$CODE" -gt "$MIN_CODE" ] || fail "check 3: versionCode $CODE is not above $MIN_CODE, he would be asked to downgrade"
for abi in armeabi-v7a arm64-v8a; do
  unzip -Z1 "$APK" | grep -q "^lib/$abi/libgodot_android.so$" || fail "check 3: no $abi native library - this phone needs both"
done
mkdir -p /tmp/_va_abi && rm -rf /tmp/_va_abi/* && unzip -o -q "$APK" 'lib/*/libgodot_android.so' -d /tmp/_va_abi
for f in /tmp/_va_abi/lib/*/libgodot_android.so; do
  [ "$(head -c 4 "$f" | od -An -tx1 | tr -d ' ')" = "7f454c46" ] || fail "check 3: $f is not an ELF library"
done
ok "check 3: versionCode $CODE is above $MIN_CODE, both ABIs present as real ELF"

# 4. the entry resources Android itself touches: the manifest, the resource table
#    and every xml under res/. If aapt2 cannot read them, the launcher cannot
#    either, and the app dies before a single frame is drawn.
"$AAPT" dump resources "$APK" > /tmp/_va_res.txt 2>/tmp/_va_res.err || {
  cat /tmp/_va_res.err; fail "check 4: the resource table does not parse"; }
grep -qi "package " /tmp/_va_res.txt || fail "check 4: resource table parsed but is empty"
XMLN=0
for x in $(unzip -Z1 "$APK" | grep -E '^res/.*\.xml$'); do
  unzip -p "$APK" "$x" > /tmp/_va_one.xml
  "$AAPT" dump xmltree "$APK" --file "$x" > /dev/null 2>/tmp/_va_one.err || {
    cat /tmp/_va_one.err; fail "check 4: $x does not parse"; }
  XMLN=$((XMLN + 1))
done
[ "$XMLN" -gt 0 ] || fail "check 4: no res/*.xml resources found to parse"
# the launcher icon and the splash theme are the first two things Android reads
# from this package, and a dangling resource id there is a launch crash. Resolve
# them by id rather than by filename: this APK's res files are renamed short.
"$AAPT" dump xmltree "$APK" --file AndroidManifest.xml > /tmp/_va_mani.xml 2>/dev/null || fail "check 4: manifest xmltree does not parse"
ICON_ID=$(grep -o 'icon(0x01010002)=@0x[0-9a-f]*' /tmp/_va_mani.xml | head -1 | grep -o '0x[0-9a-f]*$')
THEME_ID=$(grep -o 'theme(0x01010000)=@0x[0-9a-f]*' /tmp/_va_mani.xml | head -1 | grep -o '0x[0-9a-f]*$')
[ -n "$ICON_ID" ] || fail "check 4: the manifest declares no launcher icon"
grep -q "resource $ICON_ID " /tmp/_va_res.txt || fail "check 4: the launcher icon $ICON_ID does not resolve in the resource table"
[ -n "$THEME_ID" ] || fail "check 4: the manifest declares no theme"
grep -q "resource $THEME_ID " /tmp/_va_res.txt || fail "check 4: the app theme $THEME_ID does not resolve in the resource table"
ICON_NAME=$(grep "resource $ICON_ID " /tmp/_va_res.txt | head -1 | awk '{print $3}')
THEME_NAME=$(grep "resource $THEME_ID " /tmp/_va_res.txt | head -1 | awk '{print $3}')
ok "check 4: resource table and $XMLN xml resources parse; icon $ICON_ID resolves to $ICON_NAME, theme $THEME_ID to $THEME_NAME"

echo "ALL CHECKS PASSED: $APK"
