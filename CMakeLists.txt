# CMake 4.0: the package is exported through dehancer-profile-ci/cmake/DehancerPackage.cmake
# (namespaced Config package `dehancer-common-cpp`, target `dehancer::common_cpp`).
cmake_minimum_required(VERSION 4.0)

#
# Project
#
set(PROJECT_LIB dehancer_common_cpp)
project(${PROJECT_LIB} VERSION 0.20.0)
set(CMAKE_CXX_STANDARD 17)

option(DEHANCER_DEBUG OFF)
option(DEHANCER_PIN_DEPENDENCIES OFF)

set(GIT_TAG_ed25519cpp "develop")
set(GIT_TAG_base64cpp "develop")

if(DEHANCER_PIN_DEPENDENCIES)
    set(GIT_TAG_ed25519cpp "1.4.1")
    set(GIT_TAG_base64cpp "1.2.0")
endif ()

#
# Options
#
option(GTest_ROOT "Google Test SDK" "")
option(PRINT_DEBUG OFF)
option(BUILD_TESTING "Enable creation of  tests." OFF)
option(DEHANCER_TARGET_ARCH "")
option(VCPKG_TARGET_TRIPLET "")
option(USE_UNICODE OFF)
option(DEHANCER_CONTROLLED_SINGLETON OFF)

file(TO_CMAKE_PATH "${CMAKE_INSTALL_PREFIX}" CMAKE_INSTALL_PREFIX)


#
# Global settings
#
set(VERSION_FILE "version.txt")

if (WIN32)
    set(CMAKE_CXX_FLAGS "${CMAKE_CXX_FLAGS} -EHsc -Wno-deprecated-declarations")

    add_definitions(-DDEHANCER_SINGLETON_EXPORTS)

    if (DEHANCER_DEBUG)
        string(REPLACE "/O2" "" CMAKE_C_FLAGS_RELEASE "${CMAKE_C_FLAGS_RELEASE}")
        string(REPLACE "/O2" "" CMAKE_CXX_FLAGS_RELEASE "${CMAKE_CXX_FLAGS_RELEASE}")
        string(REPLACE "/Ob2" "" CMAKE_C_FLAGS_RELEASE "${CMAKE_C_FLAGS_RELEASE}")
        string(REPLACE "/Ob2" "" CMAKE_CXX_FLAGS_RELEASE "${CMAKE_CXX_FLAGS_RELEASE}")
        string(REPLACE "/DNDEBUG" "" CMAKE_C_FLAGS_RELEASE "${CMAKE_C_FLAGS_RELEASE}")
        string(REPLACE "/DNDEBUG" "" CMAKE_CXX_FLAGS_RELEASE "${CMAKE_CXX_FLAGS_RELEASE}")
        set(CMAKE_CXX_FLAGS "${CMAKE_CXX_FLAGS} -DDEBUG=1 -DZ7=1")
        add_definitions(/DEBUG /Z7)
    endif ()

    if (USE_UNICODE)
        add_definitions(/D_UNICODE /DUNICODE)
    endif ()

    add_definitions(/DWIN32=1 /D_ITERATOR_DEBUG_LEVEL=0)

    # CRT: /MD in every configuration (the R3D static library carries /FAILIFMISMATCH on /MD and
    # iterator debug level 0). Selected through CMAKE_MSVC_RUNTIME_LIBRARY (toolchain-win-x64.cmake
    # sets it; native presets get the same default here), never via raw /MT|/MD flags.
    if(NOT DEFINED CMAKE_MSVC_RUNTIME_LIBRARY)
        set(CMAKE_MSVC_RUNTIME_LIBRARY MultiThreadedDLL)
    endif()
else()
    set(CMAKE_CXX_FLAGS "${CMAKE_CXX_FLAGS} -fPIC -rdynamic")
    set(CMAKE_CXX_FLAGS "${CMAKE_CXX_FLAGS} -fvisibility=default -Wno-unused-command-line-argument")
    set(CMAKE_CXX_FLAGS_DEBUG "${CMAKE_CXX_FLAGS_DEBUG} -g")
    set(CMAKE_CXX_FLAGS_RELEASE "${CMAKE_CXX_FLAGS_RELEASE} -O3")
endif ()

if(DEHANCER_CONTROLLED_SINGLETON)
    add_definitions(-DDEHANCER_CONTROLLED_SINGLETON=1)
endif ()

