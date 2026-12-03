# Reims-Go USB 直通

Reims-Go 的 Windows USB 直通插件和配套的 macOS「USB直通助手」。在现有 Reims macOS 虚拟机中连接或释放 iPhone，查看 USB 设备、型号和 iOS 版本。

创建虚拟机和安装 macOS 的步骤见 [Reims-Go 原项目](https://github.com/Nwflower/Reims-Go)。

## 日常连接

Windows 和这台虚拟机完成一次[首次安装](#1-在-windows-准备-usb-直通)后，每次接手机按这四步操作。

1. **在 Windows 电脑上插线**。用支持数据传输的 USB 线连接 iPhone，解锁手机。
2. **在 macOS 虚拟机里点连接**。打开「访达 → 应用程序 → USB直通助手」，点窗口上方的「连接 iPhone」。
3. **在虚拟机访达里确认**。看到助手的「已连接的 USB 设备」列出手机后，打开访达，在侧边栏的「位置」点 iPhone。出现配对提示时，按访达和手机的提示点「信任」。[Apple 的信任操作说明](https://support.apple.com/zh-cn/109054)
4. **用完交回 Windows**。点助手里的「释放 iPhone」，等手机从设备列表消失。

![在 USB直通助手上方连接或释放 iPhone，连接后下方显示设备列表](docs/images/assistant-controls.svg)

「检查 USB 与网络」用于查看状态。出现「Windows 未找到可连接的 iPhone」时，检查数据线和手机解锁状态，再点「连接 iPhone」。

## 下载与获取

| 组件 | 版本 | 获取方式和用途 |
| --- | --- | --- |
| Reims-Go Windows 客户端 | v0.2.12（验证版本） | [官方发布](https://github.com/Nwflower/Reims-Go/releases/tag/v0.2.12)，在 Windows 管理虚拟机 |
| Windows x64 USB 运行时 | `2df30ff-usb2` | [运行时构建工具和步骤](docs/build.md#构建-usb-运行时-2df30ff-usb2)，生成 `reims-runtime-win-x64-2df30ff-usb2.zip` 后从「内核」导入 |
| Windows USB 直通插件 | `0.1.0-beta.6` | [下载插件 ZIP](https://github.com/mango6i/reims-go-usb-passthrough/releases/download/usb-plugin-v0.1.0-beta.6/reimscommunity.usb-passthrough-0.1.0-beta.6.zip) · [SHA-256](https://github.com/mango6i/reims-go-usb-passthrough/releases/download/usb-plugin-v0.1.0-beta.6/SHA256SUMS.txt)，从「插件」导入 |
| macOS USB直通助手 | `1.6` | [下载助手 DMG](https://github.com/mango6i/reims-go-usb-passthrough/releases/download/v1.6/Reims-USB-Passthrough-Assistant-1.6.dmg) · [SHA-256](https://github.com/mango6i/reims-go-usb-passthrough/releases/download/v1.6/SHA256SUMS.txt)，在 macOS 虚拟机内安装 |
| USB/IP 导出端和 Windows 过滤器 | 配置时准备 | [导出端构建和签名驱动获取](docs/build.md#首次配置一键连接)，用于将选定的物理 USB 设备交给运行时 |

`2df30ff-usb2` 由本项目基于官方 `2df30ff` 重编，加入 QBridge 的 `usb-ip` 支持，并保留 WHPX 和 Reims vGPU。此版本修复 USB 断开时的请求清理及重枚举时的描述符刷新。QBridge 整库的再分发许可待确认，包含该库的运行时 ZIP 由使用者通过本仓库提供的脚本和补丁在本地构建。

[下载项目源码和构建工具](https://github.com/mango6i/reims-go-usb-passthrough/archive/refs/heads/main.zip)

## 1. 在 Windows 准备 USB 直通

1. 准备 Windows x64、Reims-Go v0.2.11 或兼容版本，以及上表的 `2df30ff-usb2` 运行时包。原版稳定运行时 `2df30ff` 缺少 `usb-ip`。
2. 正常关闭现有虚拟机，在「内核 → 导入运行时包」导入 ZIP，然后选择「使用」，确认当前运行时为 `2df30ff-usb2`。若虚拟机处于挂起状态，先用创建该状态的运行时恢复，再关机。需要回退时，从「内核」切回原运行时后启动同一台虚拟机。
3. 打开 Reims-Go 的「插件 → 导入插件」，选择 Release 中的 ZIP。启用插件时，Reims-Go 会列出原生程序的 SHA-256 和启动本地控制器所需的权限。
4. 首次使用时，按[一键连接配置说明](docs/build.md#首次配置一键连接)为这台虚拟机准备 USB/IP 导出端和已签名的 libusb-win32 驱动。以管理员身份运行 Reims-Go 并启动同一台虚拟机。

从 `2df30ff-usb1` 更新时，还需在 Windows 刷新[现有虚拟机的控制器脚本](docs/build.md#更新已有的-usb-直通配置)，以便设备在原物理端口重新枚举后自动重新捕获。

![带箭头的 Reims-Go 插件导入示意图](docs/images/import-plugin.svg)

## 2. 在虚拟机连接、释放和检查更新

1. 在 macOS 虚拟机内打开 `Reims-USB-Passthrough-Assistant-1.6.dmg`，将「USB直通助手」拖到「应用程序」。
2. 如果虚拟机桌面还没有 `ReimsShare`，在 Windows 的 Reims-Go 启用「Guest Tools 传输服务」，并为这台虚拟机启用「共享文件夹」。再从虚拟机菜单选择「挂载 Guest Tools」，回到助手点击「安装或修复 Guest Tools」。看到 `ReimsShare` 后，按[日常连接](#日常连接)操作。
3. 打开助手时会检查一次更新，也可点击右下角「检查更新」。新版 DMG 校验后保存到虚拟机桌面，打开 DMG 即可更新应用。
4. 勾选右上角的「登录时自动启动」，下次登录虚拟机时会打开助手。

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

`2df30ff-usb2` 已通过运行时导入、WHPX 启动和模拟 USB 测试，覆盖控制传输、批量传输、零长度包、STALL、取消请求、复位及重新枚举。Windows 控制器在模拟环境中通过了同一物理端口的普通、Recovery 和 DFU 模式切换检查。新运行时上的访达、Xcode、Recovery/DFU、IPSW 刷机、备份恢复和 LLDB 调试仍待实机验收。

## 常见连接问题

- **当前 QEMU 缺少 `usb-ip`**。正常关机，在「内核」选用带 QBridge 的运行时，再启动同一台虚拟机。运行中的虚拟机仍使用启动时的运行时。
- **Windows 插件面板显示 `127.0.0.1:3240` 尚未监听**。按需导出模式只在接入手机时打开该端口。等待客体助手显示控制器就绪，再点「连接 iPhone」。
- **Windows 未检测到 iPhone**。用支持数据传输的 USB 线连接并解锁，确认 Windows 设备管理器能检测到 iPhone，再在助手中连接。
- **直通控制器尚未就绪**。用助手的「打开共享目录」确认 `ReimsShare` 可用，再检查 Windows 的插件和这台虚拟机的首次配置。详见[排查步骤](docs/build.md#直通控制器尚未就绪)。
- **助手列出手机，访达侧边栏找不到**。在虚拟机内用「访达 → 显示 → 显示边栏」打开边栏，展开「位置」，按提示完成信任。 [Apple 的设备识别说明](https://support.apple.com/zh-cn/108392)

## iPhone 镜像

当前版本暂不支持 Apple 原生 iPhone 镜像。Apple 要求两端开启 Wi-Fi 和蓝牙、使用同一个启用了双重认证的 Apple 账户，并满足设备要求。[Apple 支持](https://support.apple.com/zh-cn/120421)

## 源码与许可

[构建和配置说明](docs/build.md) · [Apache-2.0 许可证](LICENSE) · [依赖与上游来源](NOTICE.md)
