#!/bin/sh
# Native macOS arm64 build of NFS: The Run (GOD 1EB89FE2 / 0.0.0.6, Traditional Chinese).
# - Stock ReXGlue XAM profile/Autolog handling (no sign-in hooks needed)
# - Metal GPU driver, RemoteIO audio (32 ms ring + timed pump), Traditional Chinese (user_language=8)
# - Pass --ui.fullscreen=true to raise the game window in front of other apps
set -e
ROOT="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$ROOT/local/mac-run"
# Extra XeniOS Metal renderer options (parsed by ApplyRendererOptions in metal_driver.mm).
# The XeniOS 2.4.11 canonical EDRAM Metal backend renders at the game's native
# 1280x720 and uses MetalFX spatial scaling to reach the window size; it does
# not implement draw_resolution_scale. FXAA 3.11 extreme and 16x anisotropic
# filtering and adaptive unsharp masking sharpen edges and oblique textures.
# Set NFSRUN_METAL_OPTIONS="" to fall back to stock bilinear output, or
# --metal_sharpness=0 to keep FXAA/AF without the extra sharpening pass.
export REX_METAL_OPTIONS="${NFSRUN_METAL_OPTIONS---metal_presenter_use_metalfx=true --postprocess_antialiasing=fxaa_extreme --anisotropic_override=5 --metal_sharpness=0.35}"
# Arm Apple's Metal Performance HUD by default; toggle with Fn+Shift+F9 / Shift+F9.
# Set NFSRUN_METAL_HUD=0 to disable.
if [ "${NFSRUN_METAL_HUD:-1}" != "0" ]; then
  export MTL_HUD_ENABLED=1
fi
exec "$ROOT/local/build-mac/nfsrun" \
  --app.root="$ROOT/local/mac-run" \
  --game_data_root="$ROOT/../nfsrun_zh.iso" \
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
