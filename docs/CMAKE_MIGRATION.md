# xmake -> CMake migration notes

## Design decisions worth knowing about

- **CommonLibSSE-NG is still a vendored git submodule**, consumed via
  `add_subdirectory`, the same pattern as its own
  `test_consumer_live/CMakeLists.txt`. Because of that, vcpkg manifest
  mode only ever reads the *root* `vcpkg.json` -- so it lists
  CommonLibSSE-NG's own dependencies (commonlib-shared, directxtk, spdlog,
  xbyak, ...) alongside SexLabUtil's (yaml-cpp, glaze, simpleini, glm,
  eigen3, magic-enum). If CommonLibSSE-NG's dependencies ever change
  upstream, this file needs updating by hand.

- **CMakePresets.json `include`s CommonLibSSE-NG's own presets** rather
  than duplicating its compiler-flag lists. One subtlety: the `${sourceDir}`
  preset macro always means *this directory* (`build-tools/linux/`, where
  `CMakeLists.txt`/`CMakePresets.json` live), not the actual project root
  -- so the inherited `packaging-vcpkg-linux-clangcl` preset's
  overlay-triplet/port/toolchain paths, and `binaryDir`, are explicitly
  re-pointed at `${sourceDir}/../../lib/CommonLibSSE-NG/...` and
  `${sourceDir}/../../build/...` in our own presets.

- **`CMakeLists.txt` lives in `build-tools/linux/`, two directories below
  the real project root** (`src/`, `lib/`, `dist/`, `scripts/`, `docs/`,
  `.env`, ...). `CMakeLists.txt` computes that root once into a
  `SEXLAB_ROOT` variable and uses it (instead of `CMAKE_SOURCE_DIR`) for
  every path outside `build-tools/linux/` itself; the `cmake/*.cmake`
  helper modules (`DotEnv`, `Papyrus`, `Spriggit`) rely on `SEXLAB_ROOT`
  being set by the caller rather than computing it themselves.
