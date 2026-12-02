#!/bin/sh
# SPDX-License-Identifier: Apache-2.0
set -eu

repository='mango6i/reims-go-usb-passthrough'
desktop="$HOME/Desktop"
max_asset_bytes=104857600

fail() {
    printf '%s\n' "$1"
    exit 1
}

fetch() {
    /usr/bin/curl --silent --show-error --fail --location --max-redirs 4 \
        --proto '=https' --proto-redir '=https' --connect-timeout 8 "$@"
}

download_asset() {
    for attempt in 1 2 3; do
        if fetch --max-time 1800 --speed-limit 16 --speed-time 90 \
            --max-filesize "$3" --continue-at - --output "$1" "$2"; then
            return 0
        else
            curl_status=$?
        fi
        # Retry a full download if the server rejects resuming. Local write
        # errors and files above the size limit cannot be fixed by retrying.
        case "$curl_status" in
            23|63) return "$curl_status" ;;
            33|36) /bin/rm -f "$1" ;;
        esac
        if [ "$attempt" -lt 3 ]; then /bin/sleep 2; fi
    done
    return "$curl_status"
}

# Resolve strictly versioned, published assistant assets from this GitHub
# repository. The panel never uses a URL as a shell command or install action.
release_plan() {
    /usr/bin/osascript -l JavaScript -e '
ObjC.import("Foundation");

function parseVersion(value, prefix) {
    const versionPattern = prefix
        ? /^v([0-9]{1,4})\.([0-9]{1,4})(?:\.([0-9]{1,4}))?$/
        : /^([0-9]{1,4})\.([0-9]{1,4})(?:\.([0-9]{1,4}))?$/;
    const match = versionPattern.exec(value);
    if (!match) throw Error("invalid version");
    return [Number(match[1]), Number(match[2]), Number(match[3] || 0)];
}

function planRelease(release, installed, repository, maxBytes) {
    if (release.draft || release.prerelease) throw Error("unpublished release");
    const current = parseVersion(installed, false);
    const ordered = parseVersion(release.tag_name, true);
    const difference = ordered.findIndex((value, index) => value !== current[index]);
    if (difference < 0 || ordered[difference] < current[difference]) return "current";

    const version = release.tag_name.slice(1);
    const file = "Reims-USB-Passthrough-Assistant-" + version + ".dmg";
    const url = "https://github.com/" + repository + "/releases/download/" + release.tag_name + "/" + file;
    const assets = (release.assets || []).filter(a => a.name === file && a.state === "uploaded");
    if (assets.length !== 1) throw Error("missing update package");
    const asset = assets[0];
    if (asset.browser_download_url !== url ||
        !Number.isSafeInteger(asset.size) || asset.size <= 0 || asset.size > maxBytes ||
        !/^sha256:[a-f0-9]{64}$/.test(asset.digest || "")) {
        throw Error("invalid update package metadata");
    }
    return ["download", version, file, asset.digest.slice(7), asset.size].join(" ");
}

function run(argv) {
    const data = $.NSFileHandle.fileHandleWithStandardInput.readDataToEndOfFile;
    const text = ObjC.unwrap($.NSString.alloc.initWithDataEncoding(data, $.NSUTF8StringEncoding));
    return planRelease(JSON.parse(text), argv[0], argv[1], Number(argv[2]));
}
' "$1" "$repository" "$max_asset_bytes"
}

[ "$#" -eq 1 ] || fail '无法读取当前助手版本。'
[ -d "$desktop" ] || fail '无法找到虚拟机桌面。'
release_json=$(fetch --max-time 20 --max-filesize 1048576 \
    -H 'Accept: application/vnd.github+json' -H 'X-GitHub-Api-Version: 2026-03-10' \
    -A 'Reims-USB-Passthrough-Assistant' "https://api.github.com/repos/$repository/releases/latest" 2>/dev/null) ||
    fail '暂时无法读取 GitHub Releases。'
plan=$(printf '%s' "$release_json" | release_plan "$1" 2>/dev/null) ||
    fail 'GitHub Release 的版本或校验信息不完整。'
[ "$plan" != 'current' ] || { printf '当前已是最新版本 v%s。\n' "$1"; exit 0; }

# Only the parser above produces this compact record of restricted fields.
read -r action version filename digest size <<EOF
$plan
EOF
[ "$action" = 'download' ] || fail '更新包信息无效。'

valid_file() {
    [ -f "$1" ] && [ ! -L "$1" ] &&
        [ "$(/usr/bin/stat -f '%z' "$1")" = "$size" ] &&
        [ "$(/usr/bin/shasum -a 256 "$1" | /usr/bin/awk '{print $1}')" = "$digest" ]
}

saved() {
    printf 'v%s 已保存到桌面\n%s\n' "$version" "$target"
}

target="$desktop/$filename"
if [ -e "$target" ] || [ -L "$target" ]; then
    if valid_file "$target"; then saved; exit 0; fi
    target="$desktop/${filename%.dmg}-$(printf '%.8s' "$digest").dmg"
    if [ -e "$target" ] || [ -L "$target" ]; then
        if valid_file "$target"; then saved; exit 0; fi
        fail '桌面上已有同名文件。'
    fi
fi

stage=$(/usr/bin/mktemp -d "$desktop/.reims-update.XXXXXXXX") ||
    fail '无法在桌面创建下载文件。'
trap '/bin/rm -f "$stage/assistant.dmg"; /bin/rmdir "$stage"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

download_asset "$stage/assistant.dmg" \
    "https://github.com/$repository/releases/download/v$version/$filename" "$size" 2>/dev/null ||
    fail '从 GitHub 下载更新失败。'
valid_file "$stage/assistant.dmg" || fail '更新包 SHA-256 或文件大小校验失败。'

# Foundation creates an exact hard link on the Desktop volume, preserving any
# existing file even if another download finishes concurrently.
if ! /usr/bin/osascript -l JavaScript -e '
ObjC.import("Foundation");
function run(args) {
    if (!$.NSFileManager.defaultManager.linkItemAtPathToPathError(args[0], args[1], null)) {
        throw Error("could not save update");
    }
}
' "$stage/assistant.dmg" "$target" >/dev/null 2>&1; then
    valid_file "$target" || fail '无法将已校验的更新包保存到桌面。'
fi
saved