# googletest, etc
set (EXTERNAL_LOCATION ${CMAKE_CURRENT_SOURCE_DIR}/external)

if(DEHANCER_CONTROLLED_SINGLETON)
    add_definitions(-DDEHANCER_CONTROLLED_SINGLETON=1)
endif()

#
# Generators
#
file (WRITE "${VERSION_FILE}" "${PROJECT_NAME} ${PROJECT_VERSION}")
configure_file(include/dehancer/version.h.in ${CMAKE_BINARY_DIR}/generated/version.h)

#
# Packages
#
# Locate dehancer-profile-ci/cmake the same way as dehancer-promath-cpp / dehancer-device-types:
# an explicit DEHANCER_CI_DIR (build-cpp.sh passes it), otherwise the sibling checkout.
set(DEHANCER_CI_DIR "" CACHE PATH "Path to dehancer-profile-ci repository or its cmake/ directory")

set(_dehancer_ci_cmake_dir "")
if(DEHANCER_CI_DIR)
    if(EXISTS "${DEHANCER_CI_DIR}/DehancerPackage.cmake")
        set(_dehancer_ci_cmake_dir "${DEHANCER_CI_DIR}")
    elseif(EXISTS "${DEHANCER_CI_DIR}/cmake/DehancerPackage.cmake")
        set(_dehancer_ci_cmake_dir "${DEHANCER_CI_DIR}/cmake")
    endif()
else()
    foreach(_candidate
            "${CMAKE_CURRENT_SOURCE_DIR}/../dehancer-profile-ci/cmake"
            "${CMAKE_CURRENT_SOURCE_DIR}/../../dehancer-profile-ci/cmake"
    )
        if(EXISTS "${_candidate}/DehancerPackage.cmake")
            set(_dehancer_ci_cmake_dir "${_candidate}")
            break()
        endif()
    endforeach()
endif()

if(NOT _dehancer_ci_cmake_dir)
    message(FATAL_ERROR "DehancerPackage.cmake not found; set -DDEHANCER_CI_DIR=<path to dehancer-profile-ci>")
endif()

include("${_dehancer_ci_cmake_dir}/DehancerDependencies.cmake")
dehancer_resolve_dependency_path()

if(EXISTS "${DEHANCER_DEPENDENCY_PATH}")
    list(APPEND CMAKE_PREFIX_PATH "${DEHANCER_DEPENDENCY_PATH}")
endif()
set(CMAKE_FIND_USE_PACKAGE_REGISTRY FALSE)

find_package (PkgConfig QUIET)
find_package (Threads REQUIRED)
find_package (nlohmann_json REQUIRED CONFIG)
find_package (SQLite3)
# Linux (libstdc++): `std::execution::par` used by every Dehancer lib selects the pstl TBB backend
# when <tbb/tbb.h> is present and needs TBB at link time (Apple uses pstld, Windows the MSVC STL).
# common-cpp is the root that all libs link, so TBB::tbb goes on its interface.
if(CMAKE_SYSTEM_NAME STREQUAL "Linux")
    find_package (TBB REQUIRED)
endif()

if(NOT PKG_CONFIG_FOUND)
    message(FATAL_ERROR "pkg-config not found!" )
    message(FATAL_ERROR "sudo apt-get install pkg-config, or brew install pkg-config")
endif()

#
# CCache settings
#
find_program(CCACHE_FOUND ccache)
if (CCACHE_FOUND)
    message("Ccache found: ${CCACHE_FOUND}")
    set(CMAKE_C_COMPILER_LAUNCHER "${CCACHE_PROGRAM}")
    set(CMAKE_CXX_COMPILER_LAUNCHER "${CCACHE_PROGRAM}")
else()
    message("Ccache NOT found")
endif (CCACHE_FOUND)

if(PRINT_DEBUG)
    set(CMAKE_CXX_FLAGS "${CMAKE_CXX_FLAGS} -DPRINT_DEBUG -DDEBUG_BUILD=1")
endif ()

#
# Project dependencies
#
set(COMMON_DEPENDENCIES)
set(COMMON_LIBRARIES ${CMAKE_THREAD_LIBS_INIT})

include(FetchContent)

if (SQLite3_FOUND)
    message("SQLITE FOUND...")
    set(COMMON_LIBRARIES ${COMMON_LIBRARIES};${SQLite3_LIBRARIES})
    include_directories(
            ${SQLite3_INCLUDE_DIRS}
    )
