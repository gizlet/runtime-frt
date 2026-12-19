# Gizlet FRT Runtime (`runtime-frt`)

Package ID: `io.gizlet.runtime-frt` (`kind = "runtime"`, Schema 3)

Shared Godot 3.5.2 embedded runtime (`efornara/frt` `2.1.0`) for Gizlet OS. Games use it directly as a Schema 3 `runner` (`bin/launch`, running FRT over KMSDRM/SDL2). FRT links Gizlet OS `Runtime 1`'s glibc, Mesa EGL/GLES, ALSA and SDL2, so `runtime.sqfs` bundles none of them.

Invariants for contributors: [AGENTS.md](AGENTS.md). Cross-repo runtime contract: [gizlet/skill `runtimes.md`](https://github.com/gizlet/skill/blob/main/skills/gizlet-dev/references/runtimes.md); porting rules: [`porting.md`](https://github.com/gizlet/skill/blob/main/skills/gizlet-dev/references/porting.md).

## Direct Runner Usage

Godot 3 games target `io.gizlet.runtime-frt` directly in `gizlet.toml`. FRT drives KMSDRM/SDL2 itself, so no `runtime-westonpack` is needed:

```toml
[[packages]]
target = "aarch64-unknown-linux-gnu"
tier = "lite"
runner = "github.com/gizlet/runtime-frt"
entry = "game.pck"
args = ["--gptk=controls.gptk"]
```

The runner CLI:

```
bin/launch run --dir=<dir> --entry=<relpath> --save=<save_dir> [--gptk=<relpath>] [-- [--gptk=<relpath>] <frt_args...>]
```

- `--entry` is the `.pck`, a relative path under `--dir`. `launch` runs `frt_3.5.2 --main-pack <entry> <frt_args...>` through Runtime 1, with the working directory set to `--dir`.
- `--gptk=<relpath>` (optional) starts Runtime 1's `gptokeyb2` with that mapping file alongside FRT and stops it when FRT exits. Without it, `launch` `exec()`s FRT directly.
- `HOME`, `TMPDIR`, `XDG_*` and the Mesa shader cache are redirected to directories under `--save`.

Path rules, environment variables and Runtime 1 lookup are specified in [AGENTS.md](AGENTS.md#runner-contract).

## Legacy compatibility: `mount_names`

`gizlet.toml` also keeps `mount_names = ["frt_3.5.2.squashfs", "frt_3.5.squashfs"]` for existing ports built on `io.gizlet.runtime-pm`. `runtime-pm` is frozen: existing packages only, new ports must use the direct runner above (see [`porting.md`](https://github.com/gizlet/skill/blob/main/skills/gizlet-dev/references/porting.md)). Such an existing package declares:

```toml
[[packages]]
target = "aarch64-unknown-linux-gnu"
tier = "lite"
runner = "github.com/gizlet/runtime-pm"
runtimes = ["github.com/gizlet/runtime-frt"]
entry = "MyGame.sh"
```

`pm` exposes the mounted runtime as `/run/pm/runtimes/frt_3.5.2.squashfs` and `/run/pm/runtimes/frt_3.5.squashfs`, so PortMaster scripts that mount `frt_3.5.2.squashfs` find the FRT binary under the names they expect (see below).

## What `runtime.sqfs` contains

Built by `engine/package_frt.sh`:

- `frt_3.5.2`: the compiled Godot 3.5.2 FRT binary.
- PortMaster alias names, all relative symlinks to `frt_3.5.2`: `frt_3.5`, `frt_3.5.2_aarch64.elf`, `frt_3.5.2.aarch64`, `frt_3.5_aarch64.elf`, `frt_3.5.aarch64`, `frt_aarch64_3.5.2`, `frt`, `godot` at the root and in `bin/`, plus `bin/frt_3.5.2`, `usr/bin/frt` and `usr/bin/frt_3.5.2`.
- Copyright notices under `usr/share/doc/`.

No system libraries: glibc, Mesa, ALSA and SDL2 come from Runtime 1, and the packaging and smoke scripts fail the build if any are present. The `.gzl` holds `runtime.sqfs` together with `bin/launch` and `NOTICE.md`.

## Build architecture (Bazel + `gizlet_os`)

The build uses **Bazel 9.3.3** and `gizlet_os` (`debian_packages`, `debian_rootfs`, `krun_action`) so Apple Silicon macOS (`libkrun`) and ARM64 Linux (`ubuntu-24.04-arm` namespaces) execute the exact same hermetic ARM64 build with zero network access inside build actions:

- `debian/bookworm/`: minimal bootstrap VM root image (`mmdebstrap`, `apt-utils`, `squashfs-tools`).
- `debian/forky-build/`: Debian `forky` arm64 compile sysroot matching `Runtime 1`.
- `debian/runtime1/`: `Runtime 1` ABI fixture for dynamic-link and `.pck` smoke testing (never bundled in `runtime.sqfs`).
- The `forky-build` and `runtime1` snapshots follow `gizlet/os` [`runtime/packages.json`](https://github.com/gizlet/os/blob/main/runtime/packages.json).
- `bazel/runtime.bzl`: reusable Starlark template rules (`rust_runner_binary`, `forky_sysroot`, `sdl2_sysroot`, `engine_build`, `engine_runtime_sqfs`, `runtime1_fixture`, `krun_vm_test`).
- `Cargo.toml`, `src/`: zero-dependency Rust 2024 runner (`gizlet-frt-launch`) compiled to a static `aarch64-unknown-linux-musl` binary (`//engine:launch`) with host unit tests (`//engine:launch_unit_test`).
- `engine/upstream.bzl`: SHA-256 pinned `godot-3.5.2-stable.tar.xz`, `efornara/frt` `2.1.0`, and `SDL2-2.32.10.tar.gz`.
- `engine/frt-gizlet.patch`: returns exit `0` on `ERR_HELP` (`--version` / `--help`) and falls back to Mesa `EGL_PLATFORM_SURFACELESS_MESA` only when `SDL_VIDEODRIVER=dummy` is requested for headless CI tests.

## Commands

Requires Bazel 9.3.3 and Python 3.11+.

```sh
./scripts/dev.sh build     # Build static bin/launch runner and compiled FRT payload
./scripts/dev.sh test      # Run packaging + runner unit tests, runtime.sqfs checks, and headless GLES2/GLES3 .pck smoke test
./scripts/dev.sh package   # Build dist/io.gizlet.runtime-frt-<version>-aarch64-unknown-linux-gnu-lite.gzl (with bin/launch + runtime.sqfs)
./scripts/dev.sh smoke     # Verify CHECKSUMS, bin/launch, Schema 3 manifest, and Bazel smoke suite
./scripts/dev.sh sources   # Generate dist/sources/*-NOTICE.md and *-source.tar
./scripts/ci.sh            # Full CI pipeline
```
