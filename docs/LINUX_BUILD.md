# Linux build

This cross-compiles the same Windows PE/MSVC-ABI SexLabUtil plugin a Windows
build would produce, from a Linux host, using CMake + Ninja + Clang-CL + LLD
against an `xwin` Windows SDK/CRT sysroot, with vcpkg for C++ dependencies,
Wine for the Windows-only Papyrus compiler, and the .NET SDK for Spriggit.

- [Additional requirements](#addiional-requirements)
- [One-time host setup](#one-time-host-setup)
- [Wine Mono (Papyrus compiler)](#wine-mono-papyrus-compiler)
- [.NET SDK (Spriggit)](#net-sdk-spriggit)
- [Configure ENV paths](#configure-env-paths)
- [Build](#build)
- [Troubleshooting](#troubleshooting)

## Additional requirements

- CMake 4.5.1+, Ninja, vcpkg (manifest mode), Clang/Clang-CL + LLD, Rust (for `xwin`), Git
- [`xwin`](https://github.com/Jake-Shadle/xwin) (Windows SDK/CRT sysroot)
- Wine, plus **Wine Mono** (see [below](#wine-mono-papyrus-compiler)) — runs `PapyrusCompiler.exe`
- **.NET SDK** (not just the runtime — see [below](#net-sdk-spriggit)) — required by Spriggit CLI

## One-time host setup

```bash
# Toolchain -- adjust for your distro
# Arch
sudo pacman -S clang lld llvm cmake ninja rust git

# Debian 13 "Trixie"
sudo apt-get install clang lld llvm cmake ninja-build rustup git
rustup default stable

# Wine + llvm-mingw: needed only to build/run the fxc2 shader-compile
# stand-in (see CommonLibSSE-NG's own notes below), not for the main build itself.
# Arch
sudo pacman -S wine llvm-mingw

# Debian; use a manual install of llvm-mingw.
sudo apt-get install wine wget

# Manual llvm-mingw install for distros without a native package.
cd /tmp
wget https://github.com/mstorsjo/llvm-mingw/releases/download/20260826/llvm-mingw-20260826-ucrt-ubuntu-22.04-x86_64.tar.xz
tar -xf llvm-mingw-20260826-ucrt-ubuntu-22.04-x86_64.tar.xz
sudo mkdir /opt/llvm-mingw/
sudo mv llvm-mingw-20260826-ucrt-ubuntu-22.04-x86_64/* /opt/llvm-mingw/
export LLVM_MINGW_BIN=/opt/llvm-mingw/bin

# xwin, pinned for reproducibility
cargo install xwin --version 0.10.0 --locked
export PATH="$HOME/.cargo/bin:$PATH"

# Windows SDK + MSVC CRT sysroot. Both flags are required:
# without --use-winsysroot-style, /winsysroot finds nothing;
# without --preserve-ms-arch-notation, folders are named x86_64 instead of x64 and lld-link's auto-search fails.
mkdir -p ~/xwin-cache ~/xwin-out
xwin --accept-license --http-retry 10 --cache-dir ~/xwin-cache splat \
  --output ~/xwin-out --include-debug-libs \
  --use-winsysroot-style --preserve-ms-arch-notation

# vcpkg
git clone https://github.com/microsoft/vcpkg ~/.local/share/vcpkg
~/.local/share/vcpkg/bootstrap-vcpkg.sh -disableMetrics
export VCPKG_ROOT=~/.local/share/vcpkg
```

If your sysroot lives somewhere other than `~/xwin-out`, either pass
`-DXWIN_SYSROOT=<path>` to the configure step or export `XWIN_SYSROOT=<path>`
first. This same cross-compile toolchain (and the custom vcpkg triplet/port
overlay that makes `directxtk`'s shader compile step work under Wine) is
documented in more depth in `lib/CommonLibSSE-NG/examples/linux-cross-compile/README.md`.

## Wine Mono (Papyrus compiler)

`PapyrusCompiler.exe` is a .NET/Mono-based Windows executable, run under Wine
on Linux. Without Wine Mono installed, it fails immediately with:

```
0154:err:mscoree:CLRRuntimeInfo_GetRuntimeHost Wine Mono is not installed
PapyrusCompiler failed (exit 255): ...
```

**Don't** install Mono into a prefix with `winetricks mono` — that scopes it
to one prefix, can be the wrong version, and on some distros (e.g. CachyOS)
the packaged `winetricks` doesn't even support the `mono` verb at all
(`Unknown arg mono`). Instead, install your distro's **system-wide**
`wine-mono` package, which every Wine prefix (new or existing) picks up
automatically from a shared location (`/usr/share/wine/mono/`):

```bash
# Arch / CachyOS
sudo pacman -S wine-mono

# Debian/Ubuntu
sudo apt-get install wine-mono
```

## .NET SDK (Spriggit)

`Spriggit.CLI` itself runs natively on Linux (no Wine involved, as long as
`SPRIGGIT_PATH` points at the Linux binary rather than a `.exe`), but it
manages its actual format-translation plugin (e.g. `Spriggit.Yaml.Skyrim`) as
a `dotnet tool`, and shells out to a `dotnet` executable to install and run
it. If `dotnet` isn't on `PATH` at all, you'll see:

```
System.ComponentModel.Win32Exception (2): An error occurred trying to start
process 'dotnet' ... No such file or directory
```

Install the **SDK** (not just the runtime — the first run needs
`dotnet tool install`'s NuGet/restore machinery):

```bash
# Arch / CachyOS
sudo pacman -S dotnet-sdk

# Debian/Ubuntu
sudo apt-get install dotnet-sdk-9.0   # or whatever LTS is current
```

If your distro's `dotnet-sdk` package only provides a newer major runtime
than the Spriggit plugin targets (e.g. only .NET 10.x installed, but the
plugin targets `net9.0`), the plugin itself will fail after installing fine,
with:

```
[ERR] You must install or update .NET to run this application.
[ERR] Framework: 'Microsoft.NETCore.App', version '9.0.0' (x64)
[ERR] .NET location: /usr/share/dotnet
[ERR] The following frameworks were found:
[ERR]   10.0.14 at [/usr/share/dotnet/shared/Microsoft.NETCore.App]
```

The .NET host's default roll-forward policy won't bridge a major-version gap
on its own. Fix it by allowing roll-forward to whatever major version is
installed:

```bash
export DOTNET_ROLL_FORWARD=LatestMajor
```

Add that to your shell config (e.g. `~/.config/fish/config.fish` or
`~/.bashrc`) so it's always set, rather than exporting it per session.

## Build

CMake lives in `build-tools/linux/CMakeLists.txt`.

| Preset | Toolchain | Configuration |
|---|---|---|
| `linux-clangcl-debug` | Clang-CL cross-compiler | Debug |
| `linux-clangcl-release` | Clang-CL cross-compiler | Release |

Quick build:

```sh
./build-helper cmake release   # or: debug
```

`./build-helper cmake` with no shortcut forwards every argument straight to
the real `cmake` CLI (run with `build-tools/linux` as the working
directory), or run CMake directly from that directory:

```sh
./build-helper cmake --preset linux-clangcl-release
./build-helper cmake --build --preset linux-clangcl-release

# equivalent, run directly:
cd build-tools/linux
cmake --preset linux-clangcl-release
cmake --build --preset linux-clangcl-release
```

The default build includes the enabled project targets. Individual targets
can also be built (from the repo root — the preset's `binaryDir` already
resolves to `build/<preset>` there):

```sh
cmake --build build/linux-clangcl-release --target SexLabUtil   # SKSE plugin
cmake --build build/linux-clangcl-release --target papyrus      # Papyrus scripts
cmake --build build/linux-clangcl-release --target SexLab.esm   # Spriggit plugin
```

To disable components, pass the corresponding CMake option during
configuration:

```sh
cmake --preset linux-clangcl-release -DBUILD_PAPYRUS=OFF -DBUILD_SPRIGGIT=OFF
```

| Option | Default | Description |
|---|---|---|
| `BUILD_DLL` | `ON` | Build the SexLabUtil SKSE plugin |
| `BUILD_PAPYRUS` | `ON` | Compile the Papyrus scripts |
| `BUILD_SPRIGGIT` | `ON` | Build `SexLab.esm` from its Spriggit source |
| `BUILD_ASSETS` | `ON` | Install non-code assets (meshes, sounds, interface, ...) |
| `AUTO_INSTALL` | `OFF` | Install automatically after a successful build (requires `INSTALL_PATH`) |

After editing the generated `SexLab.esm` in an editor, serialize it back
into the Spriggit source tree:

```sh
cmake --build build/linux-clangcl-release --target serialize
```

The `serialize` target uses the configured Spriggit source and the build
directory's generated ESM. It does not serialize an ESM from an arbitrary
installation directory.

Create the distributable ZIP with CPack after building:

```sh
cpack --config build/linux-clangcl-release/CPackConfig.cmake
```

The archive is generated in the build directory. CPack uses the project
version in the package filename.

## Troubleshooting

- **`duplicate symbol` errors from `lld-link` involving `cmake_pch.cxx.obj`**
  — a free function is *defined* (not just declared) in a header included
  from multiple translation units, without `inline`. Every function body
  that lives in a header and is included by more than one `.cpp` file needs
  `inline` (or to move into a single `.cpp` file) to avoid an ODR
  violation — this is a real bug regardless of platform, just one that
  `lld-link` catches more strictly than `link.exe` sometimes does.
- **Install step fails with `file cannot create directory: /usr/local/...`**
  even though `INSTALL_PATH` is set in `.env` — your build directory's
  `CMakeCache.txt` already has a stale `CMAKE_INSTALL_PREFIX` from an
  earlier configure (the auto-detection of `INSTALL_PATH` only overrides it
  the *first* time a build directory is configured). Reconfigure with an
  explicit override instead of wiping the whole build directory (which would
  force a full rebuild):

  ```sh
  cmake --preset linux-clangcl-release -DCMAKE_INSTALL_PREFIX=<your INSTALL_PATH>
  cmake --build --preset linux-clangcl-release
  ```
