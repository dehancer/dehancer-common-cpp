#
#  strip-static-crt.cmake
#  dehancer-common-cpp/cmake
#
#  Created by Denis Svinarchuk on 20.12.2026.
#
#  Overview:
#    FetchContent PATCH_COMMAND script (cmake -P) for the fetched ed25519cpp / base64cpp copies on Windows.
#    Their CMakeLists.txt do `add_definitions(/MT ...)` and `add_definitions(/MTd)`: a non -D flag goes to the
#    directory's legacy define flags, comes after the -MD selected by CMAKE_MSVC_RUNTIME_LIBRARY and cannot be
#    removed from outside. The script deletes those raw CRT flags from the fetched copy, so the CRT comes only from
#    CMAKE_MSVC_RUNTIME_LIBRARY (MultiThreadedDLL). Idempotent: a second run finds nothing to replace.
#    Usage: cmake -DDEHANCER_PATCH_FILE=<fetched source>/CMakeLists.txt -P strip-static-crt.cmake
#

if(NOT DEHANCER_PATCH_FILE OR NOT EXISTS "${DEHANCER_PATCH_FILE}")
  message(FATAL_ERROR "strip-static-crt: DEHANCER_PATCH_FILE '${DEHANCER_PATCH_FILE}' does not exist")
endif()

file(READ "${DEHANCER_PATCH_FILE}" _content)
set(_patched "${_content}")
string(REPLACE "add_definitions(/MTd)" "" _patched "${_patched}")
string(REPLACE "add_definitions(/MT " "add_definitions(" _patched "${_patched}")
if(NOT _patched STREQUAL _content)
  file(WRITE "${DEHANCER_PATCH_FILE}" "${_patched}")
endif()
