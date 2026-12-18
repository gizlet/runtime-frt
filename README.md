# Gizlet FRT Runtime (`runtime-frt`)

Package ID: `io.gizlet.runtime-frt` (`kind = "runtime"`, Schema 3)

Shared Godot 3.5.2 embedded runtime (`efornara/frt` `2.1.0`) for Gizlet OS — usable directly as a Schema 3 `runner` (via `bin/launch` over KMSDRM/SDL2) or mounted as a shared runtime for legacy PortMaster ports (`mount_names = ["frt_3.5.2.squashfs", "frt_3.5.squashfs"]`), built against Gizlet OS `Runtime 1` (`20261208T000000Z` Debian `forky` arm64 snapshot) with zero duplicate `libc6`, Mesa, ALSA, or `libSDL2*`.

## Direct Runner Usage

Godot 3 games can target `io.gizlet.runtime-frt` directly in `gizlet.toml` without `runtime-pm` (and without `runtime-westonpack`, since FRT runs directly over KMSDRM/SDL2):

```toml
[[packages]]
target = "aarch64-unknown-linux-gnu"
tier = "lite"
runner = "github.com/gizlet/runtime-frt"
entry = "game.pck"
args = ["--gptk=controls.gptk"]
```

- **Entry binary**: `bin/launch` (static `aarch64-unknown-linux-musl` binary placed alongside `runtime.sqfs` inside the `.gzl`).
- **Runner protocol**: `bin/launch run --dir=<dir> --entry=<relpath> --save=<save_dir> [-- [--gptk=<relpath>] <frt_args...>]`. `--gptk` is accepted before `--` and as a leading option after `--` (stopping at a second `--` or the first unrecognized argument, forwarding all remaining arguments verbatim to FRT).
- **Execution**: launches `frt_3.5.2` (falling back to `bin/frt`) with `--main-pack <canon_entry>` via Runtime 1 (`bin/gizlet-run`, falling back to `lib/ld-linux-aarch64.so.1 --library-path <rt1>/lib`), with `current_dir` set to canonical `--dir` and writable `home`, `tmp`, `cache`, `cache/mesa`, `config`, and `data` directories created under canonical `--save`.
- **`--gptk=<relpath>`**: optionally spawns Runtime 1's `bin/gptokeyb2 frt_3.5.2 -c <file>` (resolving `<relpath>` inside canonical `--dir`, or canonical `GIZLET_APP_DIR` if different, and prepending `lib/libinterpose.aarch64.so` to `LD_PRELOAD` on `gptokeyb2` only), forwarding `SIGTERM`/`SIGINT`/`SIGHUP` and cleanly terminating `gptokeyb2` (`SIGTERM`, then `SIGKILL` after 1 s) when FRT exits or fails to spawn. Without `--gptk`, `launch` `exec()`s directly.

## Legacy PortMaster Usage

For legacy PortMaster ports mounted alongside `io.gizlet.runtime-pm` (`runner = "github.com/gizlet/runtime-pm"`), `mount_names` and `runtime.sqfs` contents remain unchanged. Game packages declare:

```toml
[[packages]]
target = "aarch64-unknown-linux-gnu"
tier = "lite"
runner = "github.com/gizlet/runtime-pm"
runtimes = ["github.com/gizlet/runtime-frt"]
entry = "MyGame.sh"
```

At launch, `pm` mounts `runtime-frt` at `/run/pm/runtimes/frt_3.5.2.squashfs` and `/run/pm/runtimes/frt_3.5.squashfs` (with `/opt/tools/PortMaster/libs/` markers) so PortMaster scripts mounting `frt_3.5.2.squashfs` find `frt_3.5.2`, `frt_3.5`, `frt_3.5.2_aarch64.elf`, `frt_3.5.2.aarch64`, `frt_3.5_aarch64.elf`, `frt_aarch64_3.5.2`, `bin/frt`, and `usr/bin/frt` resolving to the compiled Godot 3.5.2 FRT binary.

## Build architecture (Bazel + `gizlet_os`)

The build uses **Bazel 9.3.3** and `gizlet_os` (`debian_packages`, `debian_rootfs`, `krun_action`) so Apple Silicon macOS (`libkrun`) and ARM64 Linux (`ubuntu-24.04-arm` namespaces) execute the exact same hermetic ARM64 build with zero network access inside build actions:

- `debian/bookworm/` (`20261120T000000Z`): minimal bootstrap VM root image (`mmdebstrap`, `apt-utils`, `squashfs-tools`).
- `debian/forky-build/` (`20261208T000000Z`): Debian `forky` arm64 compile sysroot matching `Runtime 1`.
- `debian/runtime1/` (`20261208T000000Z`): `Runtime 1` ABI fixture for dynamic-link and `.pck` smoke testing (never bundled in `runtime.sqfs`).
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
