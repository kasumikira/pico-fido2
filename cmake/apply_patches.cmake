# Apply *.patch files from PATCH_DIR onto a copy of SRC_DIR under
# ${CMAKE_BINARY_DIR}/_patched/<NAME>/src while keeping upstream submodules clean.
# Reuse the prepared tree until its inputs change.

function(prepare_patched_src_tree PPS_NAME PPS_SRC_DIR PPS_PATCH_DIR PPS_OUT_VAR)
    set(_base_dir "${CMAKE_BINARY_DIR}/_patched/${PPS_NAME}")
    set(_out_src "${_base_dir}/src")
    set(_prepared_inputs "${_base_dir}/inputs")
    set(${PPS_OUT_VAR} "${_out_src}" PARENT_SCOPE)

    file(GLOB _patches CONFIGURE_DEPENDS "${PPS_PATCH_DIR}/*.patch")
    file(GLOB_RECURSE _orig_files CONFIGURE_DEPENDS "${PPS_SRC_DIR}/*")
    set(_inputs ${_orig_files} ${_patches})
    set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS ${_inputs})

    # The input list also detects added and removed files.
    if(IS_DIRECTORY "${_out_src}" AND EXISTS "${_prepared_inputs}")
        file(READ "${_prepared_inputs}" _previous_inputs)
        if(_previous_inputs STREQUAL _inputs)
            set(_current TRUE)
            foreach(_input IN LISTS _inputs)
                if("${_input}" IS_NEWER_THAN "${_prepared_inputs}")
                    set(_current FALSE)
                    break()
                endif()
            endforeach()
            if(_current)
                return()
            endif()
        endif()
    endif()

    find_program(PATCH_EXECUTABLE NAMES patch)
    if(NOT PATCH_EXECUTABLE)
        message(FATAL_ERROR "The 'patch' command is required to apply source patches.")
    endif()

    set(_stage_root "${_base_dir}_stage")
    set(_stage_src "${_stage_root}/src")

    file(REMOVE_RECURSE "${_stage_root}")
    file(MAKE_DIRECTORY "${_stage_src}")
    file(COPY "${PPS_SRC_DIR}/" DESTINATION "${_stage_src}")

    foreach(_patch IN LISTS _patches)
        get_filename_component(_patch_name "${_patch}" NAME)
        message(STATUS "Applying patch [${PPS_NAME}]: ${_patch_name}")
        execute_process(
            COMMAND "${PATCH_EXECUTABLE}" -p1 --batch --no-backup-if-mismatch -i "${_patch}"
            WORKING_DIRECTORY "${_stage_root}"
            RESULT_VARIABLE _patch_rc
            OUTPUT_VARIABLE _patch_out
            ERROR_VARIABLE _patch_err
        )
        if(NOT _patch_rc STREQUAL "0")
            message(FATAL_ERROR "Failed to apply patch '${_patch}' (exit ${_patch_rc}):\n${_patch_out}\n${_patch_err}")
        endif()
    endforeach()

    file(REMOVE "${_prepared_inputs}")
    file(MAKE_DIRECTORY "${_out_src}")
    file(GLOB_RECURSE _existing_out RELATIVE "${_out_src}" "${_out_src}/*")
    file(GLOB_RECURSE _staged_rel RELATIVE "${_stage_src}" "${_stage_src}/*")

    foreach(_rel IN LISTS _existing_out)
        if(NOT "${_rel}" IN_LIST _staged_rel)
            file(REMOVE "${_out_src}/${_rel}")
        endif()
    endforeach()

    foreach(_rel IN LISTS _staged_rel)
        set(_src_file "${_stage_src}/${_rel}")
        set(_dst_file "${_out_src}/${_rel}")
        if(EXISTS "${_dst_file}")
            file(SHA256 "${_src_file}" _src_hash)
            file(SHA256 "${_dst_file}" _dst_hash)
            if(_src_hash STREQUAL _dst_hash)
                continue()
            endif()
        endif()
        get_filename_component(_dst_parent "${_dst_file}" DIRECTORY)
        file(COPY "${_src_file}" DESTINATION "${_dst_parent}")
    endforeach()

    file(REMOVE_RECURSE "${_stage_root}")
    file(WRITE "${_prepared_inputs}" "${_inputs}")
endfunction()
