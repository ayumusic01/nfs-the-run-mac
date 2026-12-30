#!/bin/sh
# Packages the native macOS arm64 port into a self-contained .app inside a DMG.
# Usage: sh port/package_dmg.sh
set -e

ROOT="$(cd "$(dirname "$0")" && pwd)"
PROJ="$(cd "$ROOT/.." && pwd)"
BIN="$ROOT/local/build-mac"
ISO="$PROJ/nfsrun_zh.iso"
SAVE_SRC="$ROOT/local/mac-run/user"
STAGE="$ROOT/local/dmg-stage"
APP="$STAGE/极品飞车16：亡命狂飙(繁体中文版).app"
CONTENTS="$APP/Contents"
OUT="$ROOT/local/NFS_The_Run_macOS_arm64.dmg"
VOLNAME="极品飞车16：亡命狂飙(繁体中文版)"

if [ ! -f "$ISO" ]; then
  echo "Missing ISO: $ISO" >&2
  exit 1
fi
if [ ! -x "$BIN/nfsrun" ]; then
  echo "Missing executable: $BIN/nfsrun" >&2
  exit 1
fi

rm -rf "$STAGE" "$OUT"
mkdir -p "$CONTENTS/MacOS" "$CONTENTS/Resources/initial-save"
# Convenience drop target so users can drag the app straight into Applications.
ln -s /Applications "$STAGE/Applications"

