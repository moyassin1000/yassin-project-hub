#!/usr/bin/env python3
"""Apply original Noor branding after Flutter scaffold generation; verify the built APK."""
import argparse
import hashlib
import os
from pathlib import Path
import re
import subprocess
import xml.etree.ElementTree as ET
import zipfile

ANDROID = "http://schemas.android.com/apk/res/android"
ET.register_namespace("android", ANDROID)
APP = Path("android/app/src/main")
RES = APP / "res"
VERSION = "0.3.1"
EMERALD = "#174A40"
GOLD = "#E6BD72"
IVORY = "#FFF8E6"

# Original open-book and light motif, centred in the adaptive icon safe zone.
PATHS = f'''    <path android:fillColor="{GOLD}" android:pathData="M54,23 L57,33 L67,36 L57,39 L54,49 L51,39 L41,36 L51,33 Z"/>
    <path android:fillColor="{IVORY}" android:pathData="M28,45 C39,43 47,46 54,53 C61,46 69,43 80,45 L80,72 C69,70 61,73 54,80 C47,73 39,70 28,72 Z"/>
    <path android:fillColor="{EMERALD}" android:pathData="M34,51 C41,51 47,54 51,58 L51,70 C45,67 40,66 34,66 Z M74,51 C67,51 61,54 57,58 L57,70 C63,67 68,66 74,66 Z"/>
    <path android:fillColor="{GOLD}" android:pathData="M53,54 L55,54 L55,76 L53,76 Z"/>
'''

def write_resource(relative, content):
    path = RES / relative
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content, encoding="utf-8")

def vector(background=False):
    bg = f'    <path android:fillColor="{EMERALD}" android:pathData="M0,0 H108 V108 H0 Z"/>\n' if background else ""
    return f'''<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="{ANDROID}" android:width="108dp" android:height="108dp"
    android:viewportWidth="108" android:viewportHeight="108">
{bg}{PATHS}</vector>
'''

def build_info():
    run = int(os.environ.get("RUN_NUMBER", "0"))
    attempt = int(os.environ.get("RUN_ATTEMPT", "1"))
    if run < 1 or not 1 <= attempt < 100:
        raise SystemExit("Set RUN_NUMBER >= 1 and RUN_ATTEMPT to 1..99")
    code = run * 100 + attempt
    if code > 2100000000:
        raise SystemExit("Android versionCode exceeds the supported range")
    build = f"{run}.{attempt}"
    return f"نور {build}", f"{VERSION}-build.{build}", code

def prepare():
    label, version, code = build_info()
    manifest = APP / "AndroidManifest.xml"
    tree = ET.parse(manifest)
    app = tree.getroot().find("application")
    if app is None:
        raise SystemExit("Android manifest has no application")
    app.set(f"{{{ANDROID}}}label", label)
    app.set(f"{{{ANDROID}}}icon", "@mipmap/noor_launcher")
    app.set(f"{{{ANDROID}}}roundIcon", "@mipmap/noor_launcher")
    tree.write(manifest, encoding="utf-8", xml_declaration=True)
    write_resource("mipmap-anydpi/noor_launcher.xml", vector(background=True))
    write_resource("drawable/noor_launcher_foreground.xml", vector())
    write_resource("values/noor_branding.xml", f'<resources><color name="noor_launcher_background">{EMERALD}</color></resources>\n')
    write_resource("mipmap-anydpi-v26/noor_launcher.xml", f'''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="{ANDROID}">
    <background android:drawable="@color/noor_launcher_background"/>
    <foreground android:drawable="@drawable/noor_launcher_foreground"/>
</adaptive-icon>
''')
    print(f"Configured {label}, version {version} ({code})")

def verify(apk, aapt):
    label, version, code = build_info()
    def dump(*args):
        return subprocess.check_output([str(aapt), "dump", *args], text=True)
    badging = dump("badging", str(apk))
    assert f"versionCode='{code}'" in badging, "Incorrect Android versionCode"
    assert f"versionName='{version}'" in badging, "Incorrect Android versionName"
    assert f"application-label:'{label}'" in badging, "Incorrect launcher label"
    resources = dump("resources", str(apk))
    match = re.search(r"resource\s+(0x[0-9a-fA-F]+)\s+(?:[\w.]+:)?mipmap/noor_launcher\b", resources)
    assert match, "Noor launcher resource is missing from compiled APK"
    assert "drawable/noor_launcher_foreground" in resources, "Adaptive foreground resource is missing"
    tree = dump("xmltree", "--file", "AndroidManifest.xml", str(apk))
    for attr in ("icon", "roundIcon"):
        assert any(re.search(rf"\b{attr}\(", line) and match.group(1).lower() in line.lower()
                   for line in tree.splitlines()), f"Manifest {attr} does not point to Noor launcher"
    with zipfile.ZipFile(apk) as archive:
        assert archive.testzip() is None, "APK archive has corrupted members"
        for asset in ("assets/data/hadith_selected.json", "assets/data/adhkar_ar.json",
                      "assets/data/quran_uthmani.json", "THIRD_PARTY_NOTICES.md"):
            compiled = archive.read("assets/flutter_assets/" + asset)
            assert compiled == Path(asset).read_bytes(), f"Compiled asset differs: {asset}"
    print(badging.splitlines()[0])
    print(f"Verified launcher label and both icon references: {label}")
    print("Verified exact bundled Quran, hadith, adhkar and attribution files.")
    print("SHA-256:", hashlib.sha256(Path(apk).read_bytes()).hexdigest())

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("mode", choices=["prepare", "verify"])
    parser.add_argument("--apk", type=Path)
    parser.add_argument("--aapt", type=Path)
    args = parser.parse_args()
    if args.mode == "prepare":
        prepare()
    elif args.apk and args.aapt:
        verify(args.apk, args.aapt)
    else:
        parser.error("verify requires --apk and --aapt")

if __name__ == "__main__":
    main()
