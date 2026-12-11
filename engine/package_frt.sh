#!/bin/sh
# Packs the compiled FRT binary, PortMaster compatibility symlinks, and
# copyright notices into a deterministic runtime.sqfs with zero duplicate
# libc6 / Mesa / ALSA / SDL2 libraries.
set -eu

out=$1
root=/tmp/runtime-root
stage=/tmp/payload
mkdir -p "$root/bin" "$root/usr/bin" "$root/usr/share/doc/godot" "$root/usr/share/doc/frt" "$root/usr/share/doc/runtime-frt" "$stage"

tar -xzf /in/payload.tar.gz -C "$stage"
install -m 0755 "$stage/bin/frt_3.5.2" "$root/frt_3.5.2"

# PortMaster launch scripts mount frt_3.5.2.squashfs at $HOME/godot (or
# /run/pm/runtimes/frt_3.5.2.squashfs), add it to PATH, and invoke `frt_3.5.2`,
# `frt_3.5.2_aarch64.elf`, `frt_3.5.2.aarch64`, `frt_3.5_aarch64.elf`, `bin/frt`, etc.
for name in \
    frt_3.5 \
    frt_3.5.2_aarch64.elf \
    frt_3.5.2.aarch64 \
    frt_3.5_aarch64.elf \
    frt_3.5.aarch64 \
    frt_aarch64_3.5.2 \
    frt \
    godot; do
    ln -s frt_3.5.2 "$root/$name"
done

for name in \
    frt \
    frt_3.5.2 \
    frt_3.5 \
    frt_3.5.2_aarch64.elf \
    frt_3.5.2.aarch64 \
    frt_3.5_aarch64.elf \
    frt_3.5.aarch64 \
    frt_aarch64_3.5.2 \
    godot; do
    ln -s ../frt_3.5.2 "$root/bin/$name"
done
ln -s ../../frt_3.5.2 "$root/usr/bin/frt"
ln -s ../../frt_3.5.2 "$root/usr/bin/frt_3.5.2"

install -m 0644 "$stage/doc/godot.copyright" "$root/usr/share/doc/godot/copyright"
install -m 0644 "$stage/doc/godot-AUTHORS.txt" "$root/usr/share/doc/godot/COPYRIGHT.txt"
install -m 0644 "$stage/doc/frt.copyright" "$root/usr/share/doc/frt/copyright"
for notice in /in/notices/*; do
    [ -f "$notice" ] || continue
    pkg=${notice##*/}
    mkdir -p "$root/usr/share/doc/$pkg"
    install -m 0644 "$notice" "$root/usr/share/doc/$pkg/copyright"
done

# Assert zero forbidden system libraries are bundled in runtime.sqfs.
forbidden=$(find "$root" \( -type f -o -type l \) \( \
    -name 'libc.so*' -o -name 'ld-linux-aarch64.so*' -o \
    -name 'libm.so*' -o -name 'libmvec.so*' -o -name 'libpthread.so*' -o \
    -name 'libdl.so*' -o -name 'librt.so*' -o -name 'libresolv.so*' -o \
    -name 'libstdc++*' -o -name 'libgcc_s*' -o \
    -name 'libEGL*' -o -name 'libGLES*' -o -name 'libGLX*' -o \
    -name 'libOpenGL*' -o -name 'libGLdispatch*' -o -name 'libglvnd*' -o \
    -name 'libgbm*' -o -name 'libdrm*' -o -name 'libgallium*' -o \
    -name 'libglapi*' -o -name 'libLLVM*' -o \
    -name 'libasound*' -o -name 'libSDL2*' -o -name 'libSDL3*' -o -name 'libSDL*' \
\) -o -type d -name 'dri' -o -type d -name 'gconv' -o -type d -name 'alsa-lib')
if [ -n "$forbidden" ]; then
    echo "ERROR: forbidden system libraries present in runtime.sqfs:" >&2
    echo "$forbidden" >&2
    exit 1
fi

abs_links=$(find "$root" -type l -lname '/*')
[ -z "$abs_links" ] || { echo "ERROR: absolute symlinks in runtime.sqfs: $abs_links" >&2; exit 1; }

if readelf -dW "$root/frt_3.5.2" | grep -qE '\((RPATH|RUNPATH)\)'; then
    echo "ERROR: unexpected RPATH/RUNPATH in frt_3.5.2:" >&2
    readelf -dW "$root/frt_3.5.2" | grep -E '\((RPATH|RUNPATH)\)' >&2
    exit 1
fi

epoch=$SOURCE_DATE_EPOCH
find "$root" -exec touch -h -d "@$epoch" {} +
unset SOURCE_DATE_EPOCH
mkdir -p "$(dirname "/out/$out")"
mksquashfs "$root" "/out/$out" -comp zstd -noappend -no-xattrs -all-root \
    -all-time "$epoch" -mkfs-time "$epoch" -no-progress -quiet
