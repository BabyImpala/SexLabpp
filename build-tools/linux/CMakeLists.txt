cmake_minimum_required(VERSION 3.23.0)

project(SexLabUtil
    VERSION 2.19.0
    LANGUAGES CXX
)

list(APPEND CMAKE_MODULE_PATH "${CMAKE_SOURCE_DIR}/cmake")

# CMakeLists.txt lives in build-tools/linux/;
# the actual project root (with src/, lib/, dist/, scripts/, docs/, .env, ...) is two directories up.
get_filename_component(SEXLAB_ROOT "${CMAKE_SOURCE_DIR}/../.." ABSOLUTE)
include(DotEnv)
include(Papyrus)
include(Spriggit)

dotenv_load()

# -----------------------------------------------------------------------
# Options
# -----------------------------------------------------------------------
option(BUILD_DLL "Build the SexLabUtil SKSE plugin" ON)
option(BUILD_PAPYRUS "Compile the Papyrus scripts" ON)
option(BUILD_SPRIGGIT "Build SexLab.esm from its Spriggit source" ON)
option(BUILD_ASSETS "Install non-code assets (meshes, sounds, interface, ...)" ON)

if(NOT DEFINED CACHE{AUTO_INSTALL} AND NOT "$ENV{AUTO_INSTALL}" STREQUAL "")
    if("$ENV{AUTO_INSTALL}")
        set(AUTO_INSTALL ON CACHE BOOL "Install automatically after a successful build (requires INSTALL_PATH)")
    else()
        set(AUTO_INSTALL OFF CACHE BOOL "Install automatically after a successful build (requires INSTALL_PATH)")
    endif()
endif()
option(AUTO_INSTALL "Install automatically after a successful build (requires INSTALL_PATH)" OFF)

# -----------------------------------------------------------------------
# Path configuration. Each is a normal cache variable that can be set with
# -D on the command line, and otherwise defaults from the matching
# environment variable (directly, or loaded from a `.env` file -- see
# .env.example).
# -----------------------------------------------------------------------
set(XSE_TES5_MODS_PATH "" CACHE PATH "Path to MO2 mods directory")
set(XSE_TES5_GAME_PATH "" CACHE PATH "Path to SkyrimSE game directory")
dotenv_default(XSE_TES5_MODS_PATH XSE_TES5_MODS_PATH)
dotenv_default(XSE_TES5_GAME_PATH XSE_TES5_GAME_PATH)

set(SPRIGGIT_PATH "" CACHE PATH "Path to Spriggit.CLI")
dotenv_default(SPRIGGIT_PATH SPRIGGIT_PATH)

set(PAPYRUS_PATH "" CACHE PATH "Path to the Papyrus Compiler directory")
dotenv_default(PAPYRUS_PATH PAPYRUS_PATH)
dotenv_default(PAPYRUS_PATH XSE_TES5_GAME_PATH PATH_SUFFIX "Papyrus Compiler")

set(INSTALL_PATH "" CACHE PATH "Installation path, e.g. a mod manager's dev-mod directory")
dotenv_default(INSTALL_PATH INSTALL_PATH)
dotenv_default(INSTALL_PATH XSE_TES5_MODS_PATH PATH_SUFFIX "SL-Dev")
if(INSTALL_PATH AND CMAKE_INSTALL_PREFIX_INITIALIZED_TO_DEFAULT)
    set(CMAKE_INSTALL_PREFIX "${INSTALL_PATH}" CACHE PATH "" FORCE)
endif()

set(PAPYRUS_INCLUDE "" CACHE PATH "Path to papyrus include directories")
dotenv_default(PAPYRUS_INCLUDE PAPYRUS_INCLUDE)
dotenv_default(PAPYRUS_INCLUDE XSE_TES5_MODS_PATH)
set(PAPYRUS_GAMESOURCE "" CACHE PATH "Path to the directory containing the game's Source\\Scripts")
dotenv_default(PAPYRUS_GAMESOURCE PAPYRUS_GAMESOURCE)
dotenv_default(PAPYRUS_GAMESOURCE XSE_TES5_GAME_PATH PATH_SUFFIX "Data")

# -----------------------------------------------------------------------
# Global compiler configuration
# -----------------------------------------------------------------------
set(CMAKE_CXX_STANDARD 23)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

