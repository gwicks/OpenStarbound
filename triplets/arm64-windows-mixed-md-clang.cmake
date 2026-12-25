set(VCPKG_TARGET_ARCHITECTURE arm64)
set(VCPKG_CRT_LINKAGE dynamic)
set(VCPKG_LIBRARY_LINKAGE static)
set(VCPKG_BUILD_TYPE release)

set(VCPKG_CHAINLOAD_TOOLCHAIN_FILE ${CMAKE_CURRENT_LIST_DIR}/../toolchains/arm64-win-llvm.cmake)
set(VCPKG_LOAD_VCVARS_ENV OFF) # No Visual Studio: headers and libraries come from xwin, see below

if(DEFINED VCPKG_PLATFORM_TOOLSET)
    set(VCPKG_PLATFORM_TOOLSET ClangCL)
endif()
set(VCPKG_ENV_PASSTHROUGH_UNTRACKED "LLVMInstallDir;LLVMToolsVersion;LLVM_PATH;VCPKG_ROOT;XWIN_ROOT") # For the ClangCL toolset

## Policy settings
set(VCPKG_POLICY_SKIP_ARCHITECTURE_CHECK enabled)
set(VCPKG_POLICY_SKIP_DUMPBIN_CHECKS enabled)

if(PORT MATCHES "jemalloc|sdl|discord-")
    set(VCPKG_LIBRARY_LINKAGE dynamic)
endif()

if(PORT MATCHES "opus")
  string(CONCAT VCPKG_CMAKE_CONFIGURE_OPTIONS
    "-DOPUS_INSTALL_PKG_CONFIG_MODULE=OFF"
    "-DOPUS_INSTALL_CMAKE_CONFIG_MODULE=OFF"
    "-DOPUS_ENABLE_FLOAT_API=ON"
    "-DOPUS_FLOAT_APPROX=ON"
    "-DOPUS_STACK_PROTECTOR=OFF"
    "-DOPUS_NONTHREADSAFE_PSEUDOSTACK=OFF"
    "-DOPUS_USE_ALLOCA=ON"
    "-DBUILD_TESTING=OFF"
  )
endif()

if(DEFINED CURRENT_PORT_DIR AND 
   DEFINED CURRENT_PACKAGES_DIR AND 
   DEFINED CURRENT_BUILDTREES_DIR AND
   DEFINED TARGET_TRIPLET AND
   DEFINED TARGET_TRIPLET_FILE AND
   DEFINED VCPKG_BASE_VERSION AND
   DEFINED VCPKG_MANIFEST_INSTALL AND
   DEFINED CMD)

if (DEFINED ENV{ProgramW6432})
    file(TO_CMAKE_PATH "$ENV{ProgramW6432}" PROG_ROOT)
else()
    file(TO_CMAKE_PATH "$ENV{PROGRAMFILES}" PROG_ROOT)
endif()
if (DEFINED ENV{LLVM_PATH})
    file(TO_CMAKE_PATH "$ENV{LLVM_PATH}/bin" POSSIBLE_LLVM_BIN_DIR)
elseif (DEFINED ENV{LLVMInstallDir})
    file(TO_CMAKE_PATH "$ENV{LLVMInstallDir}/bin" POSSIBLE_LLVM_BIN_DIR)
else()
    file(TO_CMAKE_PATH "${PROG_ROOT}/LLVM/bin" POSSIBLE_LLVM_BIN_DIR)
endif()

find_program(CLANG-CL_EXECUTABLE NAMES "clang-cl" "clang-cl.exe" PATHS "${POSSIBLE_LLVM_BIN_DIR}" ENV LLVMInstallDir PATH_SUFFIXES "bin" NO_DEFAULT_PATH)
if(NOT DEFINED ENV{LLVMInstallDir} AND NOT DEFINED ENV{LLVMToolsVersion})
    find_program(CLANG-CL_EXECUTABLE NAMES "clang-cl" "clang-cl.exe")
endif()

if(NOT CLANG-CL_EXECUTABLE)
    message(FATAL_ERROR "Unable to find LLVM installation. Please define environment variable 'LLVMInstallDir' and 'LLVMToolsVersion'")
endif()

get_filename_component(LLVM_BIN_DIR "${CLANG-CL_EXECUTABLE}" DIRECTORY)
set(LLVM_PATH_BACKUP "$ENV{PATH}")
set(ENV{PATH} "${LLVM_BIN_DIR};$ENV{PATH}")

# vcpkg runs each port's configure and build as separate processes started from here,
# so INCLUDE and LIB must be set at this level for clang-cl, lld-link and llvm-rc to find the xwin files.
if(DEFINED ENV{XWIN_ROOT})
    file(TO_CMAKE_PATH "$ENV{XWIN_ROOT}" XWIN_ROOT_DIR)
else()
    set(XWIN_ROOT_DIR "C:/dev/xwin")
endif()
get_filename_component(STAR_ARM64_INCLUDE_DIR "${CMAKE_CURRENT_LIST_DIR}/../toolchains/arm64-win-include" ABSOLUTE) # clang-cl stand-ins, see arm64_neon.h
set(ENV{INCLUDE} "${STAR_ARM64_INCLUDE_DIR};${XWIN_ROOT_DIR}/crt/include;${XWIN_ROOT_DIR}/sdk/include/ucrt;${XWIN_ROOT_DIR}/sdk/include/um;${XWIN_ROOT_DIR}/sdk/include/shared;${XWIN_ROOT_DIR}/sdk/include/winrt")
set(ENV{LIB} "${XWIN_ROOT_DIR}/crt/lib/aarch64;${XWIN_ROOT_DIR}/sdk/lib/um/aarch64;${XWIN_ROOT_DIR}/sdk/lib/ucrt/aarch64")

# Ports that copy files straight out of the Windows SDK (opengl) read these, which vcvars normally sets.
# They expect <WindowsSdkDir>Lib/<version>/um/arm64/: xwin's version folder is a symlink to its parent,
# and scripts/windows/arm64-env.ps1 adds arm64 -> aarch64 links next to xwin's library folders.
file(GLOB XWIN_SDK_VERSIONS LIST_DIRECTORIES true RELATIVE "${XWIN_ROOT_DIR}/sdk/include" "${XWIN_ROOT_DIR}/sdk/include/10.*")
list(SORT XWIN_SDK_VERSIONS COMPARE NATURAL ORDER DESCENDING)
list(GET XWIN_SDK_VERSIONS 0 XWIN_SDK_VERSION)
set(ENV{WindowsSdkDir} "${XWIN_ROOT_DIR}/sdk/")
set(ENV{WindowsSDKVersion} "${XWIN_SDK_VERSION}")

endif()

list(APPEND VCPKG_CMAKE_CONFIGURE_OPTIONS 
            "-DCMAKE_POLICY_DEFAULT_CMP0012=NEW"
            "-DCMAKE_POLICY_DEFAULT_CMP0056=NEW"
            "-DCMAKE_POLICY_DEFAULT_CMP0091=NEW"
            "-DCMAKE_POLICY_DEFAULT_CMP0092=NEW"
            "-DCMAKE_POLICY_DEFAULT_CMP0117=NEW"
            "-DCMAKE_POLICY_DEFAULT_CMP0126=NEW"
            "-DCMAKE_POLICY_DEFAULT_CMP0128=NEW"
            "-DCMAKE_POLICY_DEFAULT_CMP0137=NEW"
    )
