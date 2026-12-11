# Gizlet FRT Runtime (`runtime-frt`)

Package ID: `io.gizlet.runtime-frt` (`kind = "runtime"`, Schema 3)

Shared Godot 3.5.2 embedded runtime (`efornara/frt` `2.1.0`) for Gizlet OS PortMaster ports (`mount_names = ["frt_3.5.2.squashfs", "frt_3.5.squashfs"]`), built against Gizlet OS `Runtime 1` (`20261208T000000Z` Debian `forky` arm64 snapshot) with zero duplicate `libc6`, Mesa, ALSA, or `libSDL2*`.

## How PortMaster games use it

`runtime-frt` is a pure engine runtime mounted alongside `io.gizlet.runtime-pm` (`runner = "github.com/gizlet/runtime-pm"`). Game packages declare:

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
- `bazel/runtime.bzl`: reusable Starlark template rules (`forky_sysroot`, `sdl2_sysroot`, `engine_build`, `engine_runtime_sqfs`, `runtime1_fixture`, `krun_vm_test`) for Phase 2 engine runtimes.
- `engine/upstream.bzl`: SHA-256 pinned `godot-3.5.2-stable.tar.xz`, `efornara/frt` `2.1.0`, and `SDL2-2.32.10.tar.gz`.
- `engine/frt-gizlet.patch`: returns exit `0` on `ERR_HELP` (`--version` / `--help`) and falls back to Mesa `EGL_PLATFORM_SURFACELESS_MESA` only when `SDL_VIDEODRIVER=dummy` is requested for headless CI tests.

## Commands

Requires Bazel 9.3.3 and Python 3.11+.

```sh
./scripts/dev.sh build     # Build compiled FRT payload
./scripts/dev.sh test      # Run packaging unit tests, runtime.sqfs checks, and headless GLES2/GLES3 .pck smoke test
./scripts/dev.sh package   # Build dist/io.gizlet.runtime-frt-<version>-aarch64-unknown-linux-gnu-lite.gzl
./scripts/dev.sh smoke     # Verify CHECKSUMS, Schema 3 manifest, and Bazel smoke suite
./scripts/dev.sh sources   # Generate dist/sources/*-NOTICE.md and *-source.tar
./scripts/ci.sh            # Full CI pipeline
```
