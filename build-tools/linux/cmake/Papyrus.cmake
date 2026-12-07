# Design: CMake resolves include directories and decides *what* to build;
# a small Python helper script (scripts/papyrus_compile.py) does the actual
# compiler invocation + pex anonymization.

#if <dir> doesn't exist, but swapping its last two path components between ".../Source/Scripts" and ".../Scripts/Source" does exist, use that instead.
function(_papyrus_swap_source_scripts DIR OUT_VAR)
    if(EXISTS "${DIR}")
        set(${OUT_VAR} "${DIR}" PARENT_SCOPE)
        return()
    endif()

    get_filename_component(_last "${DIR}" NAME)
    get_filename_component(_parent_dir "${DIR}" DIRECTORY)
    get_filename_component(_second_last "${_parent_dir}" NAME)
    get_filename_component(_grandparent_dir "${_parent_dir}" DIRECTORY)

    string(TOLOWER "${_last}" _last_lower)
    string(TOLOWER "${_second_last}" _second_last_lower)

    set(_swapped "")
    if(_last_lower STREQUAL "source" AND _second_last_lower STREQUAL "scripts")
        set(_swapped "${_grandparent_dir}/${_last}/${_second_last}")
    elseif(_last_lower STREQUAL "scripts" AND _second_last_lower STREQUAL "source")
        set(_swapped "${_grandparent_dir}/${_last}/${_second_last}")
    endif()

    if(_swapped AND EXISTS "${_swapped}")
        message(STATUS "Papyrus: swapping include \"${DIR}\" to \"${_swapped}\"")
        set(${OUT_VAR} "${_swapped}" PARENT_SCOPE)
    else()
        message(WARNING "Papyrus: include dir \"${DIR}\" does not exist")
        set(${OUT_VAR} "${DIR}" PARENT_SCOPE)
    endif()
endfunction()


# Normalizes each dir to an absolute path and applies _papyrus_swap_source_scripts to it.
function(papyrus_resolve_includedirs OUT_VAR)
    set(_resolved "")
    foreach(_dir IN LISTS ARGN)
        get_filename_component(_abs "${_dir}" ABSOLUTE BASE_DIR "${SEXLAB_ROOT}")
        _papyrus_swap_source_scripts("${_abs}" _abs)
        list(APPEND _resolved "${_abs}")
    endforeach()
    set(${OUT_VAR} "${_resolved}" PARENT_SCOPE)
endfunction()

# add_papyrus_target(<target_name>
#     SOURCES <file.psc> [<file.psc> ...]
#     INCLUDE_DIRS <dir> [<dir> ...]
#     OUTPUT_DIR <dir>
#     [FLAGS <flags-file-name>]            # default: TESV_Papyrus_Flags.flg
#     [NO_OPTIMIZE] [NO_ANONYMIZE]
#     [INSTALL_SCRIPTS_DESTINATION <dir>]  # default: Source/Scripts
#     [INSTALL_PEX_DESTINATION <dir>]      # default: Scripts
# )
function(add_papyrus_target TARGET_NAME)
    cmake_parse_arguments(PAPYRUS "NO_OPTIMIZE;NO_ANONYMIZE"
        "OUTPUT_DIR;FLAGS;INSTALL_SCRIPTS_DESTINATION;INSTALL_PEX_DESTINATION"
        "SOURCES;INCLUDE_DIRS" ${ARGN})

    find_package(Python3 COMPONENTS Interpreter)
    if(NOT Python3_Interpreter_FOUND)
        message(WARNING "papyrus: Python3 not found; the '${TARGET_NAME}' target will fail if built.")
    endif()

    if(NOT PAPYRUS_FLAGS)
        set(PAPYRUS_FLAGS "TESV_Papyrus_Flags.flg")
    endif()
    if(NOT PAPYRUS_INSTALL_SCRIPTS_DESTINATION)
        set(PAPYRUS_INSTALL_SCRIPTS_DESTINATION "Source/Scripts")
    endif()
    if(NOT PAPYRUS_INSTALL_PEX_DESTINATION)
        set(PAPYRUS_INSTALL_PEX_DESTINATION "Scripts")
    endif()

    find_program(PAPYRUS_COMPILER_EXECUTABLE
        NAMES "PapyrusCompiler" "PapyrusCompiler.exe"
        HINTS
            "${PAPYRUS_PATH}"
            "$ENV{PAPYRUS_PATH}"
            "${XSE_TES5_GAME_PATH}/Papyrus Compiler"
            "$ENV{XSE_TES5_GAME_PATH}/Papyrus Compiler"
        DOC "Path to PapyrusCompiler.exe (set PAPYRUS_PATH if not auto-detected)"
    )

    file(MAKE_DIRECTORY "${PAPYRUS_OUTPUT_DIR}")

    set(_pex_files "")
    foreach(_source IN LISTS PAPYRUS_SOURCES)
        get_filename_component(_basename "${_source}" NAME_WE)
        set(_pex "${PAPYRUS_OUTPUT_DIR}/${_basename}.pex")

        set(_cmd "${Python3_EXECUTABLE}" "${SEXLAB_ROOT}/scripts/papyrus_compile.py"
            --source "${_source}"
            --outdir "${PAPYRUS_OUTPUT_DIR}"
            --flags "${PAPYRUS_FLAGS}")
        if(PAPYRUS_COMPILER_EXECUTABLE)
            list(APPEND _cmd --compiler "${PAPYRUS_COMPILER_EXECUTABLE}")
        endif()
        foreach(_inc IN LISTS PAPYRUS_INCLUDE_DIRS)
            list(APPEND _cmd --include "${_inc}")
        endforeach()
        if(PAPYRUS_NO_OPTIMIZE)
            list(APPEND _cmd --no-optimize)
        endif()
        if(PAPYRUS_NO_ANONYMIZE)
            list(APPEND _cmd --no-anonymize)
        endif()

        add_custom_command(
            OUTPUT "${_pex}"
            COMMAND ${_cmd}
            DEPENDS "${_source}" "${SEXLAB_ROOT}/scripts/papyrus_compile.py"
            WORKING_DIRECTORY "${SEXLAB_ROOT}"
            COMMENT "Compiling Papyrus script ${_source}"
            VERBATIM
        )
        list(APPEND _pex_files "${_pex}")

        install(FILES "${_source}" DESTINATION "${PAPYRUS_INSTALL_SCRIPTS_DESTINATION}")
        install(FILES "${_pex}" DESTINATION "${PAPYRUS_INSTALL_PEX_DESTINATION}")
    endforeach()

    add_custom_target(${TARGET_NAME} ALL DEPENDS ${_pex_files})

    if(NOT PAPYRUS_COMPILER_EXECUTABLE)
        message(WARNING "papyrus: PapyrusCompiler not found; set -DPAPYRUS_PATH=<dir> "
            "or $ENV{PAPYRUS_PATH}. The '${TARGET_NAME}' target will fail if built.")
    endif()
    if(NOT XSE_TES5_MODS_PATH AND NOT "$ENV{XSE_TES5_MODS_PATH}")
        message(WARNING "papyrus_include is not defined (set -DPAPYRUS_INCLUDE=... or XSE_TES5_MODS_PATH)")
    endif()
    if(NOT XSE_TES5_GAME_PATH AND NOT "$ENV{XSE_TES5_GAME_PATH}")
        message(WARNING "papyrus_gamesource is not defined (set -DPAPYRUS_GAMESOURCE=... or XSE_TES5_GAME_PATH)")
    endif()
endfunction()
