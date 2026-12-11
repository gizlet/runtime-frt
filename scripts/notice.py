#!/usr/bin/env python3
"""Writes NOTICE.md for io.gizlet.runtime-frt from gizlet.toml, engine/upstream.bzl, and Debian locks."""

import json
import re
import sys
import tomllib
from pathlib import Path


def parse_upstream(path: Path) -> dict[str, str]:
    text = path.read_text(encoding="utf-8")
    out: dict[str, str] = {}
    for key in (
        "GODOT_VERSION",
        "GODOT_ARCHIVE",
        "GODOT_URL",
        "GODOT_SHA256",
        "FRT_VERSION",
        "FRT_COMMIT",
        "FRT_ARCHIVE",
        "FRT_URL",
        "FRT_SHA256",
        "SDL2_VERSION",
        "SDL2_ARCHIVE",
        "SDL2_URL",
        "SDL2_SHA256",
    ):
        match = re.search(rf'^{key}\s*=\s*"([^"]+)"', text, re.M)
        if not match:
            raise ValueError(f"{path}: missing {key}")
        out[key] = match.group(1)
    # Resolve simple string concatenation in URL constants when present.
    out["GODOT_URL"] = f"https://github.com/godotengine/godot/releases/download/{out['GODOT_VERSION']}/{out['GODOT_ARCHIVE']}"
    out["FRT_URL"] = f"https://github.com/efornara/frt/archive/{out['FRT_COMMIT']}.tar.gz"
    out["SDL2_URL"] = f"https://github.com/libsdl-org/SDL/releases/download/release-{out['SDL2_VERSION']}/{out['SDL2_ARCHIVE']}"
    return out


def main() -> None:
    if len(sys.argv) != 4:
        sys.exit(f"usage: {sys.argv[0]} PROJECT_DIR VERSION OUTPUT_MD")

    project = Path(sys.argv[1]).resolve()
    version = sys.argv[2]
    output = Path(sys.argv[3])

    spec = tomllib.loads((project / "gizlet.toml").read_text(encoding="utf-8"))
    up = parse_upstream(project / "engine/upstream.bzl")
    build_lock = json.loads((project / "debian/forky-build/packages.lock.json").read_text(encoding="utf-8"))
    rt1_lock = json.loads((project / "debian/runtime1/packages.lock.json").read_text(encoding="utf-8"))

    pkg = spec["packages"][0]
    mount_names = ", ".join(f"`{name}`" for name in pkg.get("mount_names", []))
    release = f"https://github.com/gizlet/runtime-frt/releases/tag/v{version}"

    abi_pkgs = [
        p for p in build_lock["packages"]
        if p["name"] in (
            "libc6-dev",
            "libasound2-dev",
            "libdrm-dev",
            "libegl-dev",
            "libgles-dev",
            "libudev-dev",
            "libwayland-dev",
            "zlib1g-dev",
        )
    ]

    lines = [
        f"# {spec['name']} ({spec['id']}) {version}: notices",
        "",
        f"This package provides the Gizlet Schema 3 engine runtime `{spec['id']}`",
        f"(mount aliases: {mount_names}), compiled for `aarch64-unknown-linux-gnu` inside",
        f"Debian `{build_lock['suite']}` snapshot `{build_lock['snapshot']}`",
        f"(`https://snapshot.debian.org/archive/debian/{build_lock['snapshot']}/`).",
        "",
        "## Runtime 1 alignment & excluded libraries",
        "",
        "`runtime.sqfs` ships only the FRT engine binary, PortMaster compatibility symlinks,",
        "and copyright notices. It excludes `libc6`, `ld-linux-aarch64.so.1`, `libstdc++6`,",
        "`libgcc_s`, Mesa (`libEGL*`, `libGLES*`, `libgbm*`, `libdrm*`, `dri/*`), ALSA",
        "(`libasound*`), and `libSDL2*`, reusing Gizlet OS `Runtime 1` at run time.",
        "`libstdc++` and `libgcc` are linked into FRT under the GCC Runtime Library Exception.",
        "Full license texts are also embedded inside `runtime.sqfs` under `/usr/share/doc/`.",
        "",
        "## Upstream compiled components",
        "",
        f"- **Godot Engine** (`{up['GODOT_VERSION']}`): MIT License",
        f"  - Source: `{up['GODOT_URL']}`",
        f"  - SHA-256: `{up['GODOT_SHA256']}`",
        f"- **FRT (efornara/frt)** (`{up['FRT_VERSION']}`, commit `{up['FRT_COMMIT'][:12]}`): MIT License",
        f"  - Source: `{up['FRT_URL']}`",
        f"  - SHA-256: `{up['FRT_SHA256']}`",
        f"- **SDL2 ABI headers** (`{up['SDL2_VERSION']}`): zlib License (dynamically links Runtime 1 `libSDL2-2.0.so.0`)",
        f"  - Source: `{up['SDL2_URL']}`",
        f"  - SHA-256: `{up['SDL2_SHA256']}`",
        f"- **Gizlet packaging & Bazel rules**: MIT License (`https://github.com/gizlet/runtime-frt`)",
        "",
        "## Corresponding source",
        "",
        f"The corresponding source archive is attached to {release} as",
        f"`{spec['id']}-{version}-source.tar`, containing the pinned upstream tarballs,",
        "pinned Debian sysroot source packages listed below, and this repository's Bazel",
        "rules and build scripts.",
        "",
        "### Pinned Debian ABI packages (corresponding sources included in `-source.tar`)",
        "",
        "| Package | Version |",
        "| --- | --- |",
    ]
    for p in abi_pkgs:
        lines.append(f"| {p['name']} | {p['version']} |")

    lines += [
        "",
        "### Runtime 1 ABI baseline packages (not bundled in `runtime.sqfs`)",
        "",
        "| Package | Version |",
        "| --- | --- |",
    ]
    for p in rt1_lock["packages"]:
        if p["name"] in ("libc6", "libasound2t64", "libdrm2", "libegl1", "libegl-mesa0", "libgbm1", "libgles2", "libstdc++6", "libwayland-client0", "zlib1g"):
            lines.append(f"| {p['name']} | {p['version']} |")

    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text("\n".join(lines) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
