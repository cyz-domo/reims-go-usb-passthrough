# 构建与配置

这里提供 Reims-Go 插件、客体助手和配套补丁。源码可以叠加到固定版本的 Reims-Go 构建 ZIP。使用物理 USB 还需要带 QBridge 的 Reims vGPU 运行时、USB/IP 导出端和官方签名过滤器。

## 首次配置一键连接

1. 正常关闭现有虚拟机，在 Windows 的 Reims-Go 用「内核 → 导入运行时包」选择 [`reims-runtime-win-x64-2df30ff-usb2.zip`](#构建-usb-运行时-2df30ff-usb2)，然后点「使用」，确认当前运行时为 `2df30ff-usb2`。需要核实时，用该运行时的 QEMU 执行 `qemu-system-x86_64.exe -device usb-ip,help`。
2. 在 Reims-Go 的「插件 → 导入插件」选择 [Windows 插件 `0.1.0-beta.6` ZIP](https://github.com/mango6i/reims-go-usb-passthrough/releases/tag/usb-plugin-v0.1.0-beta.6)，确认 SHA-256 并启用「USB 直通」。
3. 安装官方 [usbipd-win](https://github.com/dorssel/usbipd-win/releases)，保留 Windows 的 USB 设备枚举组件。关闭正在使用手机的 Windows 管理程序，确保 USB/IP 服务和 3240 端口没有别的导出会话。获取[配套导出端](#构建-usbip-导出端)及 [libusb-win32 1.4.0.2 官方签名包](https://github.com/mcuee/libusb-win32/releases/tag/release_1.4.0.2)。解压 libusb-win32，使用包含 `libusb0.inf`、`libusb0.cat` 和 `amd64/libusb0.sys` 的 `bin` 目录。
4. 从本仓库源码目录打开 PowerShell 7，按自己的 Reims-Go 数据目录、虚拟机名和文件路径填写下列参数。若导出端使用独立的 .NET 运行时目录，增加 `-DotNetRoot`，指向含 `shared` 目录的 .NET 根目录。

```powershell
./scripts/windows-usb/Set-ReimsIPhoneUsbProfile.ps1 `
  -DataRoot 'D:\Reims-GoData' `
  -VMName 'macos-tahoe' `
  -Exporter 'D:\reims-usb\Usbipd\bin\x64\Release\net11.0\usbipd.exe' `
  -SignedDriverDirectory 'D:\reims-usb\libusb-win32-bin-1.4.0.2\bin'
```

此步骤在 Reims-Go 的插件数据目录保存该虚拟机的配置。用管理员权限运行 Reims-Go 后启动虚拟机，插件会准备控制器。连接时 Windows 会临时为这台手机加载过滤器。点击「释放 iPhone」后，控制器清理该会话的 USB 路由、过滤器和导出端，并恢复此前运行的 Apple Mobile Device Service。

### 更新已有的 USB 直通配置

1. 在客体助手中释放 iPhone，正常关闭原虚拟机。
2. 导入并选用 `2df30ff-usb2`，保留之前的运行时供回退。
3. 使用本仓库新版 `scripts/windows-usb/` 中的配置脚本，填写首次配置时相同的虚拟机名、导出端和签名驱动路径。重新运行脚本会更新插件使用的控制器。用管理员权限启动 Reims-Go，再启动原虚拟机。

控制器限定在首次捕获的物理 USB 端口内重连，并识别该端口的常见 Apple Recovery 和 DFU 产品 ID。测试模式切换时，保持手机接在原端口。已通过模拟切换测试，Recovery、DFU 与完整恢复仍待真机验证。

### 首次打开 macOS 助手

1. 在 macOS 虚拟机中打开 `Reims-USB-Passthrough-Assistant-1.6.dmg`，将「USB直通助手」拖到「应用程序」。已有旧款「Reims Guest Assistant」时，退出旧助手再打开新名称的应用。
2. 如果虚拟机桌面还没有 `ReimsShare`，在 Reims-Go 的「插件」页启用「Guest Tools 传输服务」，在这台虚拟机的设置里启用「共享文件夹」，再选择「挂载 Guest Tools」。看到 `REIMSTOOLS` 工具盘后，在助手点「安装或修复 Guest Tools」。
3. 点助手里的「打开共享目录」，确认能打开 `ReimsShare`。窗口提示「可在此连接插到 Windows 主机的 iPhone」后，就可以按[日常连接步骤](../README.md#日常连接)接手机。

### 直通控制器尚未就绪

- 确认当前的虚拟机就是配置脚本使用的 VM，ReimsShare 能打开并读写，插件已启用。
- 检查运行时是否能报告 `usb-ip`，确认启动 Reims-Go 的进程具有 Windows 管理员权限。相关控制器日志位于 Reims-Go 数据目录中的 `plugins/logs/reimscommunity.usb-passthrough.log`。
- 已启动的虚拟机可以在管理员 PowerShell 中运行一次以下命令。用真实的 Reims-Go 数据目录和实际的 EXE 路径替换示例。

```powershell
$env:REIMS_GO_DATA_ROOT = 'D:\Reims-GoData'
& 'D:\Reims-Go\reims-go.exe' plugin run reimscommunity.usb-passthrough guest-start vm=macos-tahoe
```

- 在客体窗口状态显示就绪后点「连接 iPhone」。已有安装可按[更新步骤](#更新已有的-usb-直通配置)刷新控制器脚本。

### 卸载

在助手内释放 iPhone，停止该虚拟机，再从 Reims-Go 的「插件」页移除 USB 直通插件。若要一并清除该插件的每台 VM 配置，使用 Reims-Go 的 `plugin remove --purge` 选项。在 macOS 中可将「USB直通助手」从「应用程序」移到废纸篓。

## 构建 Windows 插件 ZIP

需要 Go 1.26、Node.js、PowerShell 7 和一个支持 `plugin pack` 的 Reims-Go EXE。在这个独立仓库的根目录执行：

```powershell
$source = (Get-Location).Path
git clone https://github.com/Nwflower/Reims-Go.git reims-go-build
git -C reims-go-build checkout --detach fe139def0c84146e88537341b7b5943ad96e04cd

$base = (Resolve-Path reims-go-build).Path
New-Item -ItemType Directory -Path "$base/plugins" -Force | Out-Null
Copy-Item -LiteralPath "$source/plugins/usb-passthrough" -Destination "$base/plugins" -Recurse
Copy-Item -LiteralPath "$source/internal/qmp/usbip.go" -Destination "$base/internal/qmp"
Copy-Item -LiteralPath "$source/scripts/build-usb-plugin.ps1" -Destination "$base/scripts"

New-Item -ItemType Directory -Path "$source/dist" -Force | Out-Null
& "$base/scripts/build-usb-plugin.ps1" -ReimsGoExe 'D:\Reims-Go\reims-go.exe' `
  -OutputPath "$source/dist/reimscommunity.usb-passthrough-0.1.0-beta.6.zip"
```

使用 `reims-go.exe plugin doctor <ZIP路径>` 扫描生成的 ZIP。插件依赖 Reims-Go 上游 SDK 及 QMP 客户端。

## 构建 macOS 助手 DMG

在 macOS 中准备一个目录，放入 Reims-Go 的 `guest-tools.sh` 和 `Install-Reims-Tools.command`，以及此仓库的 `LICENSE`（保存为 `LICENSE.txt`）。工具脚本可以从本机的 `REIMSTOOLS` 卷复制。也可把本仓库的 `internal/guesttools/image.go` 和 `scripts/build-guest-tools-dmg` 复制到前述 Reims-Go 构建基线的对应位置，使用 `go run ./scripts/build-guest-tools-dmg -dmg-tool <libdmg-hfsplus路径>` 生成通用脚本卷。构建助手只读取这三份通用文件。

```sh
sh scripts/build-guest-app-dmg/build.sh /path/to/guest-tools-inputs \
  "$HOME/Desktop/Reims-USB-Passthrough-Assistant-1.6.dmg"
```

构建使用 macOS 自带的 AppleScript 编译器、`sips`、`iconutil`、`codesign` 和 `hdiutil`。本次发布包使用临时签名。公开发行者可以按 Apple 的 Developer ID 和公证流程签名。[Apple 公证文档](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)

## 构建 USB/IP 导出端

使用 Windows x64，安装 [usbipd-win 源码所要求的 .NET SDK](https://github.com/dorssel/usbipd-win/blob/26ee9494d1d356e5f602dc4f0ddcbbcf7b1463b8/global.json)。从本仓库根目录执行：

```powershell
$source = (Get-Location).Path
git clone https://github.com/dorssel/usbipd-win.git usbipd-reims
git -C usbipd-reims checkout --detach 26ee9494d1d356e5f602dc4f0ddcbbcf7b1463b8
git -C usbipd-reims apply --check "$source/patches/usbipd-win-transport.patch"
git -C usbipd-reims apply "$source/patches/usbipd-win-transport.patch"

Push-Location usbipd-reims
try {
    dotnet build Usbipd/Usbipd.csproj -c Release -p:Platform=x64 `
      -p:PublishAot=false -p:SelfContained=false
} finally { Pop-Location }
```

将配置脚本的 `-Exporter` 指向构建输出的 `Usbipd/bin/x64/Release/net11.0/usbipd.exe`，保留同目录依赖。控制器只临时使用微软签名的原始 libusb-win32 包。

## 构建 USB 运行时 2df30ff-usb2

`2df30ff-usb2` 是本项目基于官方 Windows x64 运行时 `2df30ff` 编译的 USB 版。默认运行时 `2df30ff` 用作构建输入，生成的运行时使用独立的版本号和挂起兼容标识。构建脚本只向新工作目录写入文件，可以用已安装的 `2df30ff` 目录作为只读输入。

| 组件 | 固定提交或校验值 |
| --- | --- |
| Reims vGPU | `2df30ffea95510a7f4c775967941979e2b49ef64` |
| Reims QEMU | `e6d7cb7422cd85b5afcec1cf7206d37a638f7f39` |
| Metal2Vulkan | `19090d5f2e60185359200046e0b72e96ce60099a` |
| QBridge | `42cf5d4d34372b82d3856b9e5c51c01bb80fe97c` |
| 官方源码归档 SHA-256 | `078809ae654acfa8de55744edfb197402ce73c896d053fa534bd6ea212bcb90f` |

1. 从[官方运行时发布页](https://github.com/reims-go/reims-vgpu/releases/tag/runtime-2df30ff)下载 `reims-runtime-src-2df30ff.tar.zst`。Windows 端已有官方 `2df30ff` 时，找到 Reims-Go 数据目录中的 `runtimes/2df30ff`。也可从同一发布页下载并解压 `reims-runtime-win-x64-2df30ff.tar.zst`，使用包含 `manifest.json` 的目录。
2. 在 Windows x64 的 MSYS2 CLANG64 中准备 Git、Rustup 及 Reims vGPU 官方构建依赖。Rust 使用 `nightly-2026-11-03-x86_64-pc-windows-gnullvm`。MSYS2 工具链还需要用于设备树的 `mingw-w64-clang-x86_64-dtc`。使用不含空格的新工作目录。可参照上游源码归档中的 `README.md` 和 `MSYS2-PACKAGES.txt`。[上游 Windows 构建文档](https://github.com/reims-go/reims-vgpu/blob/2df30ffea95510a7f4c775967941979e2b49ef64/scripts/install-ctl.sh)
3. 在本仓库源码目录打开 CLANG64，运行以下命令。把示例中的归档、Reims-Go 数据目录和新工作目录替换成实际路径。

```bash
rustup toolchain install nightly-2026-11-03-x86_64-pc-windows-gnullvm --profile minimal
git clone https://github.com/maasir554/qbridge.git /d/reims-build/qbridge
git -C /d/reims-build/qbridge checkout --detach 42cf5d4d34372b82d3856b9e5c51c01bb80fe97c

bash scripts/build-usb-runtime-2df30ff.sh \
  /d/reims-build/reims-runtime-src-2df30ff.tar.zst \
  /d/Reims-GoData/runtimes/2df30ff \
  /d/reims-build/qbridge \
  /d/reims-build/2df30ff-usb2
```

脚本校验官方源码、检查基础运行时及 QBridge 的版本，运行 QBridge 测试，编译带 WHPX 和 Reims vGPU 的原生 QEMU，并检查打包输入中的 `usb-ip`、`reims-graphics-pci` 和 WHPX。成功后在工作目录的 `dist` 生成以下文件。

| 文件 | 用途 |
| --- | --- |
| `reims-runtime-win-x64-2df30ff-usb2.zip` | 在 Reims-Go 的「内核 → 导入运行时包」中选择，确认当前运行时变为 `2df30ff-usb2` |
| `reims-runtime-src-2df30ff-usb2.tar.gz` | 保存本地构建对应的源码和补丁 |
| `SHA256SUMS.txt` | 校验上述两个包 |

回退时先在助手中释放 iPhone，再正常关闭将要切换的虚拟机，在「内核」选回 `2df30ff` 或之前用过的运行时。曾挂起的虚拟机要用创建挂起状态的运行时恢复，然后关机切换。

QBridge 的 QEMU 适配器声明 MIT，整库的再分发许可待确认。仓库公开的是本项目的脚本和补丁，运行时 ZIP 及对应源码由脚本在本地生成。[第三方来源](../NOTICE.md)

### 构建 USB 运行时 2df30ff-usb1

旧发布页曾指向 `2df30ff-usb1`。新安装请使用[当前构建步骤](#构建-usb-运行时-2df30ff-usb2)。已有 `2df30ff-usb1` 可保留用于回退。

## 构建带 QBridge 的运行时

以下是旧版 `3731afd` 实验运行时的构建步骤。在 Windows 的 MSYS2 CLANG64 终端中准备已初始化子模块的 [Reims vGPU](https://github.com/steelbrain/reims-vgpu) 工作副本和 [QBridge](https://github.com/maasir554/qbridge) 工作副本。实测基线如下：

| 组件 | 提交 |
| --- | --- |
| Reims vGPU | `3731afd9b13416a24f74ec27a90b3913aef2dcc0` |
| Reims 的 QEMU 子模块 | `4571bc5fecb039e8cfd6837e077810fbe074e11b` |
| QBridge | `42cf5d4d34372b82d3856b9e5c51c01bb80fe97c` |

按上游 Reims vGPU 的 Windows 构建要求准备 CLANG64 工具链，然后运行：

```sh
bash scripts/build-qbridge-runtime.sh /path/to/reims-vgpu /path/to/qbridge /path/to/new-build-directory
```

脚本会编译 QBridge 和原生 QEMU，并检查 `usb-ip` 与 `reims-graphics-pci`。输出含 `data/reims-ctl/qemu/current` 和构建来源记录。用 [打包脚本](../scripts/package-qbridge-runtime.py) 将此 QEMU 与对应的官方 Reims 基线运行时目录组合。向 `--runtime` 传入含 `bin` 和 `share` 的构建目录，向 `--qbridge-source` 传入构建保留的 `qbridge-source`。`--qemu-source` 使用对应提交的独立源码副本，并在该副本中应用实际使用的运行时补丁。源码副本还需要包含构建所用的 `hw/usb/dev-usbip.c`，可从构建保留的 `qbridge-source/qemu/hw/usb/dev-usbip.c` 复制。用 `python scripts/package-qbridge-runtime.py --help` 查看全部输入。Reims-Go 的「内核 → 导入运行时包」可导入生成的 ZIP。公开分发运行时应随包提供对应完整源码和上游许可。

## 发布 Windows 插件

[Windows 插件构建工作流](../.github/workflows/usb-plugin.yml)固定了上面的 Reims-Go 源码提交和打包所用 CLI 的 SHA-256。工作流运行 Go 测试，以 Reims-Go CLI 打包并进行静态检查，生成 Windows 插件 ZIP、SHA-256 校验文件和扫描报告。

在 Actions 手动运行工作流可下载构建产物。在 `main` 上勾选「Publish the Windows prerelease from main」，或推送与插件清单版本一致的 `usb-plugin-v<版本>` 标签，即可由工作流发布 GitHub 预发布。上架时使用预发布里的 ZIP 文件名和 SHA-256，在 [Reims-Go 插件市场](https://github.com/reims-go/plugins)登记。

## 发布助手更新

以助手版本建立正式 Release。应用从此仓库的 `releases/latest` 读取以 `v1.6` 一类格式标识的最新正式版。助手 DMG 需命名为 `Reims-USB-Passthrough-Assistant-<版本>.dmg`，作为 Release 附件上传。预发布、草稿和版本较旧的包不会触发更新。GitHub 提供的附件 SHA-256 和文件大小用于下载校验。[GitHub Release API](https://docs.github.com/en/rest/releases/releases#get-the-latest-release)
