# Combined Pico FIDO (v8.2) + Pico OpenPGP/PIV (v5.2 / origin/main) for RP2350 / Pico

cmake_minimum_required(VERSION 3.13)

set(USB_VID 0x2E8A CACHE STRING "USB Vendor ID")
set(USB_PID 0x10FE CACHE STRING "USB Product ID")

if(NOT ENABLE_EMULATION)
    set(PICO_USE_FASTEST_SUPPORTED_CLOCK 1)
    include(pico-fido/pico_sdk_import.cmake)
endif()

project(pico-fido2 C CXX ASM)

set(CMAKE_C_STANDARD 11)
set(CMAKE_CXX_STANDARD 17)

if(MSVC)
    message(FATAL_ERROR "MSVC is not supported; a toolchain with -Wl,--wrap support is required.")
endif()

add_executable(pico-fido2)

include(pico-keys-sdk/cmake/options.cmake)
include(pico-keys-sdk/cmake/version.cmake)

option(ENABLE_POWER_ON_RESET "Enable/disable power cycle on reset" ON)
configure_bool_option(
    ENABLE_POWER_ON_RESET
    ENABLE_POWER_ON_RESET
    "Power cycle on reset: \t enabled"
    "Power cycle on reset: \t disabled"
)

option(ENABLE_OATH_APP "Enable/disable OATH application" ON)
configure_bool_option(
    ENABLE_OATH_APP
    ENABLE_OATH_APP
    "OATH Application: \t\t enabled"
    "OATH Application: \t\t disabled"
)

option(ENABLE_OTP_APP "Enable/disable OTP application" ON)
configure_bool_option(
    ENABLE_OTP_APP
    ENABLE_OTP_APP
    "OTP Application: \t\t enabled"
    "OTP Application: \t\t disabled"
)

option(ENABLE_ADMINLESS_MODE "Enable the non-standard Gnuk-compatible admin-less PIN mode" ON)
option(OPENPGP_TEST_INIT_LEGACY_PIN "Bootstrap legacy PIN/DEK format for migration tests" OFF)

if(FORBID_DISABLE_AUV)
    add_compile_definitions(FORBID_DISABLE_AUV=1)
endif()
if(DEFAULT_MCUV_NOT_REQUIRED)
    add_compile_definitions(DEFAULT_MCUV_NOT_REQUIRED=1)
endif()
if(DEFAULT_PIN_POLICY)
    add_compile_definitions(DEFAULT_PIN_POLICY=1)
endif()
if(MAX_PIN_RETRIES)
    add_compile_definitions(MAX_PIN_RETRIES=${MAX_PIN_RETRIES})
endif()
if(FORCE_BUTTON_WAIT)
    add_compile_definitions(FORCE_BUTTON_WAIT=1)
endif()

set(USB_ITF_HID 1)
set(USB_ITF_CCID 1)
set(USB_ITF_WCID 1)
set(ENABLE_LIBCVC 1)
set(ENABLE_PQC ON)
set(ENABLE_EDDSA ON)
add_compile_definitions(USB_BUFFER_SIZE=8192)

# WebUSB landing page advertised in the USB BOS descriptor (iLandingPage).
# When enabled, Chromium-based browsers (Chrome/Edge) pop a "Go to <url>"
# system notification every time the device is plugged in. Disabled by default.
option(ENABLE_WEBUSB_LANDING_PAGE "Advertise a WebUSB landing page URL (browsers notify on every plug-in)" OFF)
if(ENABLE_WEBUSB_LANDING_PAGE)
    set(WEBUSB_LANDING_PAGE_INDEX 1)
    message(STATUS "WebUSB landing page: \t\t enabled")
else()
    set(WEBUSB_LANDING_PAGE_INDEX 0)
    message(STATUS "WebUSB landing page: \t\t disabled")
endif()

include(cmake/apply_patches.cmake)

