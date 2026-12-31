# NFS: The Run — macOS Apple Silicon 原生移植版

将 Xbox 360 版《Need for Speed: The Run / 极品飞车：亡命狂飙》（繁体中文，Title ID `4541094A`，Media ID `1EB89FE2`，版本 `0.0.0.6`）**静态重编译为 macOS arm64 原生可执行文件**，不使用 CPU 模拟器。PowerPC 代码通过 [ReXGlue 0.13.1](https://github.com/rexglue/rexglue-sdk) 预先翻译为 C++ 并编译为本机代码，图形通过 [XeniOS](https://github.com/xenios-jp/XeniOS) 的 Metal 后端直连 GPU，音频使用 macOS RemoteIO。

> **本仓库不包含任何游戏文件**：没有 ISO、XISO、XEX、音频、贴图或已编译的游戏二进制。仅包含构建配方、驱动桥接、补丁与打包脚本。你需要自己拥有合法游戏副本，并按下述步骤生成镜像与编译。

## 当前状态

| 项目 | 状态 |
| --- | --- |
| 平台 | macOS 14+，Apple Silicon (arm64) |
| 语言 / 存档 | 繁体中文（`--kernel.user_language=8`）；原生存档与 macXenos 互通 |
| 启动 / 流程 | 片头、Autolog 自动通过、主菜单、开场过场与 QTE、废旧场地追逐、旧金山选车与比赛均可用 |
| 帧率 | 稳定 30 FPS，为游戏自身帧率锁（Xbox 360 原版与 macXenos 同样为 30 FPS） |
| 音频 | RemoteIO 32 ms ring buffer + 定时 pumping，无破音、无音画不同步 |
| 垂直同步 | 开启（`metal_allow_tearing=false`） |
| 画质 | 原生 1280×720 渲染 + MetalFX 空间超分至窗口尺寸（2560×1440）+ FXAA 3.11 extreme + 16x 各向异性过滤 + 自适应锐化 |
| 调试 HUD | F6 切换游戏内调试信息；Fn+Shift+F9（或 Shift+F9）开关系统 Metal 性能 HUD，默认开启 |
| 应用名称 / 图标 | 极品飞车16：亡命狂飙(繁体中文版)，窗口标题同步；图标由官方封面自制，见 `mac-app/AppIcon.icns` |
| 图形后端 | XeniOS 2.4.11（`3542f0304`）Metal 后端，含 canonical EDRAM 与立方体贴图绑定修复，车辆漆面反射与模拟器一致 |

## 目录布局约定

脚本默认使用如下相对布局，仓库放在项目目录下的 `port/`，游戏 ISO 放在其上一级：

```
<your-project>/
├── nfsrun_zh.iso          # 自备：由 GOD 转出的 XISO，7.4 GB
└── port/                  # 本仓库
    ├── run_native_zh.sh
    ├── package_dmg.sh
    ├── stage.py
    └── ...
```

`disc-manifest.json` 固定了四个 XEX 的 SHA-256 哈希，`stage.py` 会先校验镜像再提取：

| 文件 | SHA-256 |
| --- | --- |
| `default.xex` | `a3322b07fd4d322a2db322b38c12e9320fb05178d65df575016ac0b52f7e10ad` |
| `nfs.splash.xex` | `4b80b68789f4fb50800b81881acd5ff7473cc4f2ab3ac700b6ee452d20a12a92` |
| `nfs.main.xex` | `f690e9ee1b26e56fa91dd90142c2a7e805a23af6105f0271c426a4838cdfbc5b` |
| `engine.buildinfo.xex` | `fe6fd28ac2d6047c02aff5765e8d491355820905a7ebd8bccbf410ed751d096e` |

## 环境准备

- Apple Silicon Mac，macOS 14.0 或更高
- Xcode 命令行工具（`xcode-select --install`）与 Python 3
- [ReXGlue 0.13.1](https://github.com/rexglue/rexglue-sdk/releases/tag/v0.13.1) macOS arm64 SDK（含 `bin/rexglue`、`lib/cmake/rexglue`）及其 v0.13.1 源码
- [XeniOS](https://github.com/xenios-jp/XeniOS) 源码与 macOS arm64 Ninja Release 构建树（关闭 LTO）
- 自备的合法游戏镜像：GOD 容器（`0A710954DFDE4C325CF9` + `Data0000`–`Data0046`）需先转换为 XISO `nfsrun_zh.iso`

以下所有命令均在 `port/` 目录执行；生成物全部落在 `local/`，已被 `.gitignore` 忽略。

## 编译步骤

### 1. 校验镜像并生成静态重编译输入

```sh
python3 stage.py ../nfsrun_zh.iso
cd local && "$REXGLUE_SDK/bin/rexglue" codegen nfsrun_manifest.toml && cd ..
```

`stage.py` 校验四个 XEX 哈希，将它们与 `nfsrun_manifest.toml`、CMake 文件、模板和 `game-fixes/` 一起放到 `local/`。codegen 生成重编译所需的 C++ 源码。

### 2. 编译 ReXGlue 0.13.1 运行时（macOS arm64）

官方 0.13.1 发布包自带的库与目标环境不完全匹配，需要从源码编译，并应用本仓库的 `runtime-patches/`：

```sh
git clone --branch v0.13.1 --recurse-submodules \
  https://github.com/rexglue/rexglue-sdk.git local/rexglue-source
for patch in runtime-patches/*.patch; do
  git -C local/rexglue-source apply "$PWD/$patch" || break
done
cmake -S local/rexglue-source -B local/rexglue-build -G Ninja \
  -DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_ARCHITECTURES=arm64 \
  -DREXGLUE_BUILD_TESTS=OFF -DREXGLUE_ENABLE_TRACY=OFF \
  -DCMAKE_INSTALL_PREFIX="$PWD/local/rexglue-sdk"
cmake --build local/rexglue-build --parallel 8
cmake --install local/rexglue-build
```

其中 `runtime-patches/0006-ios-gpu-timing.patch`、`0007-sdl-display-pixel-density.patch` 等也包含 macOS 所需的修复；`mac-app/remoteio_macos.mm` 提供 RemoteIO 音频后端。

### 3. 编译 XeniOS Metal 图形驱动

使用 XeniOS 2.4.11 对应提交 `3542f0304`（含 `[Metal] Bind cube textures as the shaders declare them` 反射修复），应用 `runtime-patches/0019-xenios-2411-local.patch`，按 XeniOS 自身方式构建 macOS arm64 Release（Ninja，关闭 LTO）。然后：

```sh
XENIOS_SOURCE=/path/to/XeniOS \
XENIOS_BUILD=/path/to/XeniOS/mac-release-build \
XENIOS_LIB_DIR=/path/to/XeniOS/mac-release-build/obj/macOS/Release \
XENIOS_NINJA_FILE=build-Release.ninja \
REXGLUE_SDK="$PWD/local/rexglue-sdk" \
REXGLUE_SOURCE="$PWD/local/rexglue-source" \
  sh metal-driver/build-mac-2411.sh
```

该脚本用 [metal-driver/shim](metal-driver/shim) 替身头文件重编 XeniOS 的 GPU 源文件，再与 `metal-driver/metal_driver.mm`、`imgui_overlay.mm` 链接成：

```
local/xenios-gpu/librexgpu-xenos-metal.dylib
```

### 4. 编译原生游戏可执行文件

```sh
cmake -S local -B local/build-mac -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_OSX_ARCHITECTURES=arm64 \
  -DREXGLUE_RECOMP_OPTIMIZATION=O2 \
  -Drexglue_DIR="$PWD/local/rexglue-sdk/lib/cmake/rexglue"
cmake --build local/build-mac --parallel 10
cp local/xenios-gpu/librexgpu-xenos-metal.dylib local/build-mac/
```

生成代码以 Clang `-O2` 编译（此前为 `-O1`）。比赛载入的瓶颈是游戏自身的解压与资源反序列化，而非光盘 I/O（7.95 GB ISO 从系统页缓存顺序读约 3 GB/s）；提高重编译优化级别可缩短载入中的 CPU 耗时，不改变画质与玩法，模拟器上同样较长的载入属于游戏原始节奏。

`local/build-mac/nfsrun` 即原生可执行文件；`libnfsrun_nfs_main.dylib`、`libnfsrun_nfs_splash.dylib`、`libnfsrun_engine_buildinfo.dylib` 与所有运行期 dylib 位于同目录，靠 `@executable_path` 解析，不依赖本机绝对路径。

## 运行

```sh
sh run_native_zh.sh
```

脚本默认参数：

- `--gpu.driver=metal --apu.driver=remoteio --apu.force_stereo=true`
- `--kernel.headless=true --kernel.user_language=8`
- `--hid.mnk_mode=true --hid.shared_pads=true --ui.bind.debug=F6`
- `REX_METAL_OPTIONS="--metal_presenter_use_metalfx=true --postprocess_antialiasing=fxaa --anisotropic_override=5"`

画质说明：XeniOS 2.4.11 的 canonical EDRAM Metal 后端不实现 `draw_resolution_scale`，3D 内部渲染固定为游戏原生 1280×720；MetalFX 空间超分将其放大到窗口尺寸，叠加 FXAA 3.11 标准档（preset 12）与 16x 各向异性过滤，不追加锐化或其他后处理，渲染参数与 XeniOS 模拟器逐项一致。设 `NFSRUN_METAL_OPTIONS=""` 可关闭超分与后处理，回到 720p 双线性输出。存档与着色器缓存位于 `local/mac-run/`，可复制到 macXenos 的存档目录互通进度。

系统 Metal 性能 HUD：启动脚本默认导出 `MTL_HUD_ENABLED=1` 开启 HUD，在游戏窗口按 **Fn+Shift+F9**（或 Shift+F9）即可开关；设 `NFSRUN_METAL_HUD=0` 可关闭，单独按 F9 是 macOS 多媒体键。注意 F6 是游戏自带的 Guest 调试叠加层，与系统 Metal HUD 不同。

## 画质与性能对照

同一场景、同一窗口尺寸（2560×1440）下与 XeniOS 2.4.11 模拟器逐项对照，使用系统 Metal HUD 取数：

| 项目 | XeniOS 模拟器 | 本原生版 |
| --- | --- | --- |
| 3D 渲染 / 超分 | 1280×720 → MetalFX Spatial 2560×1440 | 同左 |
| 抗锯齿 / 过滤 | FXAA 3.11 标准档（preset 12）/ 16x AF | 同左，无额外锐化 |
| Exposure / Scaling | 0.800 / Spatial | 0.800 / Spatial |
| GPU 耗时 | 20.88 ms | **12.60 ms** |
| 帧率 | 29.63 FPS | **30.00 FPS**（游戏自身 30fps 锁，帧间隔 33.33 ms） |
| HUD 文字锐度（拉普拉斯均值） | 9.92 | 9.71 |
| 车牌锐度 | 10.30 | 10.41 |
| 建筑细节锐度 | 11.74 | 11.69 |

三处局部锐度差异均在 2% 以内，HUD 文字、车牌与建筑细节与模拟器一致。此前版本曾默认附加 `fxaa_extreme`（preset 39）与 `metal_sharpness=0.35` 自适应锐化，导致文字与 3D 细边缘发虚；现已全部移除，驱动源码除 `0019` 补丁外与 XeniOS 2.4.11 一致，不追加自定义后处理（旧驱动备份保留在本地，不随仓库分发）。

与 Parallels Desktop 中运行的 PC 版对照：PC 版以 Frostbite 2 原生 2560×1600 高画质渲染并使用更高规格资产，HUD 文字、车牌与建筑窗框仍明显更锐。Xbox 360 版内部固定 1280×720，且 XeniOS canonical EDRAM Metal 后端硬编码 1×1、不支持 `draw_resolution_scale`，因此这一差距来自渲染源与资产规格，无法靠后处理参数追平。PC 版同样有 30fps 锁（v1.1 需关闭游戏内 V-Sync 才解锁至 60fps，过场与菜单仍锁 30fps）；用 Intel PresentMon 2.6.1 叠加层实测为 `30.1 fps / 33.3 ms`。两条路线定位互补：追求原生高分辨率选 PC 版 + 虚拟化，追求免 Windows / 免 EA app 的独立 arm64 应用与主机存档互通选本移植版。

> 对照截图涉及游戏画面，因版权原因不随本仓库分发。

## 打包成 .app 和 .dmg

完成编译且 `../nfsrun_zh.iso` 就位后：

```sh
sh package_dmg.sh
```

脚本会生成 `local/NFS_The_Run_macOS_arm64.dmg`（约 7.4 GB），内含：

- `NFS The Run.app`：自包含应用包
  - `Contents/MacOS/`：`launch.sh`、`nfsrun` 与全部运行期 dylib
  - `Contents/Resources/nfsrun_zh.iso`：游戏数据
  - `Contents/Resources/initial-save/`：当前存档模板
- `使用说明.txt`：运行方法、操作与 Gatekeeper 说明

应用图标 `mac-app/AppIcon.icns` 由游戏官方封面裁切生成，因版权原因不随本仓库分发；自行生成后放入该路径即可被打包脚本使用。

`launch.sh` 在首次启动时把存档从 bundle 复制到 `~/Library/Application Support/NFSTheRunNative/`，因此即使从只读 DMG 直接运行也能正常保存进度；把 `.app` 拖到「应用程序」后同样自包含可用。所有二进制做 ad-hoc 签名，未经 Apple 公证，首次打开若被 Gatekeeper 拦截，右键「打开」或执行：

```sh
xattr -dr com.apple.quarantine "/Volumes/NFS The Run (macOS arm64)/NFS The Run.app"
```

## 仓库结构

| 路径 | 用途 |
| --- | --- |
| `stage.py`, `disc-manifest.json`, `nfsrun_manifest.toml`, `templates/` | 镜像校验、提取与 ReXGlue codegen 输入 |
| `mac-app/` | macOS 宿主入口、输入脚本、RemoteIO 音频实现 |
| `metal-driver/` | XeniOS Metal 驱动桥接、替身头文件、重编与链接脚本；`build-mac-2411.sh` 为 XeniOS 2.4.11 构建脚本；`build-mac-macxenos.sh` 等为 macXenos 后端实验（未启用） |
| `game-fixes/` | 4 处 guest 事件同步 hook；`disabled/` 为已停用的 Autolog 跳过尝试 |
| `runtime-patches/` | 应用于 ReXGlue 0.13.1 源码的运行时补丁 |
| `run_native_zh.sh` | 原生版启动脚本 |
| `package_dmg.sh` | 自包含 .app 与 DMG 打包脚本 |
| `tools/` | 镜像校验、着色器库合并、按键注入辅助工具 |
| `ios-app/`, `ios-cpu/`, `build-ios.sh` | 上游 iOS 目标保留文件（macOS 构建不使用） |

## 技术说明

- **Guest 事件 hook**：`sub_8309D8E0` / `sub_830A17B0`（splash）与 `sub_82FAF070` / `sub_82FB2CB8`（main），使游戏自建事件头与宿主事件状态同步，避免过场后音频客户端关闭导致黑屏。
- **音频**：RemoteIO 32 ms ring buffer + `USER_INTERACTIVE` mixer 每 5.33 ms pump，CoreAudio 回调只读 ring，根治破音与音画漂移。
- **着色器**：默认同步编译 + 启动时预建已存储管线（`renderer_options.h`），避免首次进入场景时出现黑闪或占位绘制。
- **XeniOS 2.4.11 升级**：图形驱动整体对齐到 2.4.11（`3542f0304`），先前单独回移 `1af7fe9e1` 的两行 cube 修复会因配套纹理缓存未同步而崩溃，因此改为整体升级源码树；`runtime-patches/0019-xenios-2411-local.patch` 提供 vsync 默认值和 patcher CMake 保护；图形驱动源码其余部分与 XeniOS 2.4.11 完全一致，不追加锐化等自定义后处理。
- **macXenos 后端实验**：`metal-driver/shim-macxenos/`、`metal_driver_macxenos.mm`、`recompile_macxenos.py`、`build-mac-macxenos.sh` 是替换整个图形后端的尝试，已成功链接但实测首帧卡在 canonical EDRAM/memexport 阶段（ReXGlue 的 `GpuHost` 缺少完整模拟器的页保护与读监视模型），故未启用。默认驱动仍为 XeniOS Metal。

## 致谢与许可

- [ReXGlue](https://github.com/rexglue/rexglue-sdk) — 静态重编译框架（见 `third-party/ReXGlue-LICENSE`）
- [XeniOS](https://github.com/xenios-jp/XeniOS) — Metal 图形后端（见 `third-party/XeniOS-LICENSE`）
- [macXenos](https://github.com/ternarybits/macXenos) — Metal 渲染器参考实现
- [ibuhs/NFSRuniOS](https://github.com/ibuhs/NFSRuniOS) — 上游 iOS 移植配方与补丁基线

本仓库中的原创脚本与补丁以 MIT 许可提供；第三方组件保留各自许可；游戏本身归其版权所有者所有，本仓库不分发任何游戏资产。
