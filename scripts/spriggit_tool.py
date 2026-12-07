#!/usr/bin/env python3
"""Wraps Spriggit.CLI to deserialize a human-readable ESM source directory
into a binary .esm (build time), or serialize a binary .esm back into the
human-readable source form (the `serialize` CMake target, for developers
editing the plugin in-game and exporting their changes).

Spriggit.CLI is a .NET tool; on non-Windows hosts it is run under `wine`
if its path ends in `.exe`, otherwise invoked directly (a `dotnet tool
install`-shimmed Spriggit.CLI runs natively on Linux/macOS).
"""
import argparse
import json
import os
import platform
import re
import subprocess
import sys


def build_command(exe_path: str, args: list[str]) -> list[str]:
    if platform.system() != "Windows" and exe_path.lower().endswith(".exe"):
        wine = os.environ.get("WINE", "wine")
        return [wine, exe_path] + args
    return [exe_path] + args


def _load_meta_yaml(path):
    meta = {}
    pattern = re.compile(r"^ ? ?(\w+):\s*(.+)$")
    with open(path, "r", encoding="utf-8") as f:
        for line in f:
            m = pattern.match(line.rstrip("\n"))
            if not m:
                continue
            key, value = m.group(1), m.group(2)
            if key in ("PackageName", "Version", "GameRelease", "ModKey") and key not in meta:
                meta[key] = value
            if all(k in meta for k in ("PackageName", "Version", "GameRelease", "ModKey")):
                return meta
    return None


def _load_meta_json(path):
    with open(path, "r", encoding="utf-8") as f:
        data = json.load(f)

    if "SpriggitSource" in data:
        package_name = data["SpriggitSource"].get("PackageName")
        version = data["SpriggitSource"].get("Version")
    else:
        package_name = data.get("PackageName")
        version = data.get("Version")

    game_release = data.get("GameRelease")
    mod_key = data.get("ModKey")

    if package_name and version and game_release and mod_key:
        return {
            "PackageName": package_name,
            "Version": version,
            "GameRelease": game_release,
            "ModKey": mod_key,
        }
    return None


def _load_meta_file(path):
    if path.endswith(".json"):
        return _load_meta_json(path)
    if path.endswith(".yaml"):
        return _load_meta_yaml(path)
    return None


def load_meta(path):
    """Load spriggit metadata from a meta file, or by probing the usual
    filenames inside a directory. Returns None if not found."""
    if os.path.isfile(path):
        return _load_meta_file(path)
    if os.path.isdir(path):
        for name in ("spriggit-meta.json", "RecordData.yaml", "RecordData.json"):
            candidate = os.path.join(path, name)
            if os.path.isfile(candidate):
                meta = _load_meta_file(candidate)
                if meta:
                    return meta
    return None


def cmd_meta(args):
    meta = load_meta(args.srcdir)
    if not meta:
        sys.exit(f"Failed to load spriggit meta from: {args.srcdir}")
    print(json.dumps(meta))


def cmd_deserialize(args):
    meta = load_meta(args.srcdir)
    if not meta:
        sys.exit(f"Failed to load spriggit meta from: {args.srcdir}")

    argv = ["deserialize", "-i", args.srcdir, "-o", args.outfile]
    print(f"Deserializing {args.srcdir} -> {args.outfile}")
    subprocess.run(build_command(args.spriggit, argv), check=True)


def cmd_serialize(args):
    meta = load_meta(args.srcdir)
    if not meta:
        sys.exit(f"Failed to load spriggit meta from: {args.srcdir}")

    esm_path = os.path.join(args.esm_dir, meta["ModKey"])
    argv = [
        "serialize",
        "-i", esm_path,
        "-o", args.srcdir,
        "-c",
        "-g", args.gamerel or meta["GameRelease"],
        "-p", args.pkgname or meta["PackageName"],
        "-v", args.pkgver or meta["Version"],
    ]
    print(f"Serializing {esm_path} -> {args.srcdir}")
    subprocess.run(build_command(args.spriggit, argv), check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)

    p_meta = sub.add_parser("meta", help="Print spriggit metadata as JSON")
    p_meta.add_argument("--srcdir", required=True)
    p_meta.set_defaults(func=cmd_meta)

    p_deserialize = sub.add_parser("deserialize", help="Build a binary .esm from source")
    p_deserialize.add_argument("--spriggit", required=True)
    p_deserialize.add_argument("--srcdir", required=True)
    p_deserialize.add_argument("--outfile", required=True)
    p_deserialize.set_defaults(func=cmd_deserialize)

    p_serialize = sub.add_parser("serialize", help="Export a binary .esm back to source form")
    p_serialize.add_argument("--spriggit", required=True)
    p_serialize.add_argument("--srcdir", required=True)
    p_serialize.add_argument("--esm-dir", required=True, dest="esm_dir")
    p_serialize.add_argument("--gamerel")
    p_serialize.add_argument("--pkgname")
    p_serialize.add_argument("--pkgver")
    p_serialize.set_defaults(func=cmd_serialize)

    args = parser.parse_args()
    args.func(args)


if __name__ == "__main__":
    main()
