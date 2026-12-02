#!/usr/bin/env bash
# Build a local experimental runtime from a Reims checkout and a QBridge checkout.
set -euo pipefail

if [[ ${MSYSTEM:-} != CLANG64 || $# != 3 ]]; then
    echo "Usage in MSYS2 CLANG64: $0 REIMS_CHECKOUT QBRIDGE_CHECKOUT NEW_BUILD_DIRECTORY" >&2
    exit 2
fi

reims=$(realpath "$1")
bridge=$(realpath "$2")
lab=$(realpath -m "$3")
patches=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../patches" && pwd -P)
qemu="$reims/vendor/qemu"
bridge_revision=42cf5d4d34372b82d3856b9e5c51c01bb80fe97c
meson_patch_path=qemu/patches/0001-hw-usb-build-usb-ip-when-qbridge-is-installed.patch
pkgconf_patch="$patches/reims-vgpu-win32-qbridge-pkgconf.patch"
ring_patch="$patches/qemu-xhci-segmented-transfer-ring.patch"
adapter="$qemu/hw/usb/dev-usbip.c"

qemu_root=$(git -C "$qemu" rev-parse --show-toplevel)
if [[ $(realpath "$(cygpath -u "$qemu_root")") != "$qemu" ||
      ! -f "$reims/scripts/install-ctl.sh" || -e "$adapter" ]]; then
    echo 'Use a Reims checkout with its QEMU submodule initialized and an unstaged QBridge adapter.' >&2
    exit 2
fi

if [[ $(git -C "$bridge" rev-parse HEAD) != "$bridge_revision" ]]; then
    echo "QBridge checkout must be at $bridge_revision." >&2
    exit 2
fi
mkdir -- "$lab"
bridge_source="$lab/qbridge-source"
mkdir -- "$bridge_source"
git -C "$bridge" archive "$bridge_revision" | tar -xf - -C "$bridge_source"
git -C "$bridge_source" init --quiet
git -c core.autocrlf=false -C "$bridge_source" apply --check "$patches/qbridge-windows-transport.patch"
git -c core.autocrlf=false -C "$bridge_source" apply "$patches/qbridge-windows-transport.patch"

meson_patch="$lab/qbridge-meson.patch"
cp "$bridge_source/$meson_patch_path" "$meson_patch"
git -c core.autocrlf=false -C "$qemu" apply --check "$meson_patch"
prefix="$lab/qbridge"
cmake -S "$bridge_source" -B "$lab/qbridge-build" -G Ninja \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$(cygpath -m "$prefix")" \
    -DCMAKE_C_COMPILER=clang -DCMAKE_CXX_COMPILER=clang++ -DCMAKE_INSTALL_LIBDIR=lib \
    -DQBRIDGE_BUILD_SHARED=ON -DQBRIDGE_BUILD_CLI=OFF
cmake --build "$lab/qbridge-build"
cp /clang64/bin/libc++.dll "$lab/qbridge-build/"
ctest --test-dir "$lab/qbridge-build" --output-on-failure
cmake --install "$lab/qbridge-build"

applied=0
staged=0
applied_pkgconf=0
applied_ring=0
lock="$qemu/.reims-qbridge-build.lock"
mkdir "$lock"
rollback() {
    local status=$?
    if (( applied_ring )); then
        git -c core.autocrlf=false -C "$qemu" apply --reverse "$ring_patch" || status=1
    fi
    if (( applied )); then
        git -c core.autocrlf=false -C "$qemu" apply --reverse "$meson_patch" || status=1
    fi
    if (( staged )); then
        rm -f -- "$adapter" || status=1
    fi
    if (( applied_pkgconf )); then
        git -c core.autocrlf=false -C "$reims" apply --reverse "$pkgconf_patch" || status=1
    fi
    rmdir "$lock" || status=1
    exit "$status"
}
trap rollback EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
[[ ! -e "$adapter" ]]
if ! git -c core.autocrlf=false -C "$reims" apply --reverse --check "$pkgconf_patch" 2>/dev/null; then
    git -c core.autocrlf=false -C "$reims" apply --check "$pkgconf_patch"
    git -c core.autocrlf=false -C "$reims" apply "$pkgconf_patch"
    applied_pkgconf=1
fi
staged=1
cp "$bridge_source/qemu/hw/usb/dev-usbip.c" "$adapter"
git -c core.autocrlf=false -C "$qemu" apply "$meson_patch"
applied=1
if ! git -c core.autocrlf=false -C "$qemu" apply --reverse --check "$ring_patch" 2>/dev/null; then
    git -c core.autocrlf=false -C "$qemu" apply "$ring_patch"
    applied_ring=1
fi

export XDG_DATA_HOME="$(cygpath -m "$lab/data")"
export XDG_CACHE_HOME="$(cygpath -m "$lab/cache")"
export XDG_CONFIG_HOME="$(cygpath -m "$lab/config")"
export CARGO_HOME="${CARGO_HOME:-$(cygpath -m "$lab/cargo-cache")}"
export CARGO_INSTALL_ROOT="$(cygpath -m "$lab/cargo-install")"
export RUSTUP_HOME="${RUSTUP_HOME:-$(cygpath -m "$lab/rustup")}"
export CARGO_TARGET_DIR="$(cygpath -m "$lab/target")"
bridge_pkgconf=$(cygpath -m "$prefix/lib/pkgconfig")
export PKG_CONFIG_PATH="$bridge_pkgconf${PKG_CONFIG_PATH:+;$PKG_CONFIG_PATH}"
export PATH="$prefix/bin:$PATH"
export REIMS_INSTALL_SKIP_HOST_CHECKS=1
(cd "$reims" && bash scripts/install-ctl.sh --yes)

bin="$lab/data/reims-ctl/qemu/current/bin"
cp "$prefix/bin/"*qbridge.dll "$bin/"
[[ -f "$bin/libc++.dll" ]] || cp /clang64/bin/libc++.dll "$bin/"
# The native Windows build can search for ROMs in a share directory next to the executable.
if [[ ! -f "$bin/share/kvmvapic.bin" ]]; then
    [[ -f "$bin/../share/kvmvapic.bin" ]] || {
        echo 'The QEMU installation is missing its firmware directory.' >&2
        exit 1
    }
    mkdir -p -- "$bin/share"
    cp -a -- "$bin/../share/." "$bin/share/"
fi
"$bin/qemu-system-x86_64.exe" -device usb-ip,help
"$bin/qemu-system-x86_64.exe" -device reims-graphics-pci,help
{
    printf 'reims-vgpu %s\n' "$(git -C "$reims" rev-parse HEAD)"
    printf 'vendor/qemu %s\n' "$(git -C "$qemu" rev-parse HEAD)"
    printf 'qbridge %s\n' "$bridge_revision"
    (cd "$patches" && sha256sum qbridge-windows-transport.patch reims-vgpu-win32-qbridge-pkgconf.patch \
        qemu-xhci-segmented-transfer-ring.patch)
    (cd "$lab" && sha256sum qbridge-meson.patch)
} > "$lab/usb-build-source.txt"
echo "Experimental build: $(cygpath -m "$bin")"
