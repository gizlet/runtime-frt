"""Pinned upstream source archives for io.gizlet.runtime-frt (SHA-256 verified)."""

load("@gizlet_os//third_party:pinned_files.bzl", "pinned_files_extension")

GODOT_VERSION = "3.5.2-stable"
GODOT_ARCHIVE = "godot-3.5.2-stable.tar.xz"
GODOT_URL = "https://github.com/godotengine/godot/releases/download/3.5.2-stable/" + GODOT_ARCHIVE
GODOT_SHA256 = "b43a1d6b29ea25bcbafbcebf7ba0843261aa1237e2739494538a2200d8c7be62"

FRT_VERSION = "2.1.0"
FRT_COMMIT = "33f739d999ade8b3b8d57876f99cb3522bee7697"
FRT_ARCHIVE = "frt-2.1.0.tar.gz"
FRT_URL = "https://github.com/efornara/frt/archive/" + FRT_COMMIT + ".tar.gz"
FRT_SHA256 = "c9923c1d79e3a1e66bbca3b0df6a3d6923267a3a0d9523a46a219e590a10ba42"

SDL2_VERSION = "2.32.10"
SDL2_ARCHIVE = "SDL2-2.32.10.tar.gz"
SDL2_URL = "https://github.com/libsdl-org/SDL/releases/download/release-2.32.10/" + SDL2_ARCHIVE
SDL2_SHA256 = "5f5993c530f084535c65a6879e9b26ad441169b3e25d789d83287040a9ca5165"

upstream = pinned_files_extension(
    name = "upstream",
    files = {
        GODOT_ARCHIVE: [GODOT_URL, GODOT_SHA256],
        FRT_ARCHIVE: [FRT_URL, FRT_SHA256],
        SDL2_ARCHIVE: [SDL2_URL, SDL2_SHA256],
    },
    doc = "Provides SHA-256 pinned Godot 3.5.2, efornara/frt 2.1.0, and SDL2 2.32.10 source archives.",
)
