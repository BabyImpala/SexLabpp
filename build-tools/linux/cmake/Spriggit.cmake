# Builds SexLab.esm from its human-readable Spriggit source (res/SexLab.esm)
# via Spriggit.CLI. CMake resolves *what* to build (reads the spriggit meta
# file at configure time to learn the output .esm's name), and spriggit_tool.py
# does the actual tool invocation.

function(add_spriggit_esm TARGET_NAME)
    cmake_parse_arguments(SPRIGGIT "" "SRCDIR;OUTPUT_DIR" "" ${ARGN})

    find_package(Python3 COMPONENTS Interpreter)
    if(NOT Python3_Interpreter_FOUND)
        message(WARNING "spriggit: Python3 not found; '${TARGET_NAME}' target disabled")
        return()
    endif()

    find_program(SPRIGGIT_CLI_EXECUTABLE
        NAMES "Spriggit.CLI" "Spriggit.CLI.exe"
        HINTS "${SPRIGGIT_PATH}" "$ENV{SPRIGGIT_PATH}"
        DOC "Path to Spriggit.CLI (set SPRIGGIT_PATH if not auto-detected)"
    )

    if(NOT SPRIGGIT_CLI_EXECUTABLE)
        message(WARNING "spriggit: Spriggit.CLI not found; set -DSPRIGGIT_PATH=<dir> "
            "or $ENV{SPRIGGIT_PATH}. The '${TARGET_NAME}' target will fail if built.")
        return()
    endif()

    execute_process(
        COMMAND "${Python3_EXECUTABLE}" "${SEXLAB_ROOT}/scripts/spriggit_tool.py"
                meta --srcdir "${SPRIGGIT_SRCDIR}"
        WORKING_DIRECTORY "${SEXLAB_ROOT}"
        OUTPUT_VARIABLE _meta_json
        RESULT_VARIABLE _meta_result
    )
    if(NOT _meta_result EQUAL 0)
        message(WARNING "spriggit: failed to load meta from ${SPRIGGIT_SRCDIR}; "
            "'${TARGET_NAME}' target disabled")
        return()
    endif()

    string(JSON _mod_key GET "${_meta_json}" "ModKey")

    file(MAKE_DIRECTORY "${SPRIGGIT_OUTPUT_DIR}")
    set(_esm "${SPRIGGIT_OUTPUT_DIR}/${_mod_key}")

    file(GLOB_RECURSE _srcdir_files "${SPRIGGIT_SRCDIR}/*")

    add_custom_command(
        OUTPUT "${_esm}"
        COMMAND "${Python3_EXECUTABLE}" "${SEXLAB_ROOT}/scripts/spriggit_tool.py"
                deserialize --spriggit "${SPRIGGIT_CLI_EXECUTABLE}"
                --srcdir "${SPRIGGIT_SRCDIR}" --outfile "${_esm}"
        DEPENDS ${_srcdir_files} "${SEXLAB_ROOT}/scripts/spriggit_tool.py"
        WORKING_DIRECTORY "${SEXLAB_ROOT}"
        COMMENT "Deserializing ${SPRIGGIT_SRCDIR} -> ${_esm}"
        VERBATIM
    )
    add_custom_target(${TARGET_NAME} ALL DEPENDS "${_esm}")
    install(FILES "${_esm}" DESTINATION .)

    # Developer convenience: `cmake --build <dir> --target serialize`
    # exports in-game edits made to the compiled .esm back to source form,
    # Only the build-dir (not installed) .esm is supported.
    if(NOT TARGET serialize)
        add_custom_target(serialize
            COMMAND "${Python3_EXECUTABLE}" "${SEXLAB_ROOT}/scripts/spriggit_tool.py"
                    serialize --spriggit "${SPRIGGIT_CLI_EXECUTABLE}"
                    --srcdir "${SPRIGGIT_SRCDIR}" --esm-dir "${SPRIGGIT_OUTPUT_DIR}"
            WORKING_DIRECTORY "${SEXLAB_ROOT}"
            COMMENT "Serializing ${_esm} -> ${SPRIGGIT_SRCDIR}"
            VERBATIM
        )
    endif()
endfunction()
