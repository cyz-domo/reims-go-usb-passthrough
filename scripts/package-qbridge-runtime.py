#!/usr/bin/env python3
"""Package a local Reims QBridge runtime and the sources of its rebuilt components."""

import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import tarfile
import zipfile


USB_PATCHES = (
    ("qemu-xhci-segmented-transfer-ring.patch", "vendor/qemu"),
    ("qbridge-windows-transport.patch", "qbridge"),
)


def sha256(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def files_under(root):
    return sorted(path for path in root.rglob("*") if path.is_file())


def add_sources(bundle, qemu, qbridge):
    tracked = subprocess.check_output(["git", "-C", qemu, "ls-files", "-z"]).split(b"\0")
    entries = {Path(name.decode("utf-8")) for name in tracked if name}
    entries.add(Path("hw/usb/dev-usbip.c"))
    for relative in sorted(entries):
        source = qemu / relative
        if source.is_file() or source.is_symlink():
            bundle.add(source, "qemu/" + relative.as_posix(), recursive=False)
    for source in files_under(qbridge):
        relative = source.relative_to(qbridge)
        if ".git" not in relative.parts:
            bundle.add(source, "qbridge/" + relative.as_posix(), recursive=False)


def package(args):
    base_manifest = args.base / "manifest.json"
    manifest = json.loads(base_manifest.read_text(encoding="utf-8-sig"))
    base_id = manifest["commit"]
    if not re.fullmatch(r"[A-Za-z0-9_-]{1,64}", args.release_id) or args.release_id == base_id:
        raise ValueError("Use a new runtime ID")
    if any(
        args.output.resolve().is_relative_to(source.resolve())
        for source in (args.base, args.runtime, args.qemu_source, args.qbridge_source)
    ):
        raise ValueError("Output must be outside the input trees")
    for name, expected in manifest["sha256"].items():
        if sha256(args.base / name) != expected.lower():
            raise ValueError(f"Base runtime file failed its SHA-256 check: {name}")
    for required in (
        args.runtime / "bin/qemu-system-x86_64.exe",
        args.runtime / "bin/libqbridge.dll",
        args.runtime / "bin/share/kvmvapic.bin",
        args.qemu_source / "hw/usb/dev-usbip.c",
        args.qbridge_source / "src/client.cpp",
    ):
        if not required.is_file():
            raise FileNotFoundError(required)

    args.output.mkdir(parents=True, exist_ok=False)
    bundle_name = f"reims-runtime-win-x64-{args.release_id}"
    source_name = f"reims-runtime-src-{args.release_id}.tar.gz"
    stage = args.output / bundle_name
    shutil.copytree(args.base, stage)
    shutil.copytree(args.runtime / "bin", stage / "qemu/bin", dirs_exist_ok=True)
    shutil.copytree(args.runtime / "share", stage / "qemu/share", dirs_exist_ok=True)

    project = Path(__file__).resolve().parents[1]
    for name, target in USB_PATCHES:
        source = project / "patches" / name
        shutil.copy2(source, stage / "patches" / name)
        manifest.setdefault("patches", []).append({"name": name, "target": target, "sha256": sha256(source)})

    source_path = args.output / source_name
    with tarfile.open(source_path, "w:gz", compresslevel=3) as bundle:
        add_sources(bundle, args.qemu_source, args.qbridge_source)
        for path in files_under(stage / "patches"):
            bundle.add(path, "patches/" + path.name, recursive=False)
        bundle.add(base_manifest, "base-runtime-manifest.json", recursive=False)
        bundle.add(Path(__file__), "package-qbridge-runtime.py", recursive=False)
        bundle.add(project / "scripts/build-qbridge-runtime.sh", "build-qbridge-runtime.sh", recursive=False)

    manifest.update(
        name=bundle_name,
        commit=args.release_id,
        channel="community",
        origin="third-party",
        license="See bundled and upstream component license notices",
        source_package=source_name,
        qbridge_commit=args.qbridge_commit,
        base_runtime=base_id,
        built_at=datetime.now(timezone.utc).isoformat(),
    )
    manifest.pop("symbols_package", None)
    paths = [path for path in files_under(stage) if path != stage / "manifest.json"]
    manifest["file_count"] = len(paths) + 1
    manifest["dll_count"] = sum(path.suffix.lower() == ".dll" for path in paths)
    manifest["sha256"] = {
        path.relative_to(stage).as_posix(): sha256(path)
        for path in paths
        if path.suffix.lower() in {".exe", ".dll"}
    }
    manifest["raw_bytes"] = sum(path.stat().st_size for path in paths)
    manifest_path = stage / "manifest.json"
    raw = json.dumps(manifest, ensure_ascii=False, indent=2) + "\n"
    manifest["raw_bytes"] += len(raw.encode("utf-8"))
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    archive = args.output / (bundle_name + ".zip")
    with zipfile.ZipFile(archive, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=3) as bundle:
        for path in files_under(stage):
            bundle.write(path, path.relative_to(args.output).as_posix())
    (args.output / "SHA256SUMS.txt").write_text(
        f"{sha256(archive)}  {archive.name}\n{sha256(source_path)}  {source_path.name}\n",
        encoding="utf-8",
    )
    print(archive)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--base", type=Path, required=True, help="Unchanged base runtime directory")
    parser.add_argument("--runtime", type=Path, required=True, help="Tested QEMU runtime with bin and share directories")
    parser.add_argument("--qemu-source", type=Path, required=True, help="Patched QEMU source checkout")
    parser.add_argument("--qbridge-source", type=Path, required=True, help="Patched QBridge source tree")
    parser.add_argument("--qbridge-commit", required=True, help="Upstream revision of the QBridge source tree")
    parser.add_argument("--release-id", required=True)
    parser.add_argument("--output", type=Path, required=True, help="New output directory under a Reims data root")
    package(parser.parse_args())


if __name__ == "__main__":
    main()