prepare_patched_src_tree(
    pico-fido
    "${CMAKE_CURRENT_LIST_DIR}/pico-fido/src"
    "${CMAKE_CURRENT_LIST_DIR}/patches/pico-fido"
    PATCHED_FIDO_SRC
)

set(_ORIG_SDK_SRC "${CMAKE_CURRENT_LIST_DIR}/pico-keys-sdk/src")
prepare_patched_src_tree(
    pico-keys-sdk
    "${_ORIG_SDK_SRC}"
    "${CMAKE_CURRENT_LIST_DIR}/patches/pico-keys-sdk"
    PATCHED_SDK_SRC
)
prepare_patched_src_tree(
    pico-openpgp
    "${CMAKE_CURRENT_LIST_DIR}/pico-openpgp/src"
    "${CMAKE_CURRENT_LIST_DIR}/patches/pico-openpgp"
    PATCHED_OPENPGP_SRC
)

include(pico-keys-sdk/picokeys_sdk_import.cmake)

# Use FIDO's heap-backed ML-DSA configuration for both applets.
include_directories("${CMAKE_CURRENT_LIST_DIR}/pico-keys-sdk/config")
foreach(MLDSA_LEVEL 44 65 87)
    target_compile_definitions(mldsa${MLDSA_LEVEL} PRIVATE
        "MLD_CONFIG_FILE=\"${PATCHED_FIDO_SRC}/fido/mldsa_native_config.h\"")
endforeach()
string(REPLACE "${_ORIG_SDK_SRC}" "${PATCHED_SDK_SRC}" PICOKEYS_SOURCES "${PICOKEYS_SOURCES}")

get_target_property(_sdk_srcs picokeys_sdk INTERFACE_SOURCES)
if(_sdk_srcs)
    string(REPLACE "${_ORIG_SDK_SRC}" "${PATCHED_SDK_SRC}" _sdk_srcs "${_sdk_srcs}")
    set_target_properties(picokeys_sdk PROPERTIES INTERFACE_SOURCES "${_sdk_srcs}")
endif()

get_target_property(_sdk_incs picokeys_sdk INTERFACE_INCLUDE_DIRECTORIES)
if(_sdk_incs)
    string(REPLACE "${_ORIG_SDK_SRC}" "${PATCHED_SDK_SRC}" _sdk_incs "${_sdk_incs}")
    set_target_properties(picokeys_sdk PROPERTIES INTERFACE_INCLUDE_DIRECTORIES "${_sdk_incs}")
endif()
SET_BUILD_NUMBER("${CMAKE_CURRENT_LIST_DIR}/pico-fido")
SET_VERSION(ver_major ver_minor "${PATCHED_FIDO_SRC}/fido/version.h")

file(GLOB FIDO_SOURCES CONFIGURE_DEPENDS
    "${PATCHED_FIDO_SRC}/fido/*.c"
)
list(REMOVE_ITEM FIDO_SOURCES
    "${PATCHED_FIDO_SRC}/fido/files.c"
    "${PATCHED_FIDO_SRC}/fido/management.c"
    "${PATCHED_FIDO_SRC}/fido/defs.c"
)
if(NOT ENABLE_OATH_APP)
    list(REMOVE_ITEM FIDO_SOURCES
        "${PATCHED_FIDO_SRC}/fido/oath_container.c"
        "${PATCHED_FIDO_SRC}/fido/oath.c"
    )
endif()
if(NOT ENABLE_OTP_APP)
    list(REMOVE_ITEM FIDO_SOURCES
        "${PATCHED_FIDO_SRC}/fido/otp_container.c"
        "${PATCHED_FIDO_SRC}/fido/otp.c"
    )
endif()

