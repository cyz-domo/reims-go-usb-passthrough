#!/bin/sh
# SPDX-License-Identifier: Apache-2.0
set -eu

resources=$(CDPATH='' cd "$(dirname "$0")" && pwd -P)
share="$HOME/Desktop/ReimsShare"
state_file="$share/Reims-iPhone-USB-session.txt"
request_file="$share/Reims-iPhone-USB-request.txt"

read_session() {
    [ -f "$state_file" ] || return 1
    bytes=$(/usr/bin/stat -f '%z' "$state_file" 2>/dev/null) || return 1
    [ "$bytes" -le 96 ] || return 1
    IFS=' ' read -r protocol nonce phase updated extra < "$state_file" || return 1
    [ "$protocol" = v1 ] && [ -z "$extra" ] && [ "${#nonce}" -eq 32 ] || return 1
    case "$nonce" in *[!0-9a-f]*) return 1 ;; esac
    case "$updated" in ''|*[!0-9]*) return 1 ;; esac
    [ "${#updated}" -le 10 ] || return 1
    now=$(/bin/date +%s)
    [ "$updated" -ge "$((now - 40))" ] && [ "$updated" -le "$((now + 40))" ] || return 1
    case "$phase" in
        ready|connecting|connected|waiting|no-phone|busy|permission|unsupported|rollback|error) return 0 ;;
        *) return 1 ;;
    esac
}

case "${1:-}" in
    status)
        if ! read_session; then
            printf '此虚拟机的 Reims USB 直通控制器尚未就绪\nnone\n'
        else
            case "$phase" in
                ready) printf '可在此连接插到 Windows 主机的 iPhone\nready\n' ;;
                connecting) printf 'Windows 正在把手机接入当前虚拟机\nactive\n' ;;
                connected) printf 'Windows 直通会话运行中\nactive\n' ;;
                waiting) printf '等待手机重新枚举或插回原 USB 端口\nactive\n' ;;
                no-phone) printf 'Windows 未找到可连接的 iPhone。请检查数据线和手机解锁状态\nready\n' ;;
                busy) printf 'Windows 的 USB 直通正在被占用。释放原有连接后可重试\nready\n' ;;
                permission) printf 'Reims-Go 需要 Windows 管理员权限以临时接管物理 USB\nnone\n' ;;
                unsupported) printf '当前 Reims QEMU 运行时缺少 USB/IP 支持\nnone\n' ;;
                rollback) printf 'Windows 未能完整恢复上次 USB 会话，请检查宿主日志\nnone\n' ;;
                error) printf 'Windows 未能接入手机，请检查 Reims USB 插件状态后重试\nready\n' ;;
            esac
        fi
        /bin/sh "$resources/diagnose.sh" usb-devices
        ;;
    connect|release)
        if ! read_session; then
            printf 'Reims USB 直通控制器尚未就绪。请检查此虚拟机的 USB 直通插件。\n'
            exit 1
        fi
        case "$phase" in
            permission) printf 'Reims-Go 需要 Windows 管理员权限。\n'; exit 1 ;;
            unsupported) printf '当前 Reims QEMU 运行时缺少 USB/IP 支持。\n'; exit 1 ;;
            rollback) printf 'Windows 未能恢复上次 USB 会话，请检查宿主日志。\n'; exit 1 ;;
        esac
        rid=$(/usr/bin/uuidgen)
        rid=$(printf '%s' "$rid" | /usr/bin/tr -d '-' | /usr/bin/tr 'A-F' 'a-f')
        if ! printf 'v1 %s %s %s\n' "$nonce" "$rid" "$1" > "$request_file"; then
            printf '写入共享目录失败。请检查 ReimsShare 后重试。\n'
            exit 1
        fi
        if [ "$1" = connect ]; then
            printf '已发送连接请求。\n'
        else
            printf '已发送释放请求。\n'
        fi
        ;;
    *) exit 2 ;;
esac
