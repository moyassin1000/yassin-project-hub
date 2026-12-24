#!/usr/bin/env python3
"""Apply Sakina Android branding, splash resources, adhan sounds and APK verification."""
import argparse
import hashlib
import os
from pathlib import Path
import re
import subprocess
import time
import urllib.error
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET
import zipfile

ANDROID = "http://schemas.android.com/apk/res/android"
ET.register_namespace("android", ANDROID)
APP = Path("android/app/src/main")
RES = APP / "res"
VERSION = "0.3.2"
EMERALD = "#174A40"
GOLD = "#E6BD72"
IVORY = "#FFF8E6"
ADHAN_COMMIT = "b9180a2bb769f74cff8e378ef2cc7aaf8db5cd5b"
ADHAN_FILES = {
    "adhan_mishary": "Mishary_Al_Afasy_-_HQ_(مشاري_العفاسي).mp3",
    "adhan_haram": "Ali_Ibn_Ahmad_Mala_1_-_Al_Haram_Al_Maki_(علي_بن_أحمد_ملا_-_الحرم_المكي).mp3",
    "adhan_nasser": "Nasser_Al_Qatami_-_HQ_(ناصر_القطامي).mp3",
    "adhan_yasser": "Yasser_Al-Dosari_-_Saudi_Arabia_(ياسر_الدوسري_-_المملكة_العربية_السعودية).mp3",
}

# Crescent and star motif, centred inside the adaptive icon safe zone.
PATHS = f'''    <path android:fillColor="{GOLD}" android:pathData="M64,18 C44,18 28,34 28,54 C28,74 44,90 64,90 C49,80 42,68 42,54 C42,40 49,28 64,18 Z"/>
    <path android:fillColor="{IVORY}" android:pathData="M77,25 L80,33 L88,36 L80,39 L77,47 L74,39 L66,36 L74,33 Z"/>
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

def notification_vector():
    return f'''<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="{ANDROID}" android:width="24dp" android:height="24dp"
    android:viewportWidth="108" android:viewportHeight="108">
    <path android:fillColor="#FFFFFFFF" android:pathData="M64,18 C44,18 28,34 28,54 C28,74 44,90 64,90 C49,80 42,68 42,54 C42,40 49,28 64,18 Z"/>
    <path android:fillColor="#FFFFFFFF" android:pathData="M77,25 L80,33 L88,36 L80,39 L77,47 L74,39 L66,36 L74,33 Z"/>
</vector>
'''

def download_adhan_audio():
    raw = RES / "raw"
    raw.mkdir(parents=True, exist_ok=True)
    for resource, filename in ADHAN_FILES.items():
        url = "https://raw.githubusercontent.com/Kiwifu/adhan-mp3/" + ADHAN_COMMIT + "/" + urllib.parse.quote(filename, safe="")
        request = urllib.request.Request(url, headers={"User-Agent": "Sakina-Android-build"})
        for attempt in range(1, 7):
            try:
                with urllib.request.urlopen(request, timeout=60) as response:
                    data = response.read()
                if len(data) < 100_000 or not (data.startswith(b"ID3") or (data[0] == 255 and data[1] & 224 == 224)):
                    raise ValueError("Incomplete or invalid MP3")
                break
            except (urllib.error.URLError, TimeoutError, OSError, ValueError) as exc:
                if attempt == 6:
                    raise SystemExit(f"Adhan download failed for {resource} after {attempt} attempts: {exc}") from exc
                delay = min(30, 2 ** attempt)
                print(f"Retrying {resource} in {delay}s: {exc}", flush=True)
                time.sleep(delay)
        (raw / (resource + ".mp3")).write_bytes(data)
        print("Bundled", resource, len(data), "bytes")

    # These sounds are looked up by string name from Dart. The Android
    # resource shrinker cannot see those references, so retain them explicitly.
    keep = """<?xml version="1.0" encoding="utf-8"?>
<resources xmlns:tools="http://schemas.android.com/tools"
    tools:keep="@raw/adhan_mishary,@raw/adhan_haram,@raw/adhan_nasser,@raw/adhan_yasser" />
"""
    (raw / "keep.xml").write_text(keep, encoding="utf-8")
    print("Added Android resource shrinker keep rules for all four adhan sounds")

def configure_splash_theme():
    write_resource("drawable/sakina_splash_mark.xml", vector())
    write_resource("drawable/sakina_launch_background.xml", f'''<?xml version="1.0" encoding="utf-8"?>
