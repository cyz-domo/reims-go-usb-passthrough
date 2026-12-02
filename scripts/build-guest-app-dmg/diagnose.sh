#!/bin/sh

# Emit every matching IOUSB device. The USB serial is used only inside the
# assistant to match an optional Xcode name to a device that is actually here.
usb_devices() {
    if ! tree=$(/usr/sbin/ioreg -p IOUSB -l -w0 2>/dev/null) || [ -z "$tree" ]; then
        printf 'unavailable\n'
        return
    fi
    printf '%s\n' "$tree" | LC_ALL=C /usr/bin/awk '
        function number(value, i, n) {
            sub(/^.*=[[:space:]]*/, "", value)
            sub(/[[:space:]]*$/, "", value)
            if (value ~ /^[0-9]+$/) return value + 0
            value = tolower(value)
            if (value !~ /^0x[0-9a-f]+$/) return -1
            n = 0
            for (i = 3; i <= length(value); i++) {
                n = n * 16 + index("0123456789abcdef", substr(value, i, 1)) - 1
            }
            return n
        }
        function collect(    kind) {
            if (!device || vendor != 1452) return
            if (product >= 4752 && product <= 4799) {
                if (name ~ /iphone/) kind = "iphone"
                else if (name ~ /ipad/) kind = "ipad"
                else if (name ~ /ipod/) kind = "ipod"
                else kind = "mobile"
            } else if (product >= 4736 && product <= 4739) {
                kind = "recovery"
            } else if (product == 4647) {
                kind = "dfu"
            }
            if (kind == "") return
            if (kind == "recovery" || kind == "dfu" || serial !~ /^[0-9a-f]+$/ ||
                (length(serial) != 24 && length(serial) != 40)) serial = "-"
            printf "%s\t%s\t%s\n", kind, serial, port
            found = 1
        }
        /^[[:space:]|+]*-o[[:space:]]/ {
            collect()
            inventory = 1
            device = ($0 ~ /<class (IOUSBHostDevice|IOUSBDevice)[,>]/)
            vendor = product = -1
            name = tolower($0)
            serial = ""
            port = "-"
            if (match(name, /@[0-9a-f]+[[:space:]]/)) port = substr(name, RSTART + 1, RLENGTH - 2)
            next
        }
        device && /"idVendor"[[:space:]]*=/ { vendor = number($0) }
        device && /"idProduct"[[:space:]]*=/ { product = number($0) }
        device && /"(USB Product Name|kUSBProductString)"[[:space:]]*=/ { name = name " " tolower($0) }
        device && /"USB Serial Number"[[:space:]]*=/ {
            serial = tolower($0)
            sub(/^.*=[[:space:]]*"/, "", serial)
            sub(/"[[:space:]]*$/, "", serial)
            gsub(/-/, "", serial)
        }
        END {
            collect()
            if (!found) print inventory ? "absent" : "unavailable"
        }'
}

usb_summary() {
    case "$(usb_devices)" in
        absent) printf '未发现直通到 macOS 的 Apple 移动设备\n' ;;
        unavailable|'') printf '暂时无法读取 macOS 的 USB 状态\n' ;;
        *) printf 'USB 已连接 · Apple 移动设备\n' ;;
    esac
}

case "${1:-}" in
    usb-devices) usb_devices; exit 0 ;;
    usb-summary) usb_summary; exit 0 ;;
    xcode-devices)
        developer=$(/usr/bin/xcode-select -p 2>/dev/null) || developer=
        if [ ! -x "$developer/usr/bin/xcdevice" ]; then
            developer=/Applications/Xcode.app/Contents/Developer
        fi
        [ -x "$developer/usr/bin/xcdevice" ] || exit 0
        export DEVELOPER_DIR="$developer"
        exec "$developer/usr/bin/xcdevice" list --timeout 1 2>/dev/null ;;
    iphone)
        usb_devices | /usr/bin/awk '$1 ~ /^(iphone|ipad|ipod|mobile)$/ { found = 1 } END { print found ? "yes" : "no" }'
        exit 0 ;;
    network) ;;
    *) usb_summary ;;
esac

default_if=$(/sbin/route -n get default 2>/dev/null | /usr/bin/awk '$1 == "interface:" {print $2; exit}')
if [ -n "$default_if" ]; then
    printf '默认网络接口 %s\n' "$default_if"
else
    printf '找不到 IPv4 默认路由，请检查虚拟机网络。\n'
fi

wifi=$(/usr/sbin/networksetup -listallhardwareports 2>/dev/null |
    /usr/bin/awk '/^Hardware Port: (Wi-Fi|AirPort)$/ {found=1; next} found && /^Device: / {print $2; exit}')
if [ -n "$wifi" ]; then
    printf '有线网络之外可使用 Wi-Fi 接口 %s。\n' "$wifi"
else
    printf 'macOS 没有检测到 Wi-Fi 网卡。\n'
fi

if /usr/bin/curl --proto '=https' -fsS -o /dev/null --connect-timeout 3 --max-time 5 https://www.apple.com/; then
    printf '可以访问 Apple 公共网站。\n'
else
    printf '连接 Apple 公共网站失败。\n'
fi

if /bin/launchctl print "gui/$(/usr/bin/id -u)/com.reimsgo.guest-tools" >/dev/null 2>&1; then
    printf '剪贴板和共享目录后台服务已加载。\n'
else
    printf '剪贴板和共享目录后台服务尚未加载。\n'
fi

printf '\nApple 原生 iPhone 镜像要求 iOS 18 或更新版本，以及支持该功能的 Mac 和 Wi-Fi、蓝牙。\n'

