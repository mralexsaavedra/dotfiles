#!/usr/bin/env python3
"""Check Homebrew casks for the unattended daily update.

Reads `brew info --json=v2 --cask ...` on stdin and prints one cask name per line:
  admin   casks whose recipe may ask for an admin password. Without a terminal brew can stop
          halfway and leave the app empty (orbstack, 2026-12-28).
  broken  casks whose app is missing or has no Contents/Info.plist

Usage: brew info --json=v2 --cask NAME... | brew-cask-check.py admin|broken
"""
import json
import os
import sys

ADMIN_ARTIFACTS = {"pkg", "installer"}
# `delete` and `pkgutil` remove files outside the user's folders
ADMIN_KEYS = {"pkgutil", "delete", "kext"}


def needs_admin(node):
    if isinstance(node, list):
        return any(needs_admin(item) for item in node)
    if isinstance(node, dict):
        return any(
            key in ADMIN_KEYS or (key == "sudo" and value) or needs_admin(value)
            for key, value in node.items()
        )
    return False


def is_admin(cask):
    # `zap` only runs with `brew uninstall --zap`, never in an upgrade
    artifacts = [a for a in cask["artifacts"] if "zap" not in a]
    return any(ADMIN_ARTIFACTS & a.keys() for a in artifacts) or needs_admin(artifacts)


def is_broken(cask):
    targets = [a["target"] for a in cask["artifacts"] if "app" in a and "target" in a]
    return any(not os.path.isfile(os.path.join(t, "Contents/Info.plist")) for t in targets)


CHECKS = {"admin": is_admin, "broken": is_broken}

if __name__ == "__main__":
    if len(sys.argv) != 2 or sys.argv[1] not in CHECKS:
        sys.exit(__doc__)
    for cask in json.load(sys.stdin)["casks"]:
        if CHECKS[sys.argv[1]](cask):
            print(cask["token"])