<layer-list xmlns:android="{ANDROID}">
    <item android:drawable="@color/sakina_launcher_background"/>
    <item android:drawable="@drawable/sakina_splash_mark"
        android:gravity="center" android:width="148dp" android:height="148dp"/>
</layer-list>
''')
    styles = RES / "values/styles.xml"
    if not styles.exists():
        return
    tree = ET.parse(styles)
    root = tree.getroot()
    for style in root.findall("style"):
        name = style.get("name")
        target = "@drawable/sakina_launch_background" if name == "LaunchTheme" else "@color/sakina_launcher_background" if name == "NormalTheme" else None
        if target is None:
            continue
        item = next((x for x in style.findall("item") if x.get("name") == "android:windowBackground"), None)
        if item is None:
            item = ET.SubElement(style, "item", {"name": "android:windowBackground"})
        item.text = target
    tree.write(styles, encoding="utf-8", xml_declaration=True)

def disable_release_resource_shrinking(path):
    text = path.read_text(encoding="utf-8")
    marker = re.compile(r"(buildTypes\s*\{\s*release\s*\{)")
    if path.suffix == ".kts":
        directives = "\n        isMinifyEnabled = false\n        isShrinkResources = false"
    else:
        directives = "\n        minifyEnabled false\n        shrinkResources false"
    if not marker.search(text):
        raise SystemExit("Cannot locate Android release build type to disable resource shrinking")
    text = marker.sub(lambda match: match.group(1) + directives, text, count=1)
    path.write_text(text, encoding="utf-8")
    print("Disabled release minification and resource shrinking in", path)

def configure_gradle():
    kotlin = Path("android/app/build.gradle.kts")
    groovy = Path("android/app/build.gradle")
    if kotlin.exists():
        path = kotlin
        text = path.read_text(encoding="utf-8")
        text = re.sub(r"compileSdk\s*=\s*flutter\.compileSdkVersion", "compileSdk = 36", text)
        if "isCoreLibraryDesugaringEnabled" not in text:
            if "compileOptions {" not in text:
                raise SystemExit("Cannot enable core library desugaring: compileOptions block is missing")
            text = text.replace("compileOptions {", "compileOptions {\n        isCoreLibraryDesugaringEnabled = true", 1)
        dependency = 'coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")'
        if not re.search(r"^\s*coreLibraryDesugaring\s*\(", text, re.MULTILINE):
            # Append a standalone dependencies block. This also handles templates
            # whose existing dependencies block is formatted differently.
            text = text.rstrip() + "\n\ndependencies {\n    " + dependency + "\n}\n"
        if not re.search(r"^\s*coreLibraryDesugaring\s*\(", text, re.MULTILINE):
            raise SystemExit("Failed to add desugar_jdk_libs to Kotlin Gradle dependencies")
        path.write_text(text, encoding="utf-8")
    elif groovy.exists():
        path = groovy
        text = path.read_text(encoding="utf-8")
        text = re.sub(r"compileSdkVersion\s+flutter\.compileSdkVersion", "compileSdkVersion 36", text)
        if "coreLibraryDesugaringEnabled true" not in text:
            if "compileOptions {" not in text:
                raise SystemExit("Cannot enable core library desugaring: compileOptions block is missing")
            text = text.replace("compileOptions {", "compileOptions {\n        coreLibraryDesugaringEnabled true", 1)
        dependency = "coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'"
        if not re.search(r"^\s*coreLibraryDesugaring\s+['\"]com\.android\.tools:desugar_jdk_libs:", text, re.MULTILINE):
            text = text.rstrip() + "\n\ndependencies {\n    " + dependency + "\n}\n"
        if not re.search(r"^\s*coreLibraryDesugaring\s+['\"]com\.android\.tools:desugar_jdk_libs:", text, re.MULTILINE):
            raise SystemExit("Failed to add desugar_jdk_libs to Groovy Gradle dependencies")
        path.write_text(text, encoding="utf-8")
    else:
        raise SystemExit("No Android app Gradle file found (build.gradle.kts or build.gradle)")
    disable_release_resource_shrinking(path)
    print("Configured core library desugaring dependency in", path)

def build_info():
    run = int(os.environ.get("RUN_NUMBER", "0"))
    attempt = int(os.environ.get("RUN_ATTEMPT", "1"))
    if run < 1 or not 1 <= attempt < 100:
        raise SystemExit("Set RUN_NUMBER >= 1 and RUN_ATTEMPT to 1..99")
    code = run * 100 + attempt
    if code > 2100000000:
        raise SystemExit("Android versionCode exceeds the supported range")
    build = f"{run}.{attempt}"
    return "Sakina", f"{VERSION}-build.{build}", code

def prepare():
    label, version, code = build_info()
    manifest = APP / "AndroidManifest.xml"
    tree = ET.parse(manifest)
    app = tree.getroot().find("application")
    if app is None:
        raise SystemExit("Android manifest has no application")
    app.set(f"{{{ANDROID}}}label", label)
    app.set(f"{{{ANDROID}}}icon", "@mipmap/sakina_launcher")
    app.set(f"{{{ANDROID}}}roundIcon", "@mipmap/sakina_launcher")
    tree.write(manifest, encoding="utf-8", xml_declaration=True)
    write_resource("mipmap-anydpi/sakina_launcher.xml", vector(background=True))
    write_resource("drawable/sakina_launcher_foreground.xml", vector())
    write_resource("drawable/sakina_notification.xml", notification_vector())
    write_resource("values/sakina_branding.xml", f'<resources><color name="sakina_launcher_background">{EMERALD}</color></resources>\n')
    write_resource("mipmap-anydpi-v26/sakina_launcher.xml", f'''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="{ANDROID}">
    <background android:drawable="@color/sakina_launcher_background"/>
    <foreground android:drawable="@drawable/sakina_launcher_foreground"/>