else()
    add_definitions("-DUSE_SQLITE3_CONFIG=1")

    FetchContent_Declare(
            sqlite3
            GIT_REPOSITORY git@github.com:dehancer/sqlite-amalgamation.git
            GIT_TAG      dehancer-imp-1.0
            GIT_PROGRESS TRUE
            GIT_SHALLOW TRUE
            SOURCE_DIR "${CMAKE_BINARY_DIR}/sqlite3-src"
            BINARY_DIR "${CMAKE_BINARY_DIR}/sqlite3-build"
            # Source only: sqlite3.c is compiled into the common-cpp archive (lib/CMakeLists.txt,
            # `sqlite3_src`). The amalgamation's own CMakeLists.txt is not added: it forces
            # `set(CMAKE_C_COMPILER clang)` after project(), which replaced clang-cl in the win-x64
            # cross build, and its SQLite3 target was never linked. A SOURCE_SUBDIR without a
            # CMakeLists.txt makes FetchContent_MakeAvailable populate without add_subdirectory().
            SOURCE_SUBDIR "dehancer-source-only"
    )

    FetchContent_MakeAvailable(sqlite3)
#    FetchContent_GetProperties(sqlite3)

#    if(NOT sqlite3_POPULATED)
#        FetchContent_Populate(sqlite3)
#        add_subdirectory(${sqlite3_SOURCE_DIR} ${sqlite3_BINARY_DIR})
#        set_target_properties(SQLite3 PROPERTIES DEBUG_POSTFIX "" )
#    endif()

    include_directories(
            ${sqlite3_SOURCE_DIR}
    )

    set(SQLite3_INCLUDE_DIR ${sqlite3_SOURCE_DIR} CACHE INTERNAL "SQLite3_INCLUDE_DIR")
    set(SQLite3_LIB_DIR ${sqlite3_BINARY_DIR} CACHE INTERNAL "SQLite3_LIB_DIR")

endif ()

string(STRIP "${CMAKE_C_FLAGS} -D_ITERATOR_DEBUG_LEVEL=0" C_FLAGS)
string(STRIP "${CMAKE_CXX_FLAGS} -D_ITERATOR_DEBUG_LEVEL=0" CXX_FLAGS)


#
# Google Test
#
if (BUILD_TESTING)

    find_package(GTest)

    if (NOT GTest_FOUND)

        string(STRIP "${CMAKE_C_FLAGS} -D_ITERATOR_DEBUG_LEVEL=0" C_FLAGS)
        string(STRIP "${CMAKE_CXX_FLAGS} -D_ITERATOR_DEBUG_LEVEL=0" CXX_FLAGS)

        set(CMAKE_OSX_ARCHITECTURES "${CMAKE_OSX_ARCHITECTURES}" CACHE STRING "" FORCE)

        FetchContent_Declare(
                googletest
                GIT_REPOSITORY https://github.com/google/googletest.git
                GIT_TAG      v1.14.0
                GIT_PROGRESS TRUE
                GIT_SHALLOW TRUE
                SOURCE_DIR "${CMAKE_BINARY_DIR}/googletest-src"
        )

        FetchContent_MakeAvailable(googletest)
#        FetchContent_GetProperties(googletest)
#
#        if(NOT googletest_POPULATED)
#            FetchContent_Populate(googletest)
#            add_subdirectory(${googletest_SOURCE_DIR} ${googletest_BINARY_DIR} EXCLUDE_FROM_ALL)
#        endif()

    endif ()

endif ()

FetchContent_Declare(
        ed25519cpp
        GIT_REPOSITORY git@github.com:dehancer/ed25519cpp.git
        GIT_TAG      ${GIT_TAG_ed25519cpp}
        GIT_PROGRESS TRUE
        GIT_SHALLOW TRUE
        SOURCE_DIR ${CMAKE_BINARY_DIR}/ed25519cpp-src
        BINARY_DIR ${CMAKE_BINARY_DIR}/ed25519cpp-build
)

FetchContent_Declare(
        base64cpp
        GIT_REPOSITORY git@github.com:dehancer/base64cpp.git
        GIT_TAG      ${GIT_TAG_base64cpp}
        GIT_PROGRESS TRUE
        GIT_SHALLOW TRUE
        SOURCE_DIR ${CMAKE_BINARY_DIR}/base64cpp-src
        BINARY_DIR ${CMAKE_BINARY_DIR}/base64cpp-build
)

