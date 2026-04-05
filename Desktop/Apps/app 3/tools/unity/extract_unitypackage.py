#!/usr/bin/env python3

"""Extract Unity .unitypackage archives into a normal Assets tree."""

from __future__ import annotations

import argparse
import io
import pathlib
import tarfile
from dataclasses import dataclass


@dataclass
class PackageRecord:
    base: str
    logical_path: str
    asset: tarfile.TarInfo | None
    meta: tarfile.TarInfo | None


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Extract a Unity .unitypackage into a target folder."
    )
    parser.add_argument("package", help="Path to the .unitypackage archive")
    parser.add_argument("destination", help="Folder to write extracted assets into")
    parser.add_argument(
        "--prefix",
        action="append",
        default=[],
        help="Only extract assets whose logical path starts with this prefix",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Print matching assets without writing files",
    )
    return parser.parse_args()


def first_path_line(raw: bytes) -> str | None:
    for line in raw.decode("utf-8", "ignore").splitlines():
        value = line.strip()
        if value and value != "00":
            return value
    return None


def should_extract(path: str, prefixes: list[str]) -> bool:
    if not prefixes:
        return True
    return any(path.startswith(prefix) for prefix in prefixes)


def iter_records(package_path: pathlib.Path) -> list[PackageRecord]:
    with tarfile.open(package_path, "r:gz") as archive:
        members = {member.name: member for member in archive.getmembers()}
        records: list[PackageRecord] = []

        for name, member in members.items():
            if not name.endswith("/pathname"):
                continue

            base = name.split("/", 1)[0]
            extracted = archive.extractfile(member)
            if extracted is None:
                continue

            logical_path = first_path_line(extracted.read())
            if logical_path is None:
                continue

            records.append(
                PackageRecord(
                    base=base,
                    logical_path=logical_path,
                    asset=members.get(f"{base}/asset"),
                    meta=members.get(f"{base}/asset.meta"),
                )
            )

        return records


def write_member(
    archive: tarfile.TarFile,
    member: tarfile.TarInfo,
    destination: pathlib.Path,
) -> None:
    destination.parent.mkdir(parents=True, exist_ok=True)
    extracted = archive.extractfile(member)
    if extracted is None:
        return
    destination.write_bytes(extracted.read())


def main() -> int:
    args = parse_args()
    package_path = pathlib.Path(args.package).expanduser().resolve()
    destination = pathlib.Path(args.destination).expanduser().resolve()
    records = iter_records(package_path)

    matches = [record for record in records if should_extract(record.logical_path, args.prefix)]

    if args.dry_run:
        for record in matches:
            print(record.logical_path)
        return 0

    with tarfile.open(package_path, "r:gz") as archive:
        for record in matches:
            if record.asset is not None:
                write_member(archive, record.asset, destination / record.logical_path)
            if record.meta is not None:
                write_member(archive, record.meta, destination / f"{record.logical_path}.meta")

    print(f"Extracted {len(matches)} assets into {destination}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