# Copy the executable and every runtime dylib except the unused path-2 / Vulkan / null backends.
cp "$BIN/nfsrun" "$CONTENTS/MacOS/"
for lib in "$BIN"/*.dylib; do
  case "$(basename "$lib")" in
    libdxilconv.dylib|libmetalirconverter.dylib|librexgpu-xenos-vulkan.dylib|\
    librexgpu-xenos-null.dylib|libTracyClient.dylib)
      continue ;;
  esac
  cp "$lib" "$CONTENTS/MacOS/"
done

# Game data and initial save profile live inside the bundle so the .app is self-contained.
cp "$ISO" "$CONTENTS/Resources/nfsrun_zh.iso"
cp "$ROOT/mac-app/AppIcon.icns" "$CONTENTS/Resources/AppIcon.icns"
mkdir -p "$CONTENTS/Resources/initial-save/user"
cp -R "$SAVE_SRC/B13EBABEBABEBABE" "$CONTENTS/Resources/initial-save/user/"

cat > "$CONTENTS/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>zh_TW</string>
  <key>CFBundleExecutable</key>
  <string>launch.sh</string>
  <key>CFBundleIdentifier</key>
  <string>com.native.nfsrun.the-run</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>极品飞车16：亡命狂飙(繁体中文版)</string>
  <key>CFBundleDisplayName</key>
  <string>极品飞车16：亡命狂飙(繁体中文版)</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>1.0</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>LSMinimumSystemVersion</key>
  <string>14.0</string>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>MetalHudEnabled</key>
  <true/>
  <key>LSArchitecturePriority</key>
  <array>
    <string>arm64</string>
  </array>
</dict>
</plist>
EOF

cat > "$CONTENTS/MacOS/launch.sh" <<'EOF'
#!/bin/sh
# Self-contained launcher for the macOS arm64 native port of NFS: The Run.
set -e
MACOS_DIR="$(cd "$(dirname "$0")" && pwd)"
CONTENTS="$(cd "$MACOS_DIR/.." && pwd)"
DATA_ROOT="$HOME/Library/Application Support/NFSTheRunNative"
mkdir -p "$DATA_ROOT"

# Seed the bundled save profile on first run, so progress persists even when
# the app is launched from a read-only DMG.
if [ ! -d "$DATA_ROOT/user/B13EBABEBABEBABE" ]; then
  cp -R "$CONTENTS/Resources/initial-save/user" "$DATA_ROOT/"
fi

# Arm Metal Performance HUD for this app domain so Fn+Shift+F9 toggles it.
# Scoped to this bundle ID only; does not affect other Metal apps.
defaults write com.native.nfsrun.the-run MetalHUDForceEnabled -bool YES 2>/dev/null || true

export REX_METAL_OPTIONS="${NFSRUN_METAL_OPTIONS---metal_presenter_use_metalfx=true --postprocess_antialiasing=fxaa_extreme --anisotropic_override=5 --metal_sharpness=0.35}"
# Arm Apple's Metal Performance HUD unconditionally (env var is inherited by
# nfsrun even when launched through this shell wrapper), then toggle with
# Fn+Shift+F9 / Shift+F9. Set NFSRUN_METAL_HUD=0 to disable.
if [ "${NFSRUN_METAL_HUD:-1}" != "0" ]; then
  export MTL_HUD_ENABLED=1
fi
exec "$MACOS_DIR/nfsrun" \
  --app.root="$DATA_ROOT" \
  --game_data_root="${NFSRUN_ISO:-$CONTENTS/Resources/nfsrun_zh.iso}" \
  --gpu.driver=metal \
  --apu.driver=remoteio \
  --apu.mute=false \
  --apu.force_stereo=true \
  --ui.fullscreen=false \
  --hid.mnk_mode=true \
  --hid.shared_pads=true \
  --kernel.headless=true \
  --kernel.user_language=8 \
  --ui.bind.debug=F6 \
  "$@"
EOF
chmod +x "$CONTENTS/MacOS/launch.sh"

cat > "$STAGE/使用说明.txt" <<'EOF'
极品飞车：亡命狂飙 (Need for Speed: The Run) — macOS Apple Silicon 原生版
======================================================================

【运行】
1. 将 "极品飞车16：亡命狂飙(繁体中文版).app" 拖到本 DMG 内的 "Applications"
   快捷方式（即系统“应用程序”文件夹），或直接双击打开。
2. 游戏数据 (nfsrun_zh.iso) 与存档已包含在 .app 内，无需另外安装或配置。
3. 首次启动会把当前存档复制到：
   ~/Library/Application Support/NFSTheRunNative/
   之后游戏进度保存在该目录，与 macXenos 模拟器的存档互通。

【系统要求】
- Apple Silicon Mac (M1 及以后)，macOS 14.0 或更高
- 繁体中文界面（已内置，无需设置）

【操作】
- 键鼠或手柄均可（支持 Xbox / PlayStation 手柄）
- F6：游戏内调试信息（Guest FPS / 渲染统计）
- 系统 Metal 性能 HUD（M4 / GPU / MetalFX 等）：启动时已通过 MTL_HUD_ENABLED=1
  默认开启，在游戏窗口按 Fn+Shift+F9（或 Shift+F9）可开关 HUD。
  若不需要默认显示，可用 NFSRUN_METAL_HUD=0 启动；单独按 F9 是 macOS 多媒体键。
- 画质：XeniOS 2.4.11 canonical EDRAM Metal 后端以游戏原生 1280x720 渲染，
  再由 MetalFX 空间超分放大到窗口尺寸，并叠加 FXAA 3.11 extreme 抗锯齿、
  16x 各向异性过滤与自适应锐化（metal_sharpness=0.35）改善边缘锯齿和
  斜向纹理清晰度。
  若想改变画质：可用 NFSRUN_METAL_OPTIONS 环境变量覆盖默认参数；
  设为空则关闭 MetalFX/FXAA/锐化，回到 720p 双线性输出。

【首次打开被 Gatekeeper 拦截时】
本程序为 ad-hoc 签名、未经 Apple 公证。若提示“无法打开，因为来自身份不明的开发者”：
- 在 Finder 中右键点击 .app → 选择“打开” → 再点“打开”；或
- 在终端执行：
  xattr -dr com.apple.quarantine "/Volumes/极品飞车16：亡命狂飙(繁体中文版)/极品飞车16：亡命狂飙(繁体中文版).app"

【已知说明】
- 基于 XeniOS 2.4.11 Metal 后端，车辆漆面环境反射已修复，与 macXenos 对照接近。
- 音频已使用 RemoteIO 缓冲，无破音与音画不同步；垂直同步已开启。
- 游戏 PPC 重编译代码以 Clang -O2 构建（而非 O1），缩短比赛载入时的解包、
  反序列化 CPU 耗时。ISO 读取已命中系统页缓存（顺序读约 3 GB/s），因此
  载入主要耗时仍是游戏自身的资源装载与节奏控制，模拟器上同样如此。

【项目仓库】
https://github.com/ayumusic01/nfs-the-run-mac
内含完整编译配方、驱动桥接、补丁与打包脚本（不含任何游戏文件）。
EOF

# Ad-hoc sign the binaries and the bundle so macOS accepts them on other machines.
for f in "$CONTENTS/MacOS"/*; do
  case "$f" in
    *.dylib|nfsrun) codesign --force --sign - "$f" >/dev/null 2>&1 || true ;;
  esac
done
codesign --force --sign - "$APP" >/dev/null 2>&1 || true

echo "Staging complete: $APP"
echo "Creating compressed DMG: $OUT"
hdiutil create -srcfolder "$STAGE" -volname "$VOLNAME" -format UDZO \
  -imagekey zlib-level=9 -ov "$OUT"
echo "Verifying DMG..."
hdiutil verify "$OUT"
echo "Done: $OUT"
