#!/usr/bin/env python3

import json
import os
import pathlib
import sys


def load_report(path):
    with open(path, encoding="utf-8") as report_file:
        return json.load(report_file)


def main():
    if len(sys.argv) != 4:
        raise SystemExit(
            "usage: link-album-archive.py DESTINATION DATE_REPORT ALBUM_REPORT"
        )

    destination = pathlib.Path(sys.argv[1]).resolve()
    date_report = load_report(sys.argv[2])
    album_report = load_report(sys.argv[3])
    album_root = destination / "Albums"
    canonical_by_key = {}
    canonical_by_uuid = {}

    for record in date_report:
        filename = record.get("filename", "")
        uuid = record.get("uuid", "")
        if not uuid or not filename:
            continue
        source = pathlib.Path(filename)
        if not source.is_absolute():
            source = destination / source
        if source.is_file() and "Albums" not in source.relative_to(destination).parts:
            key = (uuid, source.name)
            if key not in canonical_by_key:
                canonical_by_key[key] = source
            canonical_by_uuid.setdefault((uuid, source.suffix.lower()), []).append(source)

    linked = 0
    unresolved = 0
    for record in album_report:
        filename = record.get("filename", "")
        uuid = record.get("uuid", "")
        if not uuid or not filename:
            continue
        album_file = pathlib.Path(filename)
        if not album_file.is_absolute():
            album_file = destination / "Albums" / album_file
        try:
            album_file.relative_to(album_root)
        except ValueError:
            continue
        source = canonical_by_key.get((uuid, album_file.name))
        if source is None:
            candidates = canonical_by_uuid.get((uuid, album_file.suffix.lower()), [])
            if len(candidates) == 1:
                source = candidates[0]
        if source is None:
            unresolved += 1
            continue
        album_file.parent.mkdir(parents=True, exist_ok=True)
        if album_file.is_symlink() or album_file.is_file():
            album_file.unlink()
        elif album_file.exists():
            unresolved += 1
            continue
        relative_source = os.path.relpath(source, album_file.parent)
        album_file.symlink_to(relative_source)
        linked += 1

    print(f"Created {linked} album links")
    if unresolved:
        print(f"Could not link {unresolved} album entries", file=sys.stderr)


if __name__ == "__main__":
    main()
