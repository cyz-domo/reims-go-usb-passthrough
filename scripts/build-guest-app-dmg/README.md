# USB直通助手

在 macOS 虚拟机中打开 `Reims-USB-Passthrough-Assistant-1.6.dmg`，将「USB直通助手」拖到「应用程序」。窗口底部的蓝色「作者主页」打开 GitHub。点击「检查更新」会查找新版 Release，将验过 SHA-256 的 DMG 保存到虚拟机桌面。

初次安装 Guest Tools 前，先用 Reims-Go 为这台虚拟机挂载 `REIMSTOOLS`。应用使用该虚拟机的连接配置，DMG 内只包含通用文件。物理 USB 由 Windows 宿主和 Reims 运行时接管。应用读取 macOS 已枚举的设备。

## 连接实体 iPhone

配置并启用 [Reims-Go USB 直通插件](../../plugins/usb-passthrough/README.md) 后，虚拟机启动时 Reims-Go 会准备 USB 控制器。把 iPhone 插到 Windows 主机后，在 USB直通助手点击「连接 iPhone」。用完点击「释放 iPhone」，Windows 会恢复该手机的原驱动配置和 Apple Mobile Device Service。再次连接时直接在助手中操作。

「已连接的 USB 设备」会随 macOS 的 USB 设备树更新。有可用的 Xcode 设备信息时显示设备名称、型号和系统版本，否则显示 USB 设备类型和虚拟端口。窗口标题旁显示当前安装的助手版本。

Windows 会话需要 PowerShell 7、带 `usb-ip` 的 Reims QEMU、usbipd-win 的 `state` 命令、应用了 [导出端补丁](../../patches/usbipd-win-transport.patch) 的导出端，以及 [libusb-win32 1.4.0.2 的签名二进制包](https://github.com/mcuee/libusb-win32/releases/tag/release_1.4.0.2)。驱动目录指向包含 `libusb0.inf`、`libusb0.cat` 和 `amd64/libusb0.sys` 的 `bin` 目录。开始时接入一台正常开机的 Apple 移动设备并关闭 Windows 上的手机管理程序。


## 从源码构建

在 macOS 中挂载使用 `scripts/build-guest-tools-dmg` 生成的通用 Guest Tools 镜像，再运行以下命令。第一个参数指向含 `guest-tools.sh`、`Install-Reims-Tools.command` 和 `LICENSE.txt` 的挂载卷。

```sh
sh scripts/build-guest-app-dmg/build.sh /Volumes/REIMS-GUEST "$HOME/Desktop/Reims-USB-Passthrough-Assistant-1.6.dmg"
```

构建过程会校验应用签名和 DMG 校验和。本地构建使用临时签名。面向公众分发时，发行方可按 Apple 的 Developer ID 签名和公证流程处理。[Apple 公证文档](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)