# Note: most of the actual warning/ABI flags (/W4 /WX /permissive- etc, and
# all the clang-cl -Wno-... exceptions needed to compile CommonLibSSE-NG)
# come from CMakePresets.json, which reuses CommonLibSSE-NG's own
# compiler-msvc/compiler-clang-cl/compiler-linux-clangcl presets via
# CMAKE_CXX_FLAGS. They apply to every target in this build.

set(CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>DLL")
add_compile_definitions(_ITERATOR_DEBUG_LEVEL=0)
add_compile_definitions(
    $<$<CONFIG:Debug>:DEBUG>
    $<$<CONFIG:RelWithDebInfo>:DEBUG>
)

set(_sexlab_cl_style FALSE)
if(MSVC OR CMAKE_CXX_COMPILER_FRONTEND_VARIANT STREQUAL "MSVC")
    set(_sexlab_cl_style TRUE)
endif()

# xmake's set_symbols("debug") for Release was project-wide (so CommonLibSSE-NG's
# own object files keep debug info too, even though they're statically linked into
# our plugin) -- apply it here, before add_subdirectory, rather than only on our
# own target below.
if(_sexlab_cl_style)
    add_compile_options($<$<CONFIG:Release>:/Zi>)
    add_link_options($<$<CONFIG:Release>:/DEBUG> $<$<CONFIG:Release>:/OPT:REF> $<$<CONFIG:Release>:/OPT:ICF>)
endif()

# -----------------------------------------------------------------------
# CommonLibSSE-NG (vendored submodule, consumed via add_subdirectory)
# -----------------------------------------------------------------------
set(BUILD_TESTS OFF CACHE BOOL "Disable CommonLibSSE-NG's own test suite" FORCE)

add_subdirectory("${SEXLAB_ROOT}/lib/CommonLibSSE-NG" CommonLibSSE-NG EXCLUDE_FROM_ALL)
get_target_property(COMMONLIB_SRC_DIR CommonLibSSE SOURCE_DIR)
include("${COMMONLIB_SRC_DIR}/cmake/CommonLibSSE.cmake")

# -----------------------------------------------------------------------
# SexLabUtil plugin
# -----------------------------------------------------------------------
if(BUILD_DLL)
    file(GLOB_RECURSE SEXLAB_SOURCES CONFIGURE_DEPENDS "${SEXLAB_ROOT}/src/*.cpp")
    file(GLOB_RECURSE SEXLAB_HEADERS CONFIGURE_DEPENDS "${SEXLAB_ROOT}/src/*.h")

    add_commonlibsse_plugin(${PROJECT_NAME}
        AUTHOR "Scrab"
        SOURCES ${SEXLAB_SOURCES} ${SEXLAB_HEADERS}
    )

    target_include_directories(${PROJECT_NAME} PRIVATE
        "${SEXLAB_ROOT}/src"
    )
    target_include_directories(${PROJECT_NAME} SYSTEM PRIVATE
        "${SEXLAB_ROOT}/lib/ImGui"
    )
    target_precompile_headers(${PROJECT_NAME} PRIVATE "${SEXLAB_ROOT}/src/PCH.h")
    # clang 23.1.5 crashes (ASTReader / StmtProfile) when instantiating glz::format_error
    # on top of the precompiled header in this TU; compile it without the PCH instead.
    set_source_files_properties("${SEXLAB_ROOT}/src/Registry/Define/Expression.cpp"
        PROPERTIES SKIP_PRECOMPILE_HEADERS ON)
    target_compile_definitions(${PROJECT_NAME} PRIVATE
        _SILENCE_CXX17_CODECVT_HEADER_DEPRECATION_WARNING
    )

    find_package(yaml-cpp CONFIG REQUIRED)
    find_package(magic_enum CONFIG REQUIRED)
    find_package(glaze CONFIG REQUIRED)
    find_package(SimpleIni CONFIG REQUIRED)
    find_package(glm CONFIG REQUIRED)
    find_package(Eigen3 CONFIG REQUIRED)

    target_link_libraries(${PROJECT_NAME} PRIVATE
        yaml-cpp::yaml-cpp
        magic_enum::magic_enum
        glaze::glaze
        SimpleIni::SimpleIni
        glm::glm
        Eigen3::Eigen
    )

    if(_sexlab_cl_style)
        target_compile_options(${PROJECT_NAME} PRIVATE
            /cgthreads4
            /diagnostics:caret
            /external:W0
            /fp:contract
            /fp:except-
            /guard:cf-
            /Zc:enumTypes
            /Zc:preprocessor
            /Zc:templateScope
            /utf-8
            /we4715   # not all control paths return a value -> error
            /wd4068   # unknown pragma
            /wd4099   # struct/class mismatch
            /wd4201   # nameless struct/union
            /wd4265   # non-virtual dtor on class with virtual functions
        )
        target_compile_options(${PROJECT_NAME} PRIVATE
            $<$<CONFIG:Debug>:/bigobj>
            $<$<CONFIG:Release>:/Zc:inline>
            $<$<CONFIG:Release>:/JMC->
            $<$<CONFIG:Release>:/Ob3>
            # Force a .pdb for Release too (xmake's set_symbols("debug")),
            # so crash logs can still be symbolicated.
            $<$<CONFIG:Release>:/Zi>
        )
        # Clang-only warning relaxations (MSVC doesn't emit these)
        target_compile_options(${PROJECT_NAME} PRIVATE
            $<$<CXX_COMPILER_ID:Clang>:-Wno-sign-compare>
            $<$<CXX_COMPILER_ID:Clang>:-Wno-logical-op-parentheses>
            $<$<CXX_COMPILER_ID:Clang>:-Wno-invalid-noreturn>
            $<$<CXX_COMPILER_ID:Clang>:-Wno-tautological-constant-out-of-range-compare>
        )
        target_link_options(${PROJECT_NAME} PRIVATE
            $<$<CONFIG:Release>:/DEBUG>
            $<$<CONFIG:Release>:/OPT:REF>
            $<$<CONFIG:Release>:/OPT:ICF>
        )
    endif()

    find_package(Python3 COMPONENTS Interpreter)

    # Regenerate dist/SKSE/Plugins/SexLab.ini from src/UserData/config.def, then
    # stage the plugin + ini next to the rest of dist/ for in-place dev testing.
    if(Python3_Interpreter_FOUND)
        add_custom_command(TARGET ${PROJECT_NAME} POST_BUILD
            COMMAND "${Python3_EXECUTABLE}" "${SEXLAB_ROOT}/scripts/generate_config.py"
            WORKING_DIRECTORY "${SEXLAB_ROOT}"
            COMMENT "Generating dist/SKSE/Plugins/SexLab.ini"
            VERBATIM
        )
    else()
        message(WARNING "Python3 not found; skipping SexLab.ini generation")
    endif()

    add_custom_command(TARGET ${PROJECT_NAME} POST_BUILD
        COMMAND "${CMAKE_COMMAND}" -E make_directory "${SEXLAB_ROOT}/dist/SKSE/Plugins"
        COMMAND "${CMAKE_COMMAND}" -E copy_if_different "$<TARGET_FILE:${PROJECT_NAME}>" "${SEXLAB_ROOT}/dist/SKSE/Plugins/"
        COMMAND "${CMAKE_COMMAND}" -E copy_if_different "$<TARGET_PDB_FILE:${PROJECT_NAME}>" "${SEXLAB_ROOT}/dist/SKSE/Plugins/"
        VERBATIM
    )

    install(TARGETS ${PROJECT_NAME}
        RUNTIME DESTINATION "SKSE/Plugins"
        LIBRARY DESTINATION "SKSE/Plugins"
    )
    install(FILES "$<TARGET_PDB_FILE:${PROJECT_NAME}>" DESTINATION "SKSE/Plugins" OPTIONAL)
    install(FILES "${SEXLAB_ROOT}/scripts/out/SexLab.ini" DESTINATION "SKSE/Plugins")

    install(FILES
        "${SEXLAB_ROOT}/LICENSE"
        "${SEXLAB_ROOT}/docs/NOTICE"
        "${SEXLAB_ROOT}/docs/EXCEPTIONS.md"
        DESTINATION "SexLab/Licenses"
    )
    install(FILES "${SEXLAB_ROOT}/docs/LICENSE-Apache-2.0.txt"
        DESTINATION "SexLab/Licenses/licenses"
    )
    install(FILES
        "${COMMONLIB_SRC_DIR}/COPYING.txt"
        "${COMMONLIB_SRC_DIR}/EXCEPTIONS.md"
        DESTINATION "SexLab/Licenses/CommonLibSSE-NG"
    )
    install(FILES "${COMMONLIB_SRC_DIR}/licenses/LICENSE-MIT.txt"
        DESTINATION "SexLab/Licenses/CommonLibSSE-NG"
    )
endif()

# -----------------------------------------------------------------------
# Papyrus scripts
# -----------------------------------------------------------------------
if(BUILD_PAPYRUS)
    file(GLOB PAPYRUS_SOURCES "${SEXLAB_ROOT}/dist/Source/Scripts/*.psc")

    papyrus_resolve_includedirs(PAPYRUS_INCLUDEDIRS
        "${SEXLAB_ROOT}/dist/Source/Scripts"
        "${PAPYRUS_INCLUDE}/SkyrimLovense/Source/Scripts"
        "${PAPYRUS_INCLUDE}/PapyrusUtil SE - Modders Scripting Utility Functions/Source/Scripts"
        "${PAPYRUS_INCLUDE}/SkyUI SDK/Source/Scripts"
        "${PAPYRUS_INCLUDE}/Race Menu Sources/Source/Scripts"
        "${PAPYRUS_INCLUDE}/Mfg-Fix-NG/Source/Scripts"
        "${PAPYRUS_INCLUDE}/VRIK Player Avatar/Source/Scripts"
        "${PAPYRUS_GAMESOURCE}/Source/Scripts"
    )

    add_papyrus_target(papyrus
        SOURCES ${PAPYRUS_SOURCES}
        INCLUDE_DIRS ${PAPYRUS_INCLUDEDIRS}
        OUTPUT_DIR "${SEXLAB_ROOT}/dist/Scripts"
    )
endif()

# -----------------------------------------------------------------------
# SexLab.esm (Spriggit)
# -----------------------------------------------------------------------
if(BUILD_SPRIGGIT)
    add_spriggit_esm("SexLab.esm"
        SRCDIR "${SEXLAB_ROOT}/res/SexLab.esm"
        OUTPUT_DIR "${SEXLAB_ROOT}/dist"
    )
endif()

# -----------------------------------------------------------------------
# Assets (non-code files shipped with the mod)
# -----------------------------------------------------------------------
if(BUILD_ASSETS)
    install(FILES "${SEXLAB_ROOT}/docs/Readme - SexLab Framework.txt" DESTINATION "SexLab/Licenses")

    install(DIRECTORY "${SEXLAB_ROOT}/dist/Interface/SexLab/" DESTINATION "Interface/SexLab")
    install(DIRECTORY "${SEXLAB_ROOT}/dist/Interface/Translations/" DESTINATION "Interface/Translations"
        FILES_MATCHING PATTERN "*.txt")
    install(DIRECTORY "${SEXLAB_ROOT}/dist/SKSE/CustomConsole/" DESTINATION "SKSE/CustomConsole"
        FILES_MATCHING PATTERN "*.yaml")
    install(DIRECTORY "${SEXLAB_ROOT}/dist/SKSE/Plugins/" DESTINATION "SKSE/Plugins"
        FILES_MATCHING PATTERN "*.ini")
    install(DIRECTORY "${SEXLAB_ROOT}/dist/SKSE/SexLab/" DESTINATION "SKSE/SexLab")
    install(DIRECTORY "${SEXLAB_ROOT}/dist/meshes/" DESTINATION "meshes")
    install(DIRECTORY "${SEXLAB_ROOT}/dist/textures/" DESTINATION "textures")
    install(DIRECTORY "${SEXLAB_ROOT}/dist/Sound/" DESTINATION "Sound")
endif()

# -----------------------------------------------------------------------
# Auto-install
# -----------------------------------------------------------------------
if(AUTO_INSTALL)
    add_custom_target(auto_install ALL
        COMMAND "${CMAKE_COMMAND}" --install "${CMAKE_BINARY_DIR}" --config "$<CONFIG>"
        COMMENT "Installing to ${CMAKE_INSTALL_PREFIX}"
        VERBATIM
    )
    foreach(_t IN ITEMS ${PROJECT_NAME} papyrus "SexLab.esm")
        if(TARGET ${_t})
            add_dependencies(auto_install ${_t})
        endif()
    endforeach()
endif()

# -----------------------------------------------------------------------
# Packaging (CPack)
#
# Produces a zip of everything installed above, one level down from
# CMAKE_INSTALL_PREFIX's usual root so it unpacks directly into a mod's
# own folder.
# -----------------------------------------------------------------------
set(CPACK_PACKAGE_NAME "SexLab Framework PPLUS")
set(CPACK_PACKAGE_FILE_NAME "SexLab Framework PPLUS - V${PROJECT_VERSION}")
set(CPACK_PACKAGE_VERSION "${PROJECT_VERSION}")
set(CPACK_GENERATOR "ZIP")
include(CPack)
