#!/usr/bin/env python3
"""Recompress the native libs inside a built APK, in place, and re-sign it.

The gradle packager stores lib/*.so uncompressed (extractNativeLibs=false),
which costs about 98 MB of download. The editor export has always compressed
them and his phone has installed every one of those builds, so the mechanism is
already proven on the device. Deflating them here takes about 8 seconds and
needs no JVM, which matters because the gradle packager runs out of memory on
this box when it tries to do it itself.

Signing happens after the rewrite, with the same key, so the update path keeps
working.
"""
import os, subprocess, sys, zipfile, tempfile, shutil, re, configparser

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
APK = sys.argv[1]
PRESET = os.path.join(ROOT, "export_presets.cfg")

def preset_value(key):
    for line in open(PRESET, encoding="utf-8"):
        if line.startswith(key + "="):
            return line.split("=", 1)[1].strip().strip('"')
    raise SystemExit("missing " + key)

ks = preset_value("keystore/release")
if ks.startswith("res://"):
    ks = os.path.join(ROOT, ks[6:])
alias = preset_value("keystore/release_user")
pw = preset_value("keystore/release_password")

def flip_extract_native_libs(xml):
    """Set android:extractNativeLibs to true inside the binary manifest.

    Compressed libs need it, and it is the setting every build his phone has
    installed was made with. AGP writes false, so the attribute is already
    there: this is a 4-byte in-place change, no offsets move. The attribute is
    found through the resource map chunk, which is the only place the numeric
    id appears.
    """
    xml = bytearray(xml)
    RES_MAP, START_ELEMENT = 0x0180, 0x0102
    TARGET = 0x010104EA
    u16 = lambda o: int.from_bytes(xml[o:o + 2], "little")
    u32 = lambda o: int.from_bytes(xml[o:o + 4], "little")
    resmap = None
    pos = 8  # past the file header
    while pos + 8 <= len(xml):
        ctype, hsize, csize = u16(pos), u16(pos + 2), u32(pos + 4)
        if csize < 8:
            break
        if ctype == RES_MAP:
            resmap = [u32(pos + 8 + 4 * k) for k in range((csize - 8) // 4)]
        elif ctype == START_ELEMENT and resmap is not None:
            body = pos + hsize
            acount = u16(body + 12)
            astart = u16(body + 8)
            asize = u16(body + 10) or 20
            for a in range(acount):
                at = body + astart + a * asize
                name_idx = u32(at + 4)
                if name_idx < len(resmap) and resmap[name_idx] == TARGET:
                    xml[at + 15] = 0x12                     # INT_BOOLEAN
                    xml[at + 16:at + 20] = (0xFFFFFFFF).to_bytes(4, "little")
                    return bytes(xml)
        pos += csize
    raise SystemExit("extractNativeLibs attribute not found in manifest")

tmp = APK + ".shrink"
src = zipfile.ZipFile(APK)
dst = zipfile.ZipFile(tmp, "w", zipfile.ZIP_DEFLATED, compresslevel=6)
libs = 0
for i in src.infolist():
    data = src.read(i.filename)
    if i.filename == "AndroidManifest.xml":
        dst.writestr(i, flip_extract_native_libs(data))
    elif i.filename.startswith("lib/") and i.filename.endswith(".so"):
        info = zipfile.ZipInfo(i.filename, date_time=i.date_time)
        info.external_attr = i.external_attr
        dst.writestr(info, data, zipfile.ZIP_DEFLATED)
        libs += 1
    else:
        dst.writestr(i, data)
dst.close(); src.close()
shutil.move(tmp, APK)
print("recompressed %d native libs" % libs)

sdk = os.environ.get("ANDROID_HOME") or os.path.expanduser("~/android-sdk")
bt = sorted(os.path.join(sdk, "build-tools", d) for d in os.listdir(os.path.join(sdk, "build-tools")))[-1]
env = dict(os.environ)
env["JAVA_HOME"] = os.environ.get("JAVA_HOME") or os.path.expanduser("~/dl/jdk-17.0.21.1+2")
apksigner = os.path.join(bt, "apksigner")
subprocess.run([apksigner, "sign", "--ks", ks, "--ks-key-alias", alias,
                "--ks-pass", "pass:" + pw, "--key-pass", "pass:" + pw, APK],
               check=True, env=env)
subprocess.run([apksigner, "verify", APK], check=True, env=env)
print("signed and verified: %.1f MB" % (os.path.getsize(APK) / 1e6))
