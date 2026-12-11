#!/bin/sh
# Compiles Godot 3.5.2-stable + efornara/frt 2.1.0 for ARM64 inside the Debian
# forky (20261208T000000Z) sysroot, linking Runtime 1's SDL2 2.32.10 ABI.
set -eu

out=$1
mkdir -p /tmp/godot /tmp/sdl2 /tmp/stage/bin /tmp/stage/doc

tar -xJf /in/godot.tar.xz -C /tmp/godot --strip-components=1
mkdir -p /tmp/godot/platform/frt
tar -xzf /in/frt.tar.gz -C /tmp/godot/platform/frt --strip-components=1
patch -d /tmp/godot/platform/frt -p1 < /in/frt-gizlet.patch
tar -xzf /in/sdl2-dev.tar.gz -C /tmp/sdl2

export PKG_CONFIG_PATH=/tmp/sdl2/lib/pkgconfig
export BUILD_NAME=frt

pkg-config --cflags --libs sdl2

cd /tmp/godot
cpus=$(nproc 2>/dev/null || echo 4)
scons -j"$cpus" \
    platform=frt \
    target=release \
    tools=no \
    frt_arch=arm64v8 \
    use_static_cpp=yes \
    module_webm_enabled=no \
    warnings=moderate \
    progress=no > /tmp/scons.log 2>&1 || {
    tail -n 120 /tmp/scons.log >&2
    exit 1
}

bin=$(ls /tmp/godot/bin/godot.frt.* | head -n 1)
[ -f "$bin" ] || { echo "compiled FRT binary missing in /tmp/godot/bin" >&2; ls -la /tmp/godot/bin >&2; exit 1; }

strip --strip-unneeded -o /tmp/stage/bin/frt_3.5.2 "$bin"
chmod 0755 /tmp/stage/bin/frt_3.5.2

readelf -h /tmp/stage/bin/frt_3.5.2 | grep -q 'Machine:.*AArch64'
echo "FRT DT_NEEDED:"
readelf -dW /tmp/stage/bin/frt_3.5.2 | grep '(NEEDED)' || true

install -m 0644 /tmp/godot/LICENSE.txt /tmp/stage/doc/godot.copyright
install -m 0644 /tmp/godot/COPYRIGHT.txt /tmp/stage/doc/godot-AUTHORS.txt
install -m 0644 /tmp/godot/platform/frt/LICENSE /tmp/stage/doc/frt.copyright

mkdir -p "$(dirname "/out/$out")"
tar --sort=name --owner=0 --group=0 --numeric-owner \
    --mtime="@$SOURCE_DATE_EPOCH" -I 'gzip -n' \
    -cf "/out/$out" -C /tmp/stage .
