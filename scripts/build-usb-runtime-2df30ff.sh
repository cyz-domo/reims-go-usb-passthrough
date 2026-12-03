#!/usr/bin/env bash
# Build an importable USB runtime from the official 2df30ff release in MSYS2 CLANG64.
set -euo pipefail

usage() {
    echo "Usage: $0 OFFICIAL_SOURCE_TAR_ZST OFFICIAL_RUNTIME_DIRECTORY QBRIDGE_CHECKOUT NEW_BUILD_DIRECTORY" >&2
    exit 2
}

[[ ${MSYSTEM:-} == CLANG64 && $# == 4 ]] || usage
project=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
source_archive=$(realpath "$1")
base=$(realpath "$2")
bridge=$(realpath "$3")
work=$(realpath -m "$4")
base_id=2df30ff
runtime_id=2df30ff-usb2
qbridge_commit=42cf5d4d34372b82d3856b9e5c51c01bb80fe97c
qemu_commit=e6d7cb7422cd85b5afcec1cf7206d37a638f7f39
source_sha=078809ae654acfa8de55744edfb197402ce73c896d053fa534bd6ea212bcb90f
rust_toolchain=nightly-2026-11-03-x86_64-pc-windows-gnullvm
windows=$(cygpath -u "${SYSTEMROOT:-${WINDIR:-C:/Windows}}")

[[ -f "$source_archive" && -f "$base/manifest.json" ]] || usage
if [[ "$work" =~ [[:space:]] ]]; then
    echo 'Use a build directory without spaces, as required by QEMU configure.' >&2
    exit 2
fi
if [[ $(sha256sum -- "$source_archive" | cut -d ' ' -f 1) != "$source_sha" ]]; then
    echo 'The source archive does not match the official 2df30ff SHA-256.' >&2
    exit 2
fi
if [[ $(git -C "$bridge" rev-parse HEAD) != "$qbridge_commit" ]]; then
    echo "QBridge checkout must be at $qbridge_commit." >&2
    exit 2
fi
rustup run "$rust_toolchain" rustc --version
python - "$(cygpath -m "$base/manifest.json")" "$base_id" "$qemu_commit" <<'PY'
import json
from pathlib import Path
import sys

manifest = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8-sig"))
if (manifest.get("commit"), manifest.get("vendor_qemu_commit")) != tuple(sys.argv[2:]):
    sys.exit("Use the unmodified official 2df30ff Windows x64 runtime directory.")
PY

# All extraction, patches, compilation and packaging stay inside this directory.
mkdir -- "$work"
mkdir -- "$work/src" "$work/qbridge-source" "$work/qemu-build" "$work/overlay"
"$windows/System32/tar.exe" -xf "$(cygpath -m "$source_archive")" -C "$(cygpath -m "$work/src")"
release_source="$work/src/reims-runtime-src-$base_id"
reims="$release_source/reims-vgpu-2df30ffe"
qemu="$reims/vendor/qemu"
qbridge="$work/qbridge-source"
bridge_prefix="$work/qbridge-prefix"
meson_patch="$qbridge/qemu/patches/0001-hw-usb-build-usb-ip-when-qbridge-is-installed.patch"

git -C "$bridge" archive "$qbridge_commit" | tar -xf - -C "$qbridge"
git -c core.autocrlf=false -C "$qbridge" apply "$project/patches/qbridge-windows-transport.patch"
git -c core.autocrlf=false -C "$qemu" apply "$meson_patch" "$project/patches/qemu-xhci-segmented-transfer-ring.patch"
cp -- "$qbridge/qemu/hw/usb/dev-usbip.c" "$qemu/hw/usb/dev-usbip.c"

# Use the version of Metal2Vulkan bundled in the verified Reims source archive.
sed -i -E 's!^(metal2vulkan(-runtime)?) = \{ git = "https://github.com/reims-go/metal2vulkan", rev = "19090d5f2e60185359200046e0b72e96ce60099a" \}$!\1 = { path = "../metal2vulkan-19090d5/crates/\1" }!' "$reims/Cargo.toml"
grep -Fqx 'metal2vulkan = { path = "../metal2vulkan-19090d5/crates/metal2vulkan" }' "$reims/Cargo.toml"
grep -Fqx 'metal2vulkan-runtime = { path = "../metal2vulkan-19090d5/crates/metal2vulkan-runtime" }' "$reims/Cargo.toml"

cmake -S "$qbridge" -B "$work/qbridge-build" -G Ninja \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$(cygpath -m "$bridge_prefix")" \
    -DCMAKE_C_COMPILER=clang -DCMAKE_CXX_COMPILER=clang++ -DCMAKE_INSTALL_LIBDIR=lib \
    -DQBRIDGE_BUILD_SHARED=ON -DQBRIDGE_BUILD_CLI=OFF
cmake --build "$work/qbridge-build" --parallel 3
cp -- /clang64/bin/libc++.dll "$work/qbridge-build/"
ctest --test-dir "$work/qbridge-build" --output-on-failure
cmake --install "$work/qbridge-build"

export CARGO_BUILD_JOBS="${CARGO_BUILD_JOBS:-3}"
export CARGO_TARGET_DIR="$(cygpath -m "$work/rust-target")"
(cd -- "$reims" && rustup run "$rust_toolchain" cargo xtask dist --platform vulkan)

dist="$work/rust-target/dist-vulkan"
export PKG_CONFIG_PATH="$(cygpath -m "$dist/lib/pkgconfig");$(cygpath -m "$bridge_prefix/lib/pkgconfig")"
pkgconf --exists reims-vgpu qbridge
(
    cd -- "$work/qemu-build"
    "$qemu/configure" --target-list=x86_64-softmmu --enable-whpx --enable-reims-vgpu \
        --disable-sdl --enable-gtk --enable-slirp --enable-libusb --disable-guest-agent \
        --disable-docs --disable-tests --disable-werror --bindir=bin
)
ninja -C "$work/qemu-build" -j 3 qemu-system-x86_64.exe

overlay="$work/overlay"
mkdir -- "$overlay/bin" "$overlay/licenses"
cp -- "$work/qemu-build/qemu-system-x86_64.exe" "$bridge_prefix/bin/libqbridge.dll" \
    "$dist/bin/reims-vgpu-compile.exe" /clang64/bin/libfdt-1.dll "$overlay/bin/"
cp -- /clang64/share/licenses/dtc/GPL "$overlay/licenses/MSYS2-dtc-GPL.txt"
pacman -Q mingw-w64-clang-x86_64-dtc > "$overlay/licenses/MSYS2-dtc-package.txt"

# Confirm that the official runtime plus the overlay can start outside CLANG64.
# Do this before publishing any local output package.
probe_bin="$work/probe-bin"
cp -a -- "$base/qemu/bin" "$probe_bin"
cp -- "$overlay/bin/"* "$probe_bin/"
packed_qemu="$probe_bin/qemu-system-x86_64.exe"
for device in usb-ip reims-graphics-pci; do
    output=$(PATH="$windows/System32:$windows" "$packed_qemu" -device "$device,help")
    grep -Fq "$device options:" <<<"$output"
done
output=$(PATH="$windows/System32:$windows" "$packed_qemu" -accel help)
grep -Eq '^whpx[[:space:]]*$' <<<"$output"

python "$project/scripts/package-qbridge-runtime.py" \
    --base "$base" --runtime "$overlay" --qemu-source "$qemu" --qbridge-source "$qbridge" \
    --qbridge-commit "$qbridge_commit" --reims-release-source "$release_source" \
    --release-id "$runtime_id" --output "$work/dist"