</adaptive-icon>
''')
    configure_splash_theme()
    configure_gradle()
    download_adhan_audio()
    print(f"Configured {label}, version {version} ({code})")

def verify(apk, aapt):
    label, version, code = build_info()
    def dump(*args):
        return subprocess.check_output([str(aapt), "dump", *args], text=True)
    badging = dump("badging", str(apk))
    assert f"versionCode='{code}'" in badging, "Incorrect Android versionCode"
    assert f"versionName='{version}'" in badging, "Incorrect Android versionName"
    assert f"application-label:'{label}'" in badging, "Incorrect Android launcher label"
    resources = dump("resources", str(apk))
    for name in ADHAN_FILES:
        assert "raw/" + name in resources, (
            "Adhan raw resource is missing from APK resource table: " + name
        )
    match = re.search(r"resource\s+(0x[0-9a-fA-F]+)\s+(?:[\w.]+:)?mipmap/sakina_launcher\b", resources)
    assert match, "Sakina launcher resource is missing from compiled APK"
    assert "drawable/sakina_launcher_foreground" in resources, "Adaptive foreground resource is missing"
    tree = dump("xmltree", "--file", "AndroidManifest.xml", str(apk))
    for attr in ("icon", "roundIcon"):
        assert any(re.search(rf"\b{attr}\(", line) and match.group(1).lower() in line.lower()
                   for line in tree.splitlines()), f"Manifest {attr} does not point to Sakina launcher"
    with zipfile.ZipFile(apk) as archive:
        assert archive.testzip() is None, "APK archive has corrupted members"
        for asset in ("assets/data/hadith_selected.json", "assets/data/adhkar_ar.json",
                      "assets/data/quran_uthmani.json", "THIRD_PARTY_NOTICES.md"):
            compiled = archive.read("assets/flutter_assets/" + asset)
            assert compiled == Path(asset).read_bytes(), f"Compiled asset differs: {asset}"

        # Android compiles raw resources into its resource table; they are
        # not guaranteed to remain as standalone ZIP members with the source
        # filename. Verify the compiled resource IDs above and independently
        # revalidate every source MP3 that was supplied to the Android build.
        for name in ADHAN_FILES:
            source = RES / "raw" / (name + ".mp3")
            assert source.is_file(), "Adhan source file disappeared before APK verification: " + name
            data = source.read_bytes()
            assert len(data) >= 100_000, "Adhan source MP3 is unexpectedly small: " + name
            valid_mp3_header = (
                data[:3] == b"ID3"
                or (len(data) >= 2 and data[0] == 0xFF and (data[1] & 0xE0) == 0xE0)
            )
            assert valid_mp3_header, "Adhan source MP3 has an invalid header: " + name
    print(badging.splitlines()[0])
    print(f"Verified Sakina launcher label and both icon references: {label}")
    print("Verified four offline adhan audio resources and Quran, hadith, adhkar attribution files.")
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
