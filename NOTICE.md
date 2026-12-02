# 上游来源

本项目的插件、客体脚本和构建辅助代码以仓库内的 Apache-2.0 许可证分发。Reims-Go 的相关源文件保留其上游版权与许可。第三方补丁对应组件的许可证见各上游仓库。

- [Reims-Go](https://github.com/Nwflower/Reims-Go) 提供 Windows 启动器、插件 SDK、插件包加载与 Guest Tools。源码构建基线为 `fe139def0c84146e88537341b7b5943ad96e04cd`。
- [Reims vGPU](https://github.com/steelbrain/reims-vgpu) 提供 macOS 虚拟机运行时和图形支持。实验运行时基线为 `3731afd9b13416a24f74ec27a90b3913aef2dcc0`。
- [QBridge](https://github.com/maasir554/qbridge) 提供 QEMU 的 USB/IP 后端。源码基线为 `42cf5d4d34372b82d3856b9e5c51c01bb80fe97c`。
- [usbipd-win](https://github.com/dorssel/usbipd-win) 提供 Windows 导出端。导出端补丁基于 `26ee9494d1d356e5f602dc4f0ddcbbcf7b1463b8`，参考上游 [#1548](https://github.com/dorssel/usbipd-win/pull/1548)。
- [libusb-win32 1.4.0.2](https://github.com/mcuee/libusb-win32/releases/tag/release_1.4.0.2) 提供独立下载的已签名 Windows 过滤器。

发布 ZIP 和 DMG 包含本项目插件与客体助手。QEMU 运行时、Windows 原厂驱动和 macOS/iOS 安装映像按各自上游分发。项目维护主页为 [mango6i](https://github.com/mango6i)。

macOS 应用图标取自维护者为本项目指定的 [GitHub 头像](https://avatars.githubusercontent.com/u/38930215?v=4)。
