#!/usr/bin/env python3
"""Write a SideStore / AltStore Classic source for a tagged IPA."""

import argparse
import datetime
import hashlib
import json
from pathlib import Path
import plistlib
import re
from urllib.parse import quote
from zipfile import ZipFile


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("ipa", type=Path)
    parser.add_argument("repository", help="GitHub owner/repository")
    parser.add_argument("tag")
    args = parser.parse_args()

    with ZipFile(args.ipa) as archive:
        info = plistlib.loads(archive.read("Payload/OpenScreens.app/Info.plist"))
    version = info["CFBundleShortVersionString"]
    if not re.fullmatch(r"\d+\.\d+\.\d+", version) or args.tag != f"ios-v{version}":
        parser.error(f"release tag must match the IPA version (ios-v{version})")

    bundle_id = info["CFBundleIdentifier"]
    owner = args.repository.split("/", 1)[0]
    repository_url = f"https://github.com/{args.repository}"
    icon_url = f"{repository_url}/releases/download/{quote(args.tag)}/icon.png"
    with args.ipa.open("rb") as ipa_file:
        sha256 = hashlib.file_digest(ipa_file, "sha256").hexdigest()

    source = {
        "name": "OpenScreens Personal",
        "identifier": f"{bundle_id}.source",
        "sourceURL": f"{repository_url}/releases/latest/download/altstore.json",
        "website": repository_url,
        "iconURL": icon_url,
        "apps": [{
            "name": info["CFBundleDisplayName"],
            "bundleIdentifier": bundle_id,
            "developerName": owner,
            "localizedDescription": "OpenScreens iPhone and iPad build from this fork.",
            "iconURL": icon_url,
            "category": "utilities",
            "appPermissions": {
                "entitlements": [],
                "privacy": {
                    key: value for key, value in info.items()
                    if key.endswith("UsageDescription") and isinstance(value, str)
                },
            },
            "versions": [{
                "version": version,
                "buildVersion": info["CFBundleVersion"],
                "date": datetime.datetime.now(datetime.timezone.utc).date().isoformat(),
                "minOSVersion": info["MinimumOSVersion"],
                "downloadURL": f"{repository_url}/releases/download/{quote(args.tag)}/{quote(args.ipa.name)}",
                "size": args.ipa.stat().st_size,
                "sha256": sha256,
            }],
        }],
        "news": [],
    }
    args.ipa.with_name("altstore.json").write_text(json.dumps(source, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
