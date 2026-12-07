# Loads KEY=VALUE pairs from a `.env` file into the process environment,
# so later `$ENV{...}` lookups and cache-variable defaults can see them.

# This only needs to run once per configure.
function(dotenv_load)
    if(DEFINED CACHE{_DOTENV_LOADED})
        return()
    endif()

    set(_dotenv_file "${SEXLAB_ROOT}/.env")
    if(DEFINED DOTENV_FILE)
        set(_dotenv_file "${DOTENV_FILE}")
    endif()

    if(EXISTS "${_dotenv_file}")
        file(STRINGS "${_dotenv_file}" _dotenv_lines)
        foreach(_line IN LISTS _dotenv_lines)
            if(_line MATCHES "^([A-Za-z0-9_]+)[ \t]*=[ \t]*(.*)$")
                set(_key "${CMAKE_MATCH_1}")
                set(_val "${CMAKE_MATCH_2}")
                string(STRIP "${_val}" _val)
                string(REGEX REPLACE "^'(.*)'$" "\\1" _val "${_val}")
                string(REGEX REPLACE "^\"(.*)\"$" "\\1" _val "${_val}")
                string(TOUPPER "${_key}" _key)
                if(NOT DEFINED ENV{${_key}} OR "$ENV{${_key}}" STREQUAL "")
                    set(ENV{${_key}} "${_val}")
                endif()
            endif()
        endforeach()
    endif()

    set(_DOTENV_LOADED TRUE CACHE INTERNAL "")
endfunction()

# If <cache_var> has not already been set (e.g. on the command line), default it from $ENV{<ENV_VAR>}, optionally joined with PATH_SUFFIX.
function(dotenv_default CACHE_VAR ENV_VAR)
    cmake_parse_arguments(ARG "" "PATH_SUFFIX" "" ${ARGN})

    if(DEFINED CACHE{${CACHE_VAR}} AND NOT "${${CACHE_VAR}}" STREQUAL "")
        return()
    endif()

    if(DEFINED ENV{${ENV_VAR}} AND NOT "$ENV{${ENV_VAR}}" STREQUAL "")
        set(_value "$ENV{${ENV_VAR}}")
        if(ARG_PATH_SUFFIX)
            set(_value "${_value}/${ARG_PATH_SUFFIX}")
        endif()
        set(${CACHE_VAR} "${_value}" CACHE STRING "" FORCE)
    endif()
endfunction()
