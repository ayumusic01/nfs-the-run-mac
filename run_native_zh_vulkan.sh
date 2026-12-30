#!/bin/sh
# Native macOS arm64 build of NFS: The Run (GOD 1EB89FE2 / 0.0.0.6, Traditional Chinese).
# - Autolog / Xbox Live sign-in UI is bypassed by game-fixes/skip_autolog.cpp
# - Audio is enabled (no --apu.mute=true)
set -e
ROOT="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$ROOT/local/mac-run"
exec "$ROOT/local/build-mac/nfsrun" \
  --app.root="$ROOT/local/mac-run" \
  --game_data_root="$ROOT/../nfsrun_zh.iso" \
  --gpu.driver=vulkan \
  --apu.mute=false \
  --ui.fullscreen=false \
  --hid.mnk_mode=true \
  --hid.shared_pads=true \
  --kernel.headless=true \
  --kernel.user_language=8 \
  "$@"