FetchContent_MakeAvailable(ed25519cpp base64cpp)

# Windows: ed25519cpp / base64cpp do `add_definitions(/MT ...)` (`/MTd` in debug) in their own
# CMakeLists, which lands in the directory COMPILE_OPTIONS of their targets and builds them with the
# static CRT (lld-link /failifmismatch RuntimeLibrary MT_StaticRelease vs MD_DynamicRelease).
# The external repos are not touched: strip the raw CRT flags from the targets and select /MD via
# MSVC_RUNTIME_LIBRARY like the rest of the chain. mac/linux: no change.
if(WIN32)
    foreach(_dehancer_crt_target IN ITEMS ed25519cpp base64cpp)
        if(TARGET ${_dehancer_crt_target})
            get_target_property(_dehancer_crt_opts ${_dehancer_crt_target} COMPILE_OPTIONS)
            if(_dehancer_crt_opts)
                list(REMOVE_ITEM _dehancer_crt_opts /MT /MTd -MT -MTd)
                set_property(TARGET ${_dehancer_crt_target} PROPERTY COMPILE_OPTIONS "${_dehancer_crt_opts}")
            endif()
            set_property(TARGET ${_dehancer_crt_target} PROPERTY MSVC_RUNTIME_LIBRARY MultiThreadedDLL)
        endif()
    endforeach()
    unset(_dehancer_crt_opts)
    unset(_dehancer_crt_target)
endif()

include_directories(
        ${base64cpp_SOURCE_DIR}/include
        ${ed25519cpp_SOURCE_DIR}/include
)

set(COMMON_LIBRARIES ${COMMON_LIBRARIES};ed25519cpp;base64cpp)

#
# Details
#
include_directories(
        ${CMAKE_CURRENT_SOURCE_DIR}/include
        ${CMAKE_CURRENT_SOURCE_DIR}/external
        ${SQLITE3_INCLUDE_DIRS}
)

add_subdirectory(${CMAKE_CURRENT_SOURCE_DIR}/lib)
target_link_libraries(${PROJECT_LIB} PUBLIC nlohmann_json::nlohmann_json)

if(BUILD_TESTING)
    include(CTest)
    add_subdirectory(tests)
    enable_testing ()
endif()

# Install package
#
if (NOT CMAKE_INSTALL_LIBDIR)
    set(CMAKE_INSTALL_LIBDIR  lib)
elseif (LINUX)
    set(CMAKE_INSTALL_LIBDIR  lib)
endif ()

if (NOT CMAKE_INSTALL_INCLUDEDIR)
    set(CMAKE_INSTALL_INCLUDEDIR  include)
endif ()

set(prefix ${CMAKE_INSTALL_PREFIX})
set(exec_prefix "\${prefix}")
set(libdir "\${exec_prefix}/${CMAKE_INSTALL_LIBDIR}")
set(includedir "\${prefix}/${CMAKE_INSTALL_INCLUDEDIR}")

get_target_property(_nlohmann_inc nlohmann_json::nlohmann_json INTERFACE_INCLUDE_DIRECTORIES)
set(nlohmann_cflags "")
if(_nlohmann_inc)
    list(REMOVE_DUPLICATES _nlohmann_inc)
    foreach(_dir IN LISTS _nlohmann_inc)
        string(REGEX REPLACE "^\\$<INSTALL_INTERFACE:(.+)>$" "\\1" _clean_dir "${_dir}")
        if(NOT _clean_dir MATCHES "^\\$<")
            set(nlohmann_cflags "${nlohmann_cflags} -I${_clean_dir}")
        endif()
    endforeach()
endif()

configure_file(${CMAKE_CURRENT_SOURCE_DIR}/dehancer-common-cpp.pc.in ${CMAKE_CURRENT_BINARY_DIR}/dehancer-common-cpp.pc @ONLY)

# The .pc file stays: dehancer-user-cpp resolves this library through pkg_check_modules.
install(FILES
        ${CMAKE_CURRENT_BINARY_DIR}/dehancer-common-cpp.pc
        DESTINATION ${CMAKE_INSTALL_LIBDIR}/pkgconfig
        )

#
# CMake 4.0 Config package: dehancer-common-cpp -> dehancer::common_cpp
#
include("${_dehancer_ci_cmake_dir}/DehancerPackage.cmake")

