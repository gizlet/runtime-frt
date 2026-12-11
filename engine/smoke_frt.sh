#!/bin/bash
# Smoke verification for runtime.sqfs inside the forky VM/namespace:
#   1. Unpacks runtime.sqfs and asserts zero duplicate libc6 / Mesa / ALSA / SDL2.
#   2. Verifies PortMaster FRT binary & symlink names exist.
#   3. Unpacks Runtime 1 fixture and checks ld-linux-aarch64.so.1 --list has 0 missing deps.
#   4. Runs frt_3.5.2 --version, --help, --frt -v, --frt -l under Runtime 1.
#   5. Generates a valid Godot 3 .pck and runs headless GLES3 & GLES2 smoke tests under Runtime 1.
set -eu

sqfs=$1
rt1_tar=$2

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

rootfs="$work/rootfs"
rt1="$work/rt1"
mkdir -p "$rt1"

unsquashfs -q -d "$rootfs" "$sqfs"
tar -xzf "$rt1_tar" -C "$rt1"

forbidden=$(find "$rootfs" \( \( -type f -o -type l \) \( \
    -name 'libc.so*' -o -name 'ld-linux-aarch64.so*' -o \
    -name 'libm.so*' -o -name 'libmvec.so*' -o -name 'libpthread.so*' -o \
    -name 'libdl.so*' -o -name 'librt.so*' -o -name 'libresolv.so*' -o \
    -name 'libstdc++*' -o -name 'libgcc_s*' -o \
    -name 'libEGL*' -o -name 'libGLES*' -o -name 'libGLX*' -o \
    -name 'libOpenGL*' -o -name 'libGLdispatch*' -o -name 'libglvnd*' -o \
    -name 'libgbm*' -o -name 'libdrm*' -o -name 'libgallium*' -o \
    -name 'libglapi*' -o -name 'libLLVM*' -o \
    -name 'libasound*' -o -name 'libSDL2*' -o -name 'libSDL3*' -o -name 'libSDL*' \
\) \) -o -type d -name 'dri' -o -type d -name 'gconv' -o -type d -name 'alsa-lib')
[ -z "$forbidden" ] || { echo "FAIL: forbidden system libraries in runtime.sqfs: $forbidden" >&2; exit 1; }

for req in \
    frt_3.5.2 \
    frt_3.5 \
    frt_3.5.2_aarch64.elf \
    frt_3.5.2.aarch64 \
    frt_3.5_aarch64.elf \
    frt_3.5.aarch64 \
    frt_aarch64_3.5.2 \
    frt \
    godot \
    bin/frt \
    bin/frt_3.5.2 \
    bin/frt_3.5.2_aarch64.elf \
    bin/frt_3.5.2.aarch64 \
    bin/frt_3.5_aarch64.elf \
    usr/bin/frt \
    usr/share/doc/godot/copyright \
    usr/share/doc/frt/copyright \
    usr/share/doc/runtime-frt/copyright; do
    [ -e "$rootfs/$req" ] || { echo "FAIL: missing $req in runtime.sqfs" >&2; exit 1; }
done

ld_out=$("$rt1/lib/ld-linux-aarch64.so.1" --library-path "$rt1/lib" --list "$rootfs/frt_3.5.2" 2>&1) || {
    echo "$ld_out" >&2
    exit 1
}
echo "$ld_out"
if printf '%s\n' "$ld_out" | grep -q 'not found'; then
    echo "FAIL: unresolved dynamic symbols in frt_3.5.2" >&2
    exit 1
fi

run_rt1() {
    env \
        HOME="$work/home" \
        XDG_CONFIG_HOME="$work/home/.config" \
        XDG_DATA_HOME="$work/home/.local/share" \
        XDG_CACHE_HOME="$work/cache" \
        MESA_SHADER_CACHE_DIR="$work/cache/mesa" \
        __EGL_VENDOR_LIBRARY_DIRS="$rt1/share/glvnd/egl_vendor.d" \
        LIBGL_DRIVERS_PATH="$rt1/lib/dri" \
        GBM_BACKENDS_PATH="$rt1/lib/gbm" \
        ALSA_CONFIG_DIR="$rt1/share/alsa" \
        ALSA_CONFIG_PATH="$rt1/share/alsa/alsa.conf" \
        SDL_VIDEODRIVER=dummy \
        SDL_AUDIODRIVER=dummy \
        "$rt1/lib/ld-linux-aarch64.so.1" --library-path "$rt1/lib" "$@"
}
mkdir -p "$work/home/.config" "$work/home/.local/share" "$work/cache/mesa"

ver_out=$(run_rt1 "$rootfs/frt_3.5.2" --version)
echo "Godot version: $ver_out"
printf '%s\n' "$ver_out" | grep -q '^3\.5\.2\.'

frt_ver=$(run_rt1 "$rootfs/frt_3.5.2" --frt -v)
echo "FRT version: $frt_ver"
printf '%s\n' "$frt_ver" | grep -q '^2\.1\.0'

run_rt1 "$rootfs/frt_3.5.2" --help | grep -q -- '--main-pack'
run_rt1 "$rootfs/frt_3.5.2" --frt -l | grep -q 'Fornara'
run_rt1 "$rootfs/frt_3.5.2_aarch64.elf" --version | grep -q '^3\.5\.2\.'
run_rt1 "$rootfs/bin/frt" --version | grep -q '^3\.5\.2\.'

# Build a minimal valid Godot 3.5.2 .pck (GDPC format v1) and verify FRT loads & runs it headless.
python3 - "$work/smoke.pck" <<'PY'
import hashlib, struct, sys

files = {
    "project.godot": (
        b"; Engine configuration file.\n"
        b"config_version=4\n\n"
        b"[application]\n"
        b'config/name="frt-smoke"\n'
    ),
    "main.gd": (
        b"extends SceneTree\n"
        b"func _init():\n"
        b'    print("FRT_PCK_INIT_OK")\n'
        b"    quit(0)\n"
    ),
}

entries = []
for rel, data in files.items():
    p = ("res://" + rel).encode("utf-8")
    pad = (-len(p)) % 4
    p_padded = p + b"\x00" * pad
    entries.append((p_padded, data, hashlib.md5(data).digest()))

header_size = 4 + 4 + 12 + 64 + 4
dir_size = sum(4 + len(p) + 8 + 8 + 16 for p, _, _ in entries)
offset = header_size + dir_size

buf = bytearray()
buf += b"GDPC"
buf += struct.pack("<IIII", 1, 3, 5, 2)
buf += b"\x00" * 64
buf += struct.pack("<I", len(entries))
for p, data, md5 in entries:
    buf += struct.pack("<I", len(p)) + p
    buf += struct.pack("<QQ", offset, len(data)) + md5
    offset += len(data)
for _, data, _ in entries:
    buf += data

open(sys.argv[1], "wb").write(buf)
PY

for driver in GLES3 GLES2; do
    pck_out=$(run_rt1 "$rootfs/frt_3.5.2" --main-pack "$work/smoke.pck" -s res://main.gd --video-driver "$driver" --quit 2>&1) || {
        echo "$pck_out" >&2
        exit 1
    }
    echo "=== $driver .pck run ==="
    echo "$pck_out"
    printf '%s\n' "$pck_out" | grep -q 'FRT_PCK_INIT_OK'
done

echo "smoke_frt.sh: all checks passed"
