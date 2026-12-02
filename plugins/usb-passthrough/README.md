# Reims-Go USB 直通

在 Windows 版 Reims-Go v0.2.10-bridge-test.10、v0.2.10 或 v0.2.11 及兼容版本中，打开「插件 → 导入插件」，选择插件 ZIP，按界面提示启用。ZIP 包含原生 Sidecar，启用时 Reims-Go 会显示其哈希和权限。面板出现在「插件 → 已安装」的面板区域。

## 连接和释放

### 从 macOS 客体助手连接 iPhone

在 Windows 安装匹配的 USB/IP 导出端和已签名的 libusb-win32 1.4.0.2。用 PowerShell 7 运行 [Set-ReimsIPhoneUsbProfile.ps1](../../scripts/windows-usb/Set-ReimsIPhoneUsbProfile.ps1)，为指定虚拟机配置导出端和驱动目录。

```powershell
./scripts/windows-usb/Set-ReimsIPhoneUsbProfile.ps1 -DataRoot 'D:\Reims' -VMName 'macos-tahoe' -Exporter 'D:\reims-usb\usbipd.exe' -SignedDriverDirectory 'D:\libusb-win32\bin'
```

在 Reims-Go 导入并启用插件，确认启动本地 USB 控制器的权限。以管理员权限运行 Reims-Go 并启动配置的虚拟机。运行中的虚拟机可用 `reims-go plugin run reimscommunity.usb-passthrough guest-start vm=macos-tahoe` 初始化。以后在客体助手点「连接 iPhone」或「释放 iPhone」。Windows 只在连接后临时绑定选定手机，释放后可在同一助手窗口再次连接。

### 从 Reims-Go 面板连接共享设备

1. 使用带 QBridge `usb-ip` 的 Reims vGPU 运行时启动原有的 macOS 虚拟机。
2. 在面板选择虚拟机，填写已配置的本地 USB/IP 导出端端口并刷新。设备列表显示已共享的物理端口和 VID:PID。
3. 选择设备并点「连接」。QEMU 确认虚拟 USB 控制器挂接后，在 macOS「系统信息 → USB」或访达检查客体识别。
4. 点「释放」将路由从当前虚拟机移除。若启用了「启动时自动连接」，可用「取消自动连接」清除该偏好。

「启动时自动连接」按所选虚拟机保存导出端口、物理 USB 端口和厂商 ID。用户下次从 Reims-Go 图形界面启动该虚拟机时，插件会重新查询导出端，再接入仍共享的匹配设备。切换 PID 时能否自动重连取决于导出端物理拓扑策略和 QEMU 运行时。

### 导出端与运行时

插件只连接本机回环上的 USB/IP 导出端和所选虚拟机的 QMP 套接字。请用已配置的本地导出端共享要使用的设备。导入插件无需管理员权限。USB 捕获由导出端持有，按端口提供给虚拟机，释放后再恢复给 Windows。已知旧版 VBoxUSB 实现的配置描述符容量有限。涉及恢复模式切换和刷机的测试，应使用已签名且经验证的配套驱动和带拓扑匹配的导出端。

当前为测试版。设备共享、QEMU 挂接、macOS 识别、访达通信与实际恢复是不同的检查点。访达备份、Xcode、Recovery、DFU、Restore 和 IPSW 刷机需要用连接的设备逐项验证。剪贴板和共享目录通过 Reims-Go 自带的 Guest Tools 提供。

## 构建

在 Reims-Go 源码根目录运行。需要 Node.js、Go 1.26 和可执行 `plugin pack` 的 Reims-Go。

```powershell
pwsh -File scripts/build-usb-plugin.ps1 -ReimsGoExe C:\path\reims-go.exe -OutputPath .\Reims-USB-Passthrough.zip
```

插件 ZIP 由 Reims-Go 生成并附带 `SHA256SUMS`。包内只有插件面板、Sidecar 和许可证。QEMU、导出端和 Windows USB 驱动分别编译和部署。

## 移除

先在面板释放活跃设备并取消自动连接，再在 Reims-Go 禁用或移除插件。插件偏好存在 Reims-Go 的插件私有数据目录内。
