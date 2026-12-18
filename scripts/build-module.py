#!/usr/bin/env python3
"""Package x9u-ota-keep-abl KSU module ZIP after verifying the 16.0.6 abl.img SHA-256."""
import hashlib
import os
import sys
import zipfile

EXPECTED_ABL_SHA256 = "4ad7f1db0c92f0a358e28bf18170a20533011299827d8d9a25cffd2218f1415d"
EXPECTED_ABL_SIZE = 278328


def main() -> int:
    if len(sys.argv) != 2:
        print("Usage: python scripts/build-module.py <path-to-verified-16.0.6-abl.img>")
        return 2

    abl_path = sys.argv[1]
    if not os.path.isfile(abl_path):
        print(f"ERROR: file not found: {abl_path}")
        return 1

    abl_bytes = open(abl_path, "rb").read()
    abl_sha = hashlib.sha256(abl_bytes).hexdigest()
    if len(abl_bytes) != EXPECTED_ABL_SIZE:
        print(f"ERROR: abl.img size mismatch: {len(abl_bytes)} != {EXPECTED_ABL_SIZE}")
        return 1
    if abl_sha != EXPECTED_ABL_SHA256:
        print(f"ERROR: abl.img SHA-256 mismatch: {abl_sha} != {EXPECTED_ABL_SHA256}")
        return 1

    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    mod_dir = os.path.join(root, "ksu-modules", "x9u-ota-keep-abl")
    out_dir = os.path.join(root, "dist")
    os.makedirs(out_dir, exist_ok=True)
    out_zip = os.path.join(out_dir, "x9u-ota-keep-abl-v1.0.zip")

    with zipfile.ZipFile(out_zip, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        for rel, mode in [
            ("module.prop", 0o644),
            ("customize.sh", 0o755),
            ("action.sh", 0o755),
        ]:
            raw = open(os.path.join(mod_dir, rel), "rb").read().replace(b"\r\n", b"\n")
            zi = zipfile.ZipInfo(rel)
            zi.compress_type = zipfile.ZIP_DEFLATED
            zi.external_attr = (mode & 0xFFFF) << 16
            zf.writestr(zi, raw)

        zi_abl = zipfile.ZipInfo("payload/abl.img")
        zi_abl.compress_type = zipfile.ZIP_DEFLATED
        zi_abl.external_attr = (0o644 & 0xFFFF) << 16
        zf.writestr(zi_abl, abl_bytes)

    with zipfile.ZipFile(out_zip, "r") as zf:
        assert zf.testzip() is None

    print("Built:", out_zip)
    print("SHA-256:", hashlib.sha256(open(out_zip, "rb").read()).hexdigest())
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
