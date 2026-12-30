#!/usr/bin/env python3
"""Recompiles macXenos xenia-gpu and Metal backend sources against shim headers.

usage: recompile_macxenos.py <macxenos build dir> <shim include dir> <object out dir>
"""
import os, shlex, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

build, shim, out = sys.argv[1:4]
os.makedirs(out, exist_ok=True)
SKIP = ("trace_dump", "trace_player", "trace_viewer", "shader_compiler_main",
        "spirv_to_dxil", "metal_trace_dump")
TARGET_DIRS = ("CMakeFiles/xenia-gpu.dir/",
               "CMakeFiles/xenia-gpu-metal.dir/",
               "CMakeFiles/xenia-gpu-metal-backend.dir/")
ninja_cmd = ["ninja", "-C", build, "-f", "build-Release.ninja"]
text = subprocess.run(ninja_cmd + ["-t", "commands", "xenia-gpu-metal-backend"],
                      capture_output=True, text=True).stdout
jobs = []
seen = set()
for line in text.splitlines():
    if " -c " not in line:
        continue
    if not any(d in line for d in TARGET_DIRS):
        continue
    args = shlex.split(line.split(" && ")[0])
    source = args[-1]
    if not source.endswith((".cc", ".mm")) or any(s in os.path.basename(source) for s in SKIP):
        continue
    obj_dir = args[args.index("-o") + 1]
    if not any(d in obj_dir for d in TARGET_DIRS):
        continue
    obj = os.path.join(out, "macxenos-gpu__" + os.path.basename(source) + ".o")
    if obj in seen:
        continue
    seen.add(obj)
    cleaned, skip = [], 0
    for a in args[1:-1]:
        if skip:
            skip -= 1
            continue
        if a in ("-MT", "-MF", "-o"):
            skip = 1
            continue
        if a in ("-MD", "-c", "-g") or a.startswith("-flto"):
            continue
        cleaned.append(a)
    jobs.append((source, obj, [args[0], "-I" + shim, *cleaned, "-c", source, "-o", obj]))

def run(job):
    source, obj, cmd = job
    if os.path.exists(obj) and os.path.getmtime(obj) > max(os.path.getmtime(source), newest_shim):
        return source, 0, ""
    r = subprocess.run(cmd, cwd=build, capture_output=True, text=True)
    return source, r.returncode, r.stderr

newest_shim = max(os.path.getmtime(os.path.join(d, f)) for d, _, fs in os.walk(shim) for f in fs)
failed = 0
with ThreadPoolExecutor(12) as pool:
    for source, code, err in pool.map(run, jobs):
        if code:
            failed += 1
            errors = [l for l in err.splitlines() if "error:" in l][:5]
            print("FAIL", os.path.basename(source))
            print("\n".join("   " + e[-240:] for e in errors))
print(f"{len(jobs)} sources, {failed} failed")
sys.exit(1 if failed else 0)
