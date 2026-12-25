/* Stand-in for MSVC's arm64_neon.h when compiling with clang-cl.
 *
 * clang-cl defines _MSC_VER, so code like zlib-ng includes <arm64_neon.h> on ARM64. LLVM does not ship that
 * header, so the compiler would pick up Microsoft's copy from the CRT headers (xwin), which maps NEON calls such
 * as vld1q_u16_x4 to MSVC-only intrinsics (neon_ld1m4_q16 and friends) that clang does not implement.
 * clang's own <arm_neon.h> provides the same NEON API. This folder must come before the CRT headers in INCLUDE.
 */
#pragma once
#include <arm_neon.h>
