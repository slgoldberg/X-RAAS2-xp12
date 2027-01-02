# ==============================================================================
# SyncSubmodules.cmake -- Self-Healing Recursive Submodule Sync (ImgWindow/ImGee)
# ==============================================================================
# Invoked automatically at CMake configure time AND as a pre-build step before
# compiling plugin targets (and callable directly via `sync_submodules`).
#
# Fast path (~15ms, zero network): when `git submodule status --recursive` shows
# every submodule already matches the commit pinned by the repository index,
# exits 0 without touching any files.
#
# Sync path: when any submodule is uninitialized ('-') or out of date ('+', e.g.
# after a plain `git pull` without `--recursive`), verifies that submodule trees
# have no uncommitted local edits and runs `git submodule update --init --recursive`.
# ==============================================================================

if(NOT REPO_ROOT OR NOT EXISTS "${REPO_ROOT}/.git")
    return()
endif()

if(NOT GIT_EXECUTABLE)
    find_program(GIT_EXECUTABLE git)
endif()
if(NOT GIT_EXECUTABLE)
    return()
endif()

# Inspect recursive submodule status (fast local check, no network I/O).
execute_process(
    COMMAND "${GIT_EXECUTABLE}" -c safe.directory=* submodule status --recursive
    WORKING_DIRECTORY "${REPO_ROOT}"
    RESULT_VARIABLE _sub_rc
    OUTPUT_VARIABLE _sub_out
    ERROR_VARIABLE _sub_err
    OUTPUT_STRIP_TRAILING_WHITESPACE
)

if(NOT _sub_rc EQUAL 0)
    # Fallback without `-c safe.directory=*` for very old git versions (< 2.35.2).
    execute_process(
        COMMAND "${GIT_EXECUTABLE}" submodule status --recursive
        WORKING_DIRECTORY "${REPO_ROOT}"
        RESULT_VARIABLE _sub_rc
        OUTPUT_VARIABLE _sub_out
        ERROR_VARIABLE _sub_err
        OUTPUT_STRIP_TRAILING_WHITESPACE
    )
    if(NOT _sub_rc EQUAL 0)
        message(WARNING "[ImgWindow] Could not check git submodule status: ${_sub_err}")
        return()
    endif()
endif()

set(_needs_sync FALSE)
if(_sub_out)
    string(REPLACE "\r\n" "\n" _sub_lines "${_sub_out}")
    string(REPLACE "\n" ";" _sub_list "${_sub_lines}")
    foreach(_line IN LISTS _sub_list)
        if(_line MATCHES "^[-+]")
            set(_needs_sync TRUE)
            break()
        endif()
    endforeach()
endif()

if(NOT _needs_sync)
    return()
endif()

# Safety check: never overwrite uncommitted local edits inside ImgWindow or ImGee.
set(_check_dirs "${REPO_ROOT}/src/ImgWindow" "${REPO_ROOT}/src/ImgWindow/contrib/ImGee")
foreach(_dir IN LISTS _check_dirs)
    if(EXISTS "${_dir}/.git")
        execute_process(
            COMMAND "${GIT_EXECUTABLE}" -c safe.directory=* status --porcelain --ignore-submodules=all
            WORKING_DIRECTORY "${_dir}"
            RESULT_VARIABLE _dirty_rc
            OUTPUT_VARIABLE _dirty_out
            ERROR_QUIET
            OUTPUT_STRIP_TRAILING_WHITESPACE
        )
        if(_dirty_rc EQUAL 0 AND NOT "${_dirty_out}" STREQUAL "")
            message(WARNING "[ImgWindow] Uncommitted local edits detected in ${_dir} -- skipping automatic submodule sync.")
            return()
        endif()
    endif()
endforeach()

message(STATUS "[ImgWindow] Submodule missing or out of date with pinned commit -- running 'git submodule update --init --recursive' (pass -DIMGWINDOW_AUTO_SYNC_SUBMODULES=OFF to disable)...")
execute_process(
    COMMAND "${GIT_EXECUTABLE}" -c safe.directory=* submodule update --init --recursive
    WORKING_DIRECTORY "${REPO_ROOT}"
    RESULT_VARIABLE _upd_rc
)
if(NOT _upd_rc EQUAL 0)
    execute_process(
        COMMAND "${GIT_EXECUTABLE}" submodule update --init --recursive
        WORKING_DIRECTORY "${REPO_ROOT}"
        RESULT_VARIABLE _upd_rc
    )
endif()

if(NOT _upd_rc EQUAL 0)
    if(NOT EXISTS "${REPO_ROOT}/src/ImgWindow/ImgWindow.h" OR NOT EXISTS "${REPO_ROOT}/src/ImgWindow/contrib/ImGee/imgee.h")
        message(FATAL_ERROR "[ImgWindow] Submodule sync failed and required headers are missing. Please run 'git submodule update --init --recursive' manually.")
    else()
        message(WARNING "[ImgWindow] Automatic submodule sync failed (offline?). Building with currently checked-out submodule commits; run 'git submodule update --init --recursive' when online.")
    endif()
else()
    message(STATUS "[ImgWindow] Submodules synced cleanly to pinned commits.")
endif()
