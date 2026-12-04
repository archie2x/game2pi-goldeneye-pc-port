# Cross-compile for the Pi with GCC (the port needs -fplan9-extensions). The
# compiler is Homebrew's aarch64-unknown-linux-gnu cross GCC; headers and
# libraries come from the Pi's sysroot, which tools/build.py passes in
# GAME2PI_SYSROOT (the environment, so CMake's test builds see it too).
set(CMAKE_SYSTEM_NAME Linux)
set(CMAKE_SYSTEM_PROCESSOR aarch64)
if(NOT DEFINED ENV{GAME2PI_SYSROOT})
  message(FATAL_ERROR "GAME2PI_SYSROOT is not set; run tools/build.py")
endif()
set(CMAKE_SYSROOT "$ENV{GAME2PI_SYSROOT}")

set(CMAKE_C_COMPILER /opt/homebrew/bin/aarch64-unknown-linux-gnu-gcc)
set(CMAKE_CXX_COMPILER /opt/homebrew/bin/aarch64-unknown-linux-gnu-g++)
set(CMAKE_ASM_COMPILER /opt/homebrew/bin/aarch64-unknown-linux-gnu-gcc)
# Informational for GCC (it takes no --target); some projects read it to name the architecture.
set(CMAKE_C_COMPILER_TARGET aarch64-linux-gnu)
set(CMAKE_CXX_COMPILER_TARGET aarch64-linux-gnu)

# The sysroot is Debian multiarch; this GCC is not configured for it.
set(_multiarch "-isystem ${CMAKE_SYSROOT}/usr/include/aarch64-linux-gnu")
set(CMAKE_C_FLAGS_INIT "${_multiarch}")
set(CMAKE_CXX_FLAGS_INIT "${_multiarch}")
set(CMAKE_ASM_FLAGS_INIT "${_multiarch}")
# The compiler's libstdc++ is newer than the Pi's: link its runtime statically.
# ELF segments aligned for Linux's 4K, 16K, and 64K page-size kernels.
set(_link "-static-libgcc -static-libstdc++ -Wl,-z,max-page-size=65536 -B${CMAKE_SYSROOT}/usr/lib/aarch64-linux-gnu -L${CMAKE_SYSROOT}/usr/lib/aarch64-linux-gnu -Wl,-rpath-link,${CMAKE_SYSROOT}/usr/lib/aarch64-linux-gnu")
set(CMAKE_EXE_LINKER_FLAGS_INIT "${_link}")
set(CMAKE_SHARED_LINKER_FLAGS_INIT "${_link}")

set(CMAKE_FIND_ROOT_PATH "${CMAKE_SYSROOT}")
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)
set(ENV{PKG_CONFIG_PATH} "")
set(ENV{PKG_CONFIG_SYSROOT_DIR} "${CMAKE_SYSROOT}")
set(ENV{PKG_CONFIG_LIBDIR}
    "${CMAKE_SYSROOT}/usr/lib/aarch64-linux-gnu/pkgconfig:${CMAKE_SYSROOT}/usr/share/pkgconfig")
