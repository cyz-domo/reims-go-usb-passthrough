# Reims-Go USB 直通

以下用已验证的 Windows Reims-Go v0.2.12 举例。打开「插件 → 导入插件」，选择 `0.1.0-beta.6` ZIP，核对 SHA-256 后启用。面板出现在「插件 → 已安装」底部。[下载与导入示意图](../../README.md#1-在-windows-准备-usb-直通)

## 连接和释放

### 从 macOS 客体助手连接 iPhone

首次配置这台虚拟机后，用管理员权限打开 Reims-Go 并启动虚拟机。以后插上并解锁手机，在 macOS「USB直通助手」点「连接 iPhone」。用完点「释放 iPhone」。遇到控制器尚未就绪，先点「打开共享目录」确认 `ReimsShare` 正常。[首次配置与排查](../../docs/build.md#首次配置一键连接)

### 从 Reims-Go 面板连接共享设备

1. 使用带 QBridge `usb-ip` 的 Reims vGPU 运行时启动原有的 macOS 虚拟机。
2. 在面板选择虚拟机，填写已配置的本地 USB/IP 导出端端口并刷新。设备列表显示已共享的物理端口和 VID:PID。
3. 选择设备并点「连接」。QEMU 确认虚拟 USB 控制器挂接后，在 macOS「系统信息 → USB」或访达检查客体识别。
4. 点「释放」将路由从当前虚拟机移除。若启用了「启动时自动连接」，可用「取消自动连接」清除该偏好。

「启动时自动连接」按所选虚拟机保存导出端口、物理 USB 端口和厂商 ID。用户下次从 Reims-Go 图形界面启动该虚拟机时，插件会重新查询导出端，再接入仍共享的匹配设备。切换 PID 时能否自动重连取决于导出端物理拓扑策略和 QEMU 运行时。

### 导出端与运行时

插件连接本机的 USB/IP 导出端和选定的虚拟机。手动面板只会列出已经由导出端共享的设备。通过客体助手操作时，导出端从点击连接开始工作，释放后将设备交回 Windows。

剪贴板和共享目录通过 Reims-Go 的 Guest Tools 提供。新内核的访达备份、Xcode 调试、Recovery、DFU、Restore 和完整 IPSW 刷机仍待真机测试。[已实测范围](../../README.md#已实测范围)

## 构建

在兼容的 Reims-Go 源码上构建。需要 Go 1.26、Node.js、PowerShell 7，以及支持 `plugin pack` 的 Reims-Go。[完整构建步骤和校验命令](../../docs/build.md#构建-windows-插件-zip)

## 移除

先在面板释放活跃设备并取消自动连接，再在 Reims-Go 禁用或移除插件。插件偏好存在 Reims-Go 的插件私有数据目录内。
