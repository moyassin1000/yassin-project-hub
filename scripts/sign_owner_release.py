#!/usr/bin/env python3
"""Sign a verified preview APK with the owner's protected release keystore.

Only invoked by the manually approved owner-release job on main.
Secrets must never be put in git, logs, or exported as build artifacts.
"""
import argparse
import base64
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import hashlib
import zipfile

REQUIRED = (
    "NOOR_KEYSTORE_B64", "NOOR_KEYSTORE_PASSWORD", "NOOR_KEY_ALIAS",
    "NOOR_KEY_PASSWORD", "NOOR_CERT_SHA256",
)

def normalize_fingerprint(value):
    result = value.replace(":", "").replace(" ", "").strip().lower()
    if not re.fullmatch(r"[a-f0-9]{64}", result):
        raise ValueError("Expected a SHA-256 certificate fingerprint")
    return result

def check_certificate(report, expected):
    fingerprints = {
        normalize_fingerprint(value)
        for value in re.findall(r"certificate SHA-256 digest:\s*([a-fA-F0-9:]+)", report)
    }
    if fingerprints != {normalize_fingerprint(expected)}:
        raise ValueError("Signing certificate does not match the pinned owner fingerprint")

def content_fingerprints(path):
    """Hash all zip members except signature metadata, including Android manifest/resources."""
    with zipfile.ZipFile(path) as archive:
        names = archive.namelist()
        if len(names) != len(set(names)):
            raise ValueError("APK contains duplicate archive members")
        return {
            name: hashlib.sha256(archive.read(name)).hexdigest()
            for name in names
            if not re.fullmatch(r"META-INF/(?:MANIFEST\.MF|[^/]+\.(?:SF|RSA|DSA|EC))", name, re.I)
        }

def sign(apk, output, apksigner):
    if apk.resolve() == output.resolve() or output.exists():
        raise ValueError("Choose a fresh output APK path")
    missing = [name for name in REQUIRED if not os.environ.get(name)]
    if missing:
        raise ValueError("Missing protected signing configuration: " + ", ".join(missing))
    expected = normalize_fingerprint(os.environ["NOOR_CERT_SHA256"])
    # Decode only within a private temporary directory; never write a key to the repository.
    with tempfile.TemporaryDirectory(prefix="noor-sign-") as directory:
        keyfile = Path(directory) / "owner.keystore"
        data = base64.b64decode(os.environ["NOOR_KEYSTORE_B64"], validate=True)
        fd = os.open(keyfile, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
        with os.fdopen(fd, "wb") as stream:
            stream.write(data)
        signed = Path(directory) / "signed.apk"
        env = dict(os.environ)
        env.pop("NOOR_KEYSTORE_B64", None)
        # Passwords are passed by environment variable name, not command-line literal.
        subprocess.run([
            str(apksigner), "sign", "--ks", str(keyfile),
            "--ks-key-alias", os.environ["NOOR_KEY_ALIAS"],
            "--ks-pass", "env:NOOR_KEYSTORE_PASSWORD",
            "--key-pass", "env:NOOR_KEY_PASSWORD",
            "--out", str(signed), str(apk),
        ], env=env, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        report = subprocess.check_output(
            [str(apksigner), "verify", "--verbose", "--print-certs", str(signed)],
            text=True, stderr=subprocess.DEVNULL,
        )
        check_certificate(report, expected)
        if content_fingerprints(apk) != content_fingerprints(signed):
            raise ValueError('Signing unexpectedly changed APK content')
        output.parent.mkdir(parents=True, exist_ok=True)
        pending = output.with_suffix(".tmp")
        try:
            shutil.copyfile(signed, pending)
            pending.replace(output)
        finally:
            pending.unlink(missing_ok=True)
    print("Owner-signed APK verified against the pinned certificate fingerprint.")

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--apk", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--apksigner", required=True, type=Path)
    args = parser.parse_args()
    try:
        sign(args.apk, args.output, args.apksigner)
    except (OSError, subprocess.SubprocessError, ValueError) as exc:
        # Avoid printing subprocess arguments or secret-bearing data.
        if isinstance(exc, subprocess.SubprocessError):
            raise SystemExit("Signing or verification failed; check protected key configuration.") from None
        raise SystemExit(str(exc)) from None

if __name__ == "__main__":
    main()
