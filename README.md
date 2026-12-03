# Reims-Go USB 直通

Reims-Go 的 Windows USB 直通插件和配套的 macOS「USB直通助手」。在现有 Reims macOS 虚拟机中连接或释放 iPhone，查看 USB 设备、型号和 iOS 版本。

创建虚拟机和安装 macOS 的步骤见 [Reims-Go 原项目](https://github.com/Nwflower/Reims-Go)。

## 下载

| 文件 | 用途 |
| --- | --- |
| `reimscommunity.usb-passthrough-0.1.0-beta.6.zip` | 在 Windows 的 Reims-Go 中导入 |
| `Reims-USB-Passthrough-Assistant-1.6.dmg` | 在 macOS 虚拟机中安装 USB直通助手 |
| `SHA256SUMS.txt` | 校验下载包 |

[下载 Windows 插件](https://github.com/mango6i/reims-go-usb-passthrough/releases/tag/usb-plugin-v0.1.0-beta.6) · [下载 macOS USB直通助手 v1.6](https://github.com/mango6i/reims-go-usb-passthrough/releases/tag/v1.6)

## 1. 在 Windows 准备 USB 直通

1. 准备 Windows x64、Reims-Go v0.2.11 或兼容版本，以及含 QBridge `usb-ip` 的 Reims vGPU 运行时。用 `qemu-system-x86_64.exe -device usb-ip,help` 检查运行时。
2. 打开 Reims-Go 的「插件 → 导入插件」，选择 Release 中的 ZIP。启用插件时，Reims-Go 会列出原生程序的 SHA-256 和启动本地控制器所需的权限。
3. 首次配置跟随[运行时和导出端配置](docs/build.md#首次配置一键连接)为这台虚拟机准备 USB/IP 导出端和已签名的 libusb-win32 驱动。以管理员身份运行 Reims-Go 并启动这台虚拟机。

![带箭头的 Reims-Go 插件导入示意图](docs/images/import-plugin.svg)

## 2. 在虚拟机连接、释放和检查更新

1. 在 macOS 中打开 DMG，将「USB直通助手」拖到「应用程序」。首次使用剪贴板互通、共享目录或防休眠时，先在 Reims-Go 为该虚拟机启用 Guest Tools 和共享目录，再点助手里的「安装或修复 Guest Tools」。
2. 把一台 iPhone 用数据线接到 Windows 主机并解锁。当助手提示可连接时，点击「连接 iPhone」。出现信任提示时，在手机上确认。普通模式的手机会出现在「已连接的 USB 设备」，名称和系统版本需要 macOS 或 Xcode 能读取的配对信息。
3. 用完点击「释放 iPhone」，等设备从列表消失。Windows 随后可接管它。
4. 打开助手时会检查一次更新，也可点击右下角「检查更新」。下载中断会自动重试。新版 DMG 经文件大小与 SHA-256 校验后保存到 macOS 虚拟机的桌面。首次保存时，macOS 可能会请求桌面访问权限。打开下载的 DMG 即可更新应用。
5. 勾选右上角的「登录时自动启动」，下次登录虚拟机的 macOS 时会打开助手。取消勾选可关闭。

![带箭头的虚拟机连接和检查更新示意图](docs/images/assistant-controls.svg)

## 3. 在 Xcode 查看真机

在虚拟机打开 Xcode 的 **Window → Devices and Simulators → Devices**，选中 iPhone。开始开发调试时，按 Xcode 提示打开手机的开发者模式，并为项目选择自己的签名团队。

![带箭头的 Xcode 真机查看示意图](docs/images/xcode-device.svg)

## 已实测范围

以下为此前在 Windows 的 Reims/WHPX 搭配带 QBridge 的运行时，在 macOS 虚拟机内连接普通模式 iPhone 的真机测试记录。

| 机型 | iOS | 已验证 |
| --- | --- | --- |
| iPhone XR | 15.1（19B74） | 客体助手列出手机，爱思助手读取设备信息 |
| iPhone X | 16.6（20G75） | 接入、释放和重连，访达和爱思助手识别，Xcode 26.5 报告设备可用 |
| iPhone 14 Pro Max | 27.0.1 | 客体助手列出手机，访达显示设备管理页面 |

访达备份与恢复、完整 IPSW 恢复、Recovery/DFU 自动重连、签名安装和 LLDB 调试待实机验收。

若 Windows 插件面板报告本地 `127.0.0.1:3240` 尚未监听，等待虚拟机内的助手准备好，再点「连接 iPhone」。按需导出模式只在接入手机时打开该端口。若一直显示「直通控制器尚未就绪」，查看[排查步骤](docs/build.md#直通控制器尚未就绪)。

## iPhone 镜像

当前版本暂不支持 Apple 原生 iPhone 镜像。Apple 要求两端开启 Wi-Fi 和蓝牙、使用同一个启用了双重认证的 Apple 账户，并满足设备要求。[Apple 支持](https://support.apple.com/zh-cn/120421)

## 源码与许可

[构建和配置说明](docs/build.md) · [Apache-2.0 许可证](LICENSE) · [依赖与上游来源](NOTICE.md)
