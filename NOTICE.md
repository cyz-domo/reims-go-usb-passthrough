# 上游来源

本项目的插件、客体脚本和构建辅助代码以仓库内的 Apache-2.0 许可证分发。Reims-Go 的相关源文件保留其上游版权与许可。第三方补丁对应组件的许可证见各上游仓库。

- [Reims-Go](https://github.com/Nwflower/Reims-Go) 提供 Windows 启动器、插件 SDK、插件包加载与 Guest Tools。源码构建基线为 `fe139def0c84146e88537341b7b5943ad96e04cd`。
- [Reims vGPU](https://github.com/reims-go/reims-vgpu) 提供 macOS 虚拟机运行时和图形支持。本地 USB 运行时 `2df30ff-usb2` 的[官方构建基线](https://github.com/reims-go/reims-vgpu/releases/tag/runtime-2df30ff)为 `2df30ffea95510a7f4c775967941979e2b49ef64`。旧实验构建基线为 `3731afd9b13416a24f74ec27a90b3913aef2dcc0`。
- [QBridge](https://github.com/maasir554/qbridge) 提供 QEMU 的 USB/IP 后端。源码基线为 `42cf5d4d34372b82d3856b9e5c51c01bb80fe97c`。适配器声明 MIT，整库的再分发许可待确认。
- [usbipd-win](https://github.com/dorssel/usbipd-win) 提供 Windows 导出端。导出端补丁基于 `26ee9494d1d356e5f602dc4f0ddcbbcf7b1463b8`，参考上游 [#1548](https://github.com/dorssel/usbipd-win/pull/1548)。
- [libusb-win32 1.4.0.2](https://github.com/mcuee/libusb-win32/releases/tag/release_1.4.0.2) 提供独立下载的已签名 Windows 过滤器。

GitHub Releases 提供本项目插件 ZIP 和客体助手 DMG。USB 运行时由仓库内的[脚本和补丁](docs/build.md#构建-usb-运行时-2df30ff-usb2)在本地生成。Windows 原厂驱动和 macOS/iOS 安装映像由各自上游分发。
