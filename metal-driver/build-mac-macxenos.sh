#!/bin/sh
# Builds librexgpu-xenos-metal.dylib backed by the macXenos Metal renderer.
# Only this dylib changes; the rest of the statically recompiled native port stays intact.
set -e
D=$(cd "$(dirname "$(dirname "$0")")" && pwd)
MD="$D/metal-driver"
MX=${MACXENOS_SOURCE:-$D/../tools/macXenos}
SDK=${REXGLUE_SDK:-$D/../sdk/mac-arm64/mac-arm64}
MXLIB="$MX/build/obj/macOS/Release"
OBJ="$D/local/macxenos-gpu/objs"
OUT="$D/local/macxenos-gpu/librexgpu-xenos-metal.dylib"
mkdir -p "$OBJ"

FLAGS="-O2 -DNDEBUG -std=gnu++23 -arch arm64 -mmacosx-version-min=15.0 -flto=thin \
  -DIMGUI_DISABLE_DEFAULT_FONT -DIMGUI_USE_STB_SPRINTF -DMETAL_SHADER_CONVERTER_AVAILABLE \
  -DXE_GPU_METAL=1 -DXE_OPTION_PROFILING=0 -DXE_OPTION_PROFILING_UI=0 -D_LIB \
  -Wno-switch -Wno-attributes -Wno-deprecated-declarations -Wno-deprecated-literal-operator \
  -Wno-nontrivial-memcall -Wno-unknown-warning-option -Wno-shorten-64-to-32"

INCLUDES="-I$MD/shim-macxenos -I$MD -I$D/src -I$MX -I$MX/src -I$MX/build \
  -I$MX/third_party/fmt/include -I$MX/third_party/d3d11-tessellator \
  -I$MX/third_party/dxbc -I$MX/build/third_party/snappy-gen \
  -I$MX/third_party/snappy -I$MX/third_party/xxhash \
  -isystem $MX/third_party -isystem $SDK/include \
  -isystem $MX/third_party/DirectXShaderCompiler/include \
  -isystem $MX/third_party/DirectXShaderCompiler/projects/dxilconv/include \
  -isystem $MX/third_party/metal-shader-converter/include \
  -isystem $MX/third_party/metal-shader-converter/include/metal_irconverter \
  -isystem $MX/third_party/metal-shader-converter/include/metal_irconverter_runtime"

eval /usr/bin/c++ $FLAGS $INCLUDES -c "$MD/shim-macxenos/host_shim.cc" -o "$OBJ/host_shim.o"
eval /usr/bin/c++ -x c -O2 -arch arm64 -mmacosx-version-min=15.0 -I"$MX/third_party" \
  -c "$MD/shim-macxenos/stb_image_write.c" -o "$OBJ/stb_image_write.o"
eval /usr/bin/c++ -x objective-c++ $FLAGS $INCLUDES -c "$MD/metal_driver_macxenos.mm" -o "$OBJ/metal_driver_macxenos.o"
eval /usr/bin/c++ -x objective-c++ $FLAGS $INCLUDES -c "$MD/imgui_overlay.mm" -o "$OBJ/imgui_overlay.o"

python3 "$MD/recompile_macxenos.py" "$MX/build" "$MD/shim-macxenos" "$OBJ"

DXILCONV="$MX/third_party/DirectXShaderCompiler/build_dxilconv_macos/lib/libdxilconv.dylib"
MSC="$MX/third_party/metal-shader-converter/lib/libmetalirconverter.dylib"
cp "$DXILCONV" "$D/local/macxenos-gpu/"
cp "$MSC" "$D/local/macxenos-gpu/"

/usr/bin/c++ -dynamiclib -arch arm64 -mmacosx-version-min=15.0 -flto=thin \
  -install_name @rpath/librexgpu-xenos-metal.dylib \
  -o "$OUT" "$OBJ"/*.o \
  "$MXLIB/libxenia-ui-metal.a" \
  "$MXLIB/libxenia-ui.a" \
  -Wl,-force_load,"$MXLIB/libxenia-base.a" \
  "$MXLIB/libdxbc.a" "$MXLIB/libd3d11-tessellator.a" \
  "$MXLIB/libxbyak_aarch64.a" \
  "$MXLIB/libfmt.a" "$MXLIB/libsnappy.a" "$MXLIB/libxxhash.a" \
  "$D/local/macxenos-gpu/libdxilconv.dylib" \
  "$D/local/macxenos-gpu/libmetalirconverter.dylib" \
  "$SDK/lib/librexbase.dylib" "$SDK/lib/librexgpu.dylib" \
  -Wl,-rpath,@executable_path/../lib \
  -framework Foundation -framework Metal -framework MetalFX -framework CoreML \
  -framework CoreVideo -framework QuartzCore -framework AppKit -framework IOKit \
  -framework CoreFoundation -framework CoreGraphics
echo built "$OUT"
