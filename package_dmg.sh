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
APP="$STAGE/NFS The Run.app"
CONTENTS="$APP/Contents"
OUT="$ROOT/local/NFS_The_Run_macOS_arm64.dmg"
VOLNAME="NFS The Run (macOS arm64)"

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
  <string>Need for Speed: The Run</string>
  <key>CFBundleDisplayName</key>
  <string>NFS: The Run (繁中原生版)</string>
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

export REX_METAL_OPTIONS="${NFSRUN_METAL_OPTIONS---draw_resolution_scale_x=2 --draw_resolution_scale_y=2 --metal_presenter_use_metalfx=true --metal_gamma_fetch_blend=false}"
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
1. 将 "NFS The Run.app" 拖到“应用程序”文件夹，或直接双击打开。
2. 游戏数据 (nfsrun_zh.iso) 与存档已包含在 .app 内，无需另外安装或配置。
3. 首次启动会把当前存档复制到：
   ~/Library/Application Support/NFSTheRunNative/
   之后游戏进度保存在该目录，与 macXenos 模拟器的存档互通。

【系统要求】
- Apple Silicon Mac (M1 及以后)，macOS 14.0 或更高
- 繁体中文界面（已内置，无需设置）

【操作】
- 键鼠或手柄均可（支持 Xbox / PlayStation 手柄）
- F6：切换 Metal 性能 HUD
- 若想改变画质：可在终端用 NFSRUN_METAL_OPTIONS 环境变量覆盖默认参数，
  默认为 2x 内部渲染 + MetalFX 空间超分 + 16-bit linear gamma。
  设为空可回到 1x 720p 原生输出。

【首次打开被 Gatekeeper 拦截时】
本程序为 ad-hoc 签名、未经 Apple 公证。若提示“无法打开，因为来自身份不明的开发者”：
- 在 Finder 中右键点击 .app → 选择“打开” → 再点“打开”；或
- 在终端执行：
  xattr -dr com.apple.quarantine "/Volumes/NFS The Run (macOS arm64)/NFS The Run.app"

【已知说明】
- 车辆漆面环境反射/高光会比 macXenos 模拟器略弱，属图形后端差异，不影响游玩。
- 音频已使用 RemoteIO 缓冲，无破音与音画不同步；垂直同步已开启。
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
  -imagekey zlib-level=1 -ov "$OUT"
echo "Verifying DMG..."
hdiutil verify "$OUT"
echo "Done: $OUT"