file(GLOB OPENPGP_SOURCES CONFIGURE_DEPENDS
    "${PATCHED_OPENPGP_SRC}/openpgp/*.c"
    "${PATCHED_OPENPGP_SRC}/piv/*.c"
)
list(REMOVE_ITEM OPENPGP_SOURCES
    "${PATCHED_OPENPGP_SRC}/openpgp/files.c"
    "${PATCHED_OPENPGP_SRC}/openpgp/management.c"
    "${PATCHED_OPENPGP_SRC}/openpgp/defs.c"
)

set(GLUE_SOURCES
    ${CMAKE_CURRENT_LIST_DIR}/src/files.c
    ${CMAKE_CURRENT_LIST_DIR}/src/management.c
    ${CMAKE_CURRENT_LIST_DIR}/src/defs.c
)

# Isolate per-module headers (version.h, object_provider.h) via source-level
# include directories while keeping unified src/ (files.h, management.h) first.
set_source_files_properties(${FIDO_SOURCES} ${GLUE_SOURCES} PROPERTIES
    INCLUDE_DIRECTORIES "${PATCHED_FIDO_SRC}/fido"
)
set_source_files_properties(${OPENPGP_SOURCES} PROPERTIES
    INCLUDE_DIRECTORIES "${PATCHED_OPENPGP_SRC}/openpgp;${PATCHED_OPENPGP_SRC}/piv"
)
if(OPENPGP_TEST_INIT_LEGACY_PIN)
    set_property(SOURCE ${OPENPGP_SOURCES} APPEND PROPERTY COMPILE_DEFINITIONS OPENPGP_TEST_INIT_LEGACY_PIN=1)
endif()
if(ENABLE_ADMINLESS_MODE)
    set_property(SOURCE ${OPENPGP_SOURCES} APPEND PROPERTY COMPILE_DEFINITIONS ENABLE_ADMINLESS_MODE=1)
endif()
set_property(SOURCE ${PATCHED_SDK_SRC}/usb/usb_descriptors.c APPEND PROPERTY
    COMPILE_DEFINITIONS WEBUSB_LANDING_PAGE_INDEX=${WEBUSB_LANDING_PAGE_INDEX}
)

target_sources(pico-fido2 PRIVATE
    ${PICOKEYS_SOURCES}
    ${GLUE_SOURCES}
    ${FIDO_SOURCES}
    ${OPENPGP_SOURCES}
)
target_include_directories(pico-fido2 PRIVATE
    ${CMAKE_CURRENT_LIST_DIR}/src
    ${PATCHED_OPENPGP_SRC}
)
target_compile_options(pico-fido2 PRIVATE -Wall)

picokeys_apply_strict_flags(
    SOURCES ${PICOKEYS_SOURCES} ${FIDO_SOURCES} ${OPENPGP_SOURCES} ${GLUE_SOURCES}
    FILTER_REGEX "/src/|/pico-keys-sdk/src/|/pico-keys-sdk/config/"
)

# Enable LTO only on third-party static libraries while keeping -O3 and --wrap boundaries untouched.
if(CMAKE_C_COMPILER_ID STREQUAL "GNU" AND NOT CMAKE_BUILD_TYPE STREQUAL "Debug")
    foreach(_lto_lib IN ITEMS mbedtls tinycbor libcvc cjson)
        if(TARGET ${_lto_lib})
            set_target_properties(${_lto_lib} PROPERTIES INTERPROCEDURAL_OPTIMIZATION ON)
        endif()
    endforeach()
    target_link_options(pico-fido2 PRIVATE -flto=auto)
endif()

target_link_libraries(
    pico-fido2
    PRIVATE
        picokeys_sdk
        pico_stdlib
        pico_multicore
        hardware_flash
        hardware_sync
        hardware_adc
        pico_unique_id
        pico_aon_timer
        tinyusb_device
        tinyusb_board
)
target_link_options(pico-fido2 PRIVATE
    -Wl,--wrap=register_app
    -Wl,--wrap=otp_enable_secure_boot
    -Wl,--wrap=otp_platform_enable_secure_boot
)
pico_add_extra_outputs(${CMAKE_PROJECT_NAME})
