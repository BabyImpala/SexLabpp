# SexLab P+

A high performance and stability patch for SexLab for Skyrim SE.

![License](https://img.shields.io/badge/license-GPL--3.0--or--later-blue)
![Platform](https://img.shields.io/badge/platform-Skyrim%20SE-silver)

## Build Requirements
- [Clone the project](#clone-the-project)
- [Get build requirements](#build-requirements)
- [Get papyrus dependencies](#papyrus-dependencies)
- [Configure ENV paths](#configure-env-paths)
- [Build the project:](#build-the-project)
- [License](#license)

## Clone the project

```sh
git clone https://github.com/SLP-Community/SexLabpp.git
cd SexLabpp
git submodule update --init --recursive
```

## Build requirements

Required regardless of which build system you use:

- **Git** (including submodule support)
- **Python 3**
- **Microsoft .NET SDK** (required by Spriggit CLI)
- **Spriggit CLI**
- **SkyrimSE Papyrus Compiler**
- [Papyrus dependencies](#papyrus-dependencies)

Depending on your platform, a suitable compiler is also required:

| Platform | Build system | Location | Requirements |
|---|---|---|---|
| **Windows** | xmake | `build-tools/windows/` | xmake 3.0.0+ |
| **Linux** | CMake | `build-tools/linux/` | see [LINUX_BUILD.md](./docs/LINUX_BUILD.md) |

## Papyrus dependencies

The following source packages are required for Papyrus compilation:

- PapyrusUtil SE ( [Nexus][PU-Nexus] · [GitHub][PU-GitHub] )
- SkyUI SDK 5.1 ( [GitHub][SUI-GitHub] )
- RaceMenu (Modders Package) ( [Nexus][RM-Nexus] )
- MfgFix NG ( [Nexus][MFG-Nexus] · [GitHub][MFG-GitHub] )
- Skyrim Lovense ( [Nexus][SL-Nexus] · [GitHub][SL-GitHub] )
- VRIK Player Avatar ( [Nexus][VR-Nexus] )

## Configure ENV paths

Before building, provide the paths for Spriggit, PapyrusCompiler, papyrus sources, and SkyrimSE directory. The project can read these from environment variables or a local `.env` file.

1. Copy `.env.example` to `.env`.
2. Set the values for your local installation:

| Variable | Description | Default |
|---|---|---|
| `XSE_TES5_GAME_PATH` | SkyrimSE installation directory | — |
| `PAPYRUS_GAMESOURCE` | Skyrim `Data` directory containing `Source\Scripts` | `%XSE_TES5_GAME_PATH%\Data` |
| `PAPYRUS_PATH` | Directory containing `PapyrusCompiler.exe` | `%XSE_TES5_GAME_PATH%\Papyrus Compiler` |
| `XSE_TES5_MODS_PATH` | Mod Organizer 2 `mods` directory | — |
| `PAPYRUS_INCLUDE` | Papyrus dependency/include directory, commonly your Mod Organizer 2 `mods` directory | `%XSE_TES5_MODS_PATH%` |
| `INSTALL_PATH` | Installation path, e.g. a mod manager's dev-mod directory | `%XSE_TES5_MODS_PATH%\SL-Dev` |
| `SPRIGGIT_PATH` | Directory containing `Spriggit.CLI.exe` (or its full executable path, if supported by your setup) | — |
| `AUTO_INSTALL` | Install automatically after a successful build (`0`/`1`) | `0` |

## Build the project

The quickest way is the `build-helper` script in the project root: `./build-helper xmake ...` on Windows, or `./build-helper cmake ...` on Linux. It also forwards straight to the real CLI, so any option works exactly as it would calling the tool directly.

### Windows (xmake)

xmake (`build-tools/windows/xmake.lua`) is the primary build path on Windows. It builds with the default MSVC toolchain; pass `--toolchain=clang-cl` to `xmake f` to use Clang-CL instead.

xmake doesn't use named presets; instead, configure one of its built-in modes and build:

```sh
xmake f -m release   # or: debug, releasedbg
xmake
```

`./build-helper xmake release|debug` does this for you. `./build-helper xmake` with no shortcut forwards every argument straight to the real `xmake` CLI (run with `build-tools/windows` as the working directory):

```sh
./build-helper xmake f -m release
./build-helper xmake
```

Individual targets:

```sh
xmake build SexLabUtil   # SKSE plugin
xmake build papyrus      # Papyrus scripts
xmake build SexLab.esm   # Spriggit plugin
```

To disable components:

```sh
xmake f --build_papyrus=n --build_spriggit=n
xmake
```

Available options include `build_dll`, `build_papyrus`, `build_spriggit`, `build_assets`, and `auto_install`.

After editing the generated `SexLab.esm` in an editor, serialize it back into the Spriggit source tree:

```sh
xmake serialize
```

Create the distributable archive:

```sh
xmake package
```

## License

The native code is licensed under [GPL-3.0-or-later](./LICENSE) with the [Modding Exception and GPL-3.0 Linking Exception (with Corresponding Source)](./docs/EXCEPTIONS.md), matching the linked CommonLibSSE-NG dependency. These exceptions cover interoperation with Skyrim and linking with modding libraries such as SKSE and Windows; they also apply to this project's native code. See [NOTICE](./docs/NOTICE) for attribution and retained license notices, including the [prior Apache 2.0 license](./docs/LICENSE-Apache-2.0.txt).

Portions derived from the original SexLab (including Papyrus scripts and various assets) retain the Permissions terms in [Readme - SexLab Framework.txt](./docs/Readme%20-%20SexLab%20Framework.txt). Third-party code retains its own license notices.

Binary distributions must provide Corresponding Source as required by the GPL and the linking exception, including the exact CommonLibSSE-NG revision and the source for the parts of Modding Libraries used.

[PU-Nexus]: https://www.nexusmods.com/skyrimspecialedition/mods/13048
[PU-GitHub]: https://github.com/eeveelo/PapyrusUtil
[SUI-GitHub]: https://github.com/schlangster/skyui/wiki
[RM-Nexus]: https://www.nexusmods.com/skyrimspecialedition/mods/19080?tab=files&file_id=63518
[MFG-Nexus]: https://www.nexusmods.com/skyrimspecialedition/mods/133568
[MFG-GitHub]: https://github.com/KrisV-777/Mfg-Fix-NG
[SL-Nexus]: https://www.nexusmods.com/skyrimspecialedition/mods/133698
[SL-GitHub]: https://github.com/KrisV-777/Skyrim-Lovense
[UIX-Nexus]: https://www.nexusmods.com/skyrimspecialedition/mods/17561
[BAE-Nexus]: https://www.nexusmods.com/skyrimspecialedition/mods/974
[VR-Nexus]: https://www.nexusmods.com/skyrimspecialedition/mods/23416
