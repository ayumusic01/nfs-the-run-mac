#!/bin/sh
# Native macOS arm64 build of NFS: The Run (GOD 1EB89FE2 / 0.0.0.6, Traditional Chinese).
# - Stock ReXGlue XAM profile/Autolog handling (no sign-in hooks needed)
# - Metal GPU driver, RemoteIO audio (32 ms ring + timed pump), Traditional Chinese (user_language=8)
# - Pass --ui.fullscreen=true to raise the game window in front of other apps
set -e
ROOT="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$ROOT/local/mac-run"
# Extra XeniOS Metal renderer options (parsed by ApplyRendererOptions in metal_driver.mm).
# Default: 2x internal draw resolution (2560x1440) + MetalFX spatial upscaling, plus
# --metal_gamma_fetch_blend=false so 8_8_8_8_GAMMA targets use 16-bit linear storage
# (restores car paint reflections/highlights and proper tonal contrast).
# Set NFSRUN_METAL_OPTIONS="" to fall back to stock 1x 720p bilinear output.
export REX_METAL_OPTIONS="${NFSRUN_METAL_OPTIONS---draw_resolution_scale_x=2 --draw_resolution_scale_y=2 --metal_presenter_use_metalfx=true --metal_gamma_fetch_blend=false}"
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
