#!/usr/bin/env python3
"""Fail closed when compiled release endpoints differ from production."""
import argparse
import hashlib
import json
import plistlib
import zipfile
from pathlib import Path

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("artifact", type=Path)
parser.add_argument("--version", required=True)
parser.add_argument("--build", required=True)
args = parser.parse_args()
required = [b"https://api.piposmart.example/api/v1", b"wss://api.piposmart.example/api/v1/ws"]
checked = []

def proto_fields(data):
    """Read the wire fields needed from AAPT's protobuf XML manifest."""
    pos = 0
    def varint():
        nonlocal pos
        value, shift = 0, 0
        while True:
            byte = data[pos]
            pos += 1
            value |= (byte & 127) << shift
            if byte < 128:
                return value
            shift += 7
    while pos < len(data):
        key = varint()
        wire = key & 7
        if wire == 0:
            value = varint()
        elif wire == 2:
            size = varint()
            value = data[pos:pos + size]
            pos += size
        elif wire in (1, 5):
            size = 8 if wire == 1 else 4
            value = data[pos:pos + size]
            pos += size
        else:
            raise ValueError("Unsupported protobuf wire type")
        yield key >> 3, value

with zipfile.ZipFile(args.artifact) as archive:
    if args.artifact.suffix == ".aab":
        binaries = [n for n in archive.namelist() if n.startswith("base/lib/") and n.endswith("/libapp.so")]
        root = dict(proto_fields(archive.read("base/manifest/AndroidManifest.xml")))[1]
        attributes = {}
        for field, value in proto_fields(root):
            if field == 4:
                attribute = dict(proto_fields(value))
                attributes[attribute[2].decode()] = attribute.get(3, b"").decode()
        assert attributes["package"] == "id.piposmart.pro.app", "Wrong Android application ID"
        assert attributes["versionName"] == args.version, "Wrong Android version"
        assert attributes["versionCode"] == args.build, "Wrong Android build"
    elif args.artifact.suffix == ".ipa":
        binaries = [n for n in archive.namelist() if n.endswith("/Frameworks/App.framework/App")]
        info_path = next(n for n in archive.namelist() if n.startswith("Payload/") and n.count("/") == 2 and n.endswith("/Info.plist"))
        info = plistlib.loads(archive.read(info_path))
        assert info["CFBundleShortVersionString"] == args.version, "Wrong iOS version"
        assert info["CFBundleVersion"] == args.build, "Wrong iOS build"
        assert info["CFBundleIdentifier"] == "id.piposmart.pro.app", "Wrong iOS bundle ID"
    else:
        raise SystemExit("Only AAB and IPA release artifacts supported")
    assert binaries, "No compiled Dart binary found"
    for name in binaries:
        data = archive.read(name)
        assert all(endpoint in data for endpoint in required), f"Missing production endpoints in {name}"
        assert b"api-dev.piposmart.example" not in data, f"Development endpoint embedded in {name}"
        checked.append(name)
print(json.dumps({"artifact": str(args.artifact), "version": args.version, "build": args.build,
                  "sha256": hashlib.sha256(args.artifact.read_bytes()).hexdigest(),
                  "compiled_binaries_verified": checked, "production_endpoints": [x.decode() for x in required]}, indent=2))