# Usage requirements of the library target (defined in lib/CMakeLists.txt). Only INTERFACE
# properties are added, so the compilation of dehancer_common_cpp itself is unchanged.
# Installed headers live in <prefix>/include (dehancer/, cereal/, rpp/, sqlite/ ...);
# nlohmann/json.h is a forwarding shim to upstream nlohmann_json::nlohmann_json (<nlohmann/json.hpp>).
# dehancer_export_package adds that install include dir via INCLUDES DESTINATION.
target_include_directories(${PROJECT_LIB}
        INTERFACE
        $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/include>
        $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/external>
        $<BUILD_INTERFACE:${base64cpp_SOURCE_DIR}/include>
        $<BUILD_INTERFACE:${ed25519cpp_SOURCE_DIR}/include>
)

# Transitive link dependencies of the static archive. ed25519cpp/base64cpp are FetchContent
# targets without an export set of their own: in the build tree the real targets are used,
# in the install tree the Config template creates dehancer::ed25519cpp / dehancer::base64cpp
# imported targets over the archives installed into the same prefix.
set(DEHANCER_COMMON_CPP_SYSTEM_SQLITE3 OFF)
if(SQLite3_FOUND)
    # System SQLite3 (FindSQLite3); otherwise the amalgamation is compiled into the archive.
    set(DEHANCER_COMMON_CPP_SYSTEM_SQLITE3 ON)
    # SQLite3::SQLite3 is the current FindSQLite3 name (SQLite::SQLite3 is deprecated); CMake
    # releases that only provide SQLite::SQLite3 get a local alias (the Config template does the same).
    if(NOT TARGET SQLite3::SQLite3 AND TARGET SQLite::SQLite3)
        add_library(SQLite3::SQLite3 ALIAS SQLite::SQLite3)
    endif()
    target_link_libraries(${PROJECT_LIB} INTERFACE SQLite3::SQLite3)
endif()

target_link_libraries(${PROJECT_LIB}
        INTERFACE
        $<BUILD_INTERFACE:ed25519cpp>
        $<BUILD_INTERFACE:base64cpp>
        $<INSTALL_INTERFACE:dehancer::ed25519cpp>
        $<INSTALL_INTERFACE:dehancer::base64cpp>
        Threads::Threads
)
if(CMAKE_SYSTEM_NAME STREQUAL "Linux")
    target_link_libraries(${PROJECT_LIB} INTERFACE TBB::tbb)
endif()

# Namespaced alias for in-tree consumers (same spelling as the installed target).
add_library(dehancer::common_cpp ALIAS ${PROJECT_LIB})

# Headers are installed by lib/CMakeLists.txt (selective layout), so INCLUDE_DIR is not passed.
dehancer_export_package(
        PACKAGE_NAME dehancer-common-cpp
        EXPORT_NAME common_cpp
        VERSION "${PROJECT_VERSION}"
        CONFIG_TEMPLATE "${CMAKE_CURRENT_SOURCE_DIR}/cmake/Config.cmake.in"
        TARGETS ${PROJECT_LIB}
)

# Legacy package lib/cmake/dehancer_common_cpp: lib/CMakeLists.txt installs a
# dehancer_common_cpp.cmake that references an undefined PROJECT_LIB. This install rule runs
# after the lib/ rules (CMP0082) and replaces that file with a forwarder to the new package,
# so find_package(dehancer_common_cpp) keeps working and exposes the `dehancer_common_cpp` target.
set(_dehancer_common_cpp_legacy_shim "${CMAKE_CURRENT_BINARY_DIR}/legacy/${PROJECT_LIB}.cmake")
file(WRITE "${_dehancer_common_cpp_legacy_shim}"
"# Generated by dehancer-common-cpp/CMakeLists.txt: legacy forwarder to the CMake 4.0 package.
include(CMakeFindDependencyMacro)
find_dependency(dehancer-common-cpp CONFIG
        PATHS \"\${CMAKE_CURRENT_LIST_DIR}/../dehancer-common-cpp\"
        NO_DEFAULT_PATH)
if(NOT TARGET ${PROJECT_LIB})
    add_library(${PROJECT_LIB} ALIAS dehancer::common_cpp)
endif()
")
install(FILES "${_dehancer_common_cpp_legacy_shim}"
        DESTINATION ${CMAKE_INSTALL_LIBDIR}/cmake/${PROJECT_LIB})
