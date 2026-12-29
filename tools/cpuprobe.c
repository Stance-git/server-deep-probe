/*
 * Copyright (c) 2026 Stance-git
 * SPDX-License-Identifier: AGPL-3.0-only
 *
 * Server DeepProbe — Unified Multi-Core CPU, Compiler, Codec, SIMD FMA,
 * AES-256-GCM, NUMA STREAM Triad & Core-to-Core Topology Micro-Engine.
 *
 * Supports two build modes from a single source file:
 *   1. Freestanding Linux x86_64 static ELF (zero libc / zero pthread bloat):
 *      gcc -DFREESTANDING_X86_64 -nostdlib -static -O3 \
 *          -fno-tree-loop-distribute-patterns -fno-stack-protector \
 *          -fno-ident -fno-asynchronous-unwind-tables -Wl,--build-id=none -s \
 *          tools/cpuprobe.c -o cpuprobe_x64
 *   2. Portable Linux C99 (aarch64, riscv64, armv7, x86_64):
 *      cc -O3 tools/cpuprobe.c -o cpuprobe
 *
 * Usage: cpuprobe [avail_ram_mb] [is_dedicated:0|1] [skip_stream:0|1]
 */

#ifdef FREESTANDING_X86_64
typedef unsigned long size_t;
typedef long ssize_t;
typedef unsigned long uint64_t;
typedef long int64_t;
typedef unsigned int uint32_t;
typedef int int32_t;
typedef unsigned short uint16_t;
typedef short int16_t;
typedef unsigned char uint8_t;

struct k_timespec { long tv_sec; long tv_nsec; };

static inline long sc1(long n, long a) {
    long r;
    __asm__ volatile("syscall" : "=a"(r) : "a"(n), "D"(a) : "rcx", "r11", "memory");
    return r;
}
static inline long sc2(long n, long a, long b) {
    long r;
    __asm__ volatile("syscall" : "=a"(r) : "a"(n), "D"(a), "S"(b) : "rcx", "r11", "memory");
    return r;
}
static inline long sc3(long n, long a, long b, long c) {
    long r;
    __asm__ volatile("syscall" : "=a"(r) : "a"(n), "D"(a), "S"(b), "d"(c) : "rcx", "r11", "memory");
    return r;
}
static inline long sc4(long n, long a, long b, long c, long d) {
    long r;
    register long r10 __asm__("r10") = d;
    __asm__ volatile("syscall" : "=a"(r) : "a"(n), "D"(a), "S"(b), "d"(c), "r"(r10) : "rcx", "r11", "memory");
    return r;
}
static inline long sc6(long n, long a, long b, long c, long d, long e, long f) {
    long r;
    register long r10 __asm__("r10") = d;
    register long r8  __asm__("r8")  = e;
    register long r9  __asm__("r9")  = f;
    __asm__ volatile("syscall" : "=a"(r) : "a"(n), "D"(a), "S"(b), "d"(c), "r"(r10), "r"(r8), "r"(r9) : "rcx", "r11", "memory");
    return r;
}

/* Freestanding memcpy/memset/memmove required by GCC struct copies */
void * __attribute__((used)) memset(void *dst, int c, size_t n) {
    unsigned char *p = (unsigned char *)dst;
    for (size_t i = 0; i < n; i++) {
        p[i] = (unsigned char)c;
        __asm__ volatile("" ::: "memory");
    }
    return dst;
}
void * __attribute__((used)) memcpy(void *dst, const void *src, size_t n) {
    unsigned char *d = (unsigned char *)dst;
    const unsigned char *s = (const unsigned char *)src;
    for (size_t i = 0; i < n; i++) {
        d[i] = s[i];
        __asm__ volatile("" ::: "memory");
    }
    return dst;
}
void * __attribute__((used)) memmove(void *dst, const void *src, size_t n) {
    unsigned char *d = (unsigned char *)dst;
    const unsigned char *s = (const unsigned char *)src;
    if (d < s || d >= s + n) return memcpy(dst, src, n);
    for (size_t i = n; i > 0; i--) {
        d[i - 1] = s[i - 1];
        __asm__ volatile("" ::: "memory");
    }
    return dst;
}
int __attribute__((used)) memcmp(const void *s1, const void *s2, size_t n) {
    const unsigned char *a = (const unsigned char *)s1;
    const unsigned char *b = (const unsigned char *)s2;
    for (size_t i = 0; i < n; i++) {
        if (a[i] != b[i]) return (int)a[i] - (int)b[i];
    }
    return 0;
}

static inline void *os_mmap(size_t len, int shared) {
    long flags = shared ? 0x21L /* MAP_SHARED | MAP_ANONYMOUS */ : 0x22L /* MAP_PRIVATE | MAP_ANONYMOUS */;
    long r = sc6(9 /* SYS_mmap */, 0L, (long)len, 3L /* PROT_READ|PROT_WRITE */, flags, -1L, 0L);
    return (r < 0 && r > -4096) ? (void *)0 : (void *)r;
}
static inline void os_munmap(void *p, size_t len) {
    if (p) (void)sc2(11 /* SYS_munmap */, (long)p, (long)len);
}
static inline long os_fork(void) {
    return sc4(56 /* SYS_clone */, 17 /* SIGCHLD */, 0L, 0L, 0L);
}
static inline void os_exit(int code) {
    sc1(60 /* SYS_exit */, code);
    __builtin_unreachable();
}
static inline void os_exit_group(int code) {
    sc1(231 /* SYS_exit_group */, code);
    __builtin_unreachable();
}
static inline long os_waitpid(long pid, int nohang) {
    int status = 0;
    return sc4(61 /* SYS_wait4 */, pid, (long)&status, nohang ? 1L /* WNOHANG */ : 0L, 0L);
}
static inline void os_futex_wait(volatile uint32_t *addr, uint32_t val, long timeout_ms) {
    struct k_timespec ts;
    struct k_timespec *tsp = (struct k_timespec *)0;
    if (timeout_ms > 0) {
        ts.tv_sec = timeout_ms / 1000L;
        ts.tv_nsec = (timeout_ms % 1000L) * 1000000L;
        tsp = &ts;
    }
    (void)sc6(202 /* SYS_futex */, (long)addr, 0L /* FUTEX_WAIT */, (long)val, (long)tsp, 0L, 0L);
}
static inline void os_futex_wake(volatile uint32_t *addr, int n) {
    (void)sc6(202 /* SYS_futex */, (long)addr, 1L /* FUTEX_WAKE */, (long)n, 0L, 0L, 0L);
}
static inline long os_getaffinity(size_t mask_bytes, unsigned char *mask) {
    return sc3(204 /* SYS_sched_getaffinity */, 0L, (long)mask_bytes, (long)mask);
}
static inline long os_setaffinity(size_t mask_bytes, const unsigned char *mask) {
    return sc3(203 /* SYS_sched_setaffinity */, 0L, (long)mask_bytes, (long)mask);
}
static inline uint64_t now_ns(void) {
    struct k_timespec ts;
    sc2(228 /* SYS_clock_gettime */, 1L /* CLOCK_MONOTONIC */, (long)&ts);
    return (uint64_t)ts.tv_sec * 1000000000ULL + (uint64_t)ts.tv_nsec;
}
static inline uint64_t thread_cpu_ns(void) {
    struct k_timespec ts;
    if (sc2(228 /* SYS_clock_gettime */, 3L /* CLOCK_THREAD_CPUTIME_ID */, (long)&ts) == 0) {
        return (uint64_t)ts.tv_sec * 1000000000ULL + (uint64_t)ts.tv_nsec;
    }
    return now_ns();
}
static inline void os_sleep_ms(long ms) {
    struct k_timespec ts = { ms / 1000L, (ms % 1000L) * 1000000L };
    (void)sc2(35 /* SYS_nanosleep */, (long)&ts, 0L);
}
static inline ssize_t os_write_stdout(const char *buf, size_t len) {
    size_t off = 0;
    while (off < len) {
        long w = sc3(1 /* SYS_write */, 1L, (long)(buf + off), (long)(len - off));
        if (w == -4L /* -EINTR */) continue;
        if (w <= 0) return (off > 0) ? (ssize_t)off : (ssize_t)w;
        off += (size_t)w;
    }
    return (ssize_t)off;
}
static ssize_t os_read_file(const char *path, char *buf, size_t cap) {
    long fd = sc4(257 /* SYS_openat */, -100L /* AT_FDCWD */, (long)path, 0L /* O_RDONLY */, 0L);
    if (fd < 0) return -1;
    long n = sc3(0 /* SYS_read */, fd, (long)buf, (long)(cap - 1));
    sc1(3 /* SYS_close */, fd);
    if (n >= 0) buf[n] = '\0';
    return (ssize_t)n;
}
static int os_path_exists(const char *path) {
    return sc4(269 /* SYS_faccessat */, -100L, (long)path, 0L /* F_OK */, 0L) == 0;
}

#else /* Standard POSIX Linux C99 */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <sched.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/syscall.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>
#if defined(__aarch64__)
#include <sys/auxv.h>
#endif

static inline void *os_mmap(size_t len, int shared) {
    int flags = (shared ? MAP_SHARED : MAP_PRIVATE) | MAP_ANONYMOUS;
    void *p = mmap(NULL, len, PROT_READ | PROT_WRITE, flags, -1, 0);
    return (p == MAP_FAILED) ? NULL : p;
}
static inline void os_munmap(void *p, size_t len) {
    if (p) munmap(p, len);
}
static inline long os_fork(void) { return (long)fork(); }
static inline void os_exit(int code) { _exit(code); }
static inline void os_exit_group(int code) { _exit(code); }
static inline long os_waitpid(long pid, int nohang) {
    int st = 0;
    return (long)waitpid((pid_t)pid, &st, nohang ? WNOHANG : 0);
}
static inline void os_futex_wait(volatile uint32_t *addr, uint32_t val, long timeout_ms) {
    struct timespec ts, *tsp = NULL;
    if (timeout_ms > 0) {
        ts.tv_sec = timeout_ms / 1000L;
        ts.tv_nsec = (timeout_ms % 1000L) * 1000000L;
        tsp = &ts;
    }
    (void)syscall(SYS_futex, (uint32_t *)addr, 0 /* FUTEX_WAIT */, val, tsp, NULL, 0);
}
static inline void os_futex_wake(volatile uint32_t *addr, int n) {
    (void)syscall(SYS_futex, (uint32_t *)addr, 1 /* FUTEX_WAKE */, n, NULL, NULL, 0);
}
static inline long os_getaffinity(size_t mask_bytes, unsigned char *mask) {
    return (long)syscall(SYS_sched_getaffinity, 0, mask_bytes, mask);
}
static inline long os_setaffinity(size_t mask_bytes, const unsigned char *mask) {
    return (long)syscall(SYS_sched_setaffinity, 0, mask_bytes, mask);
}
static inline uint64_t now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000ULL + (uint64_t)ts.tv_nsec;
}
static inline uint64_t thread_cpu_ns(void) {
#ifdef CLOCK_THREAD_CPUTIME_ID
    struct timespec ts;
    if (clock_gettime(CLOCK_THREAD_CPUTIME_ID, &ts) == 0) {
        return (uint64_t)ts.tv_sec * 1000000000ULL + (uint64_t)ts.tv_nsec;
    }
#endif
    return now_ns();
}
static inline void os_sleep_ms(long ms) {
    struct timespec ts = { ms / 1000L, (ms % 1000L) * 1000000L };
    nanosleep(&ts, NULL);
}
static inline ssize_t os_write_stdout(const char *buf, size_t len) {
    size_t off = 0;
    while (off < len) {
        ssize_t w = write(1, buf + off, len - off);
        if (w < 0 && errno == EINTR) continue;
        if (w <= 0) return (off > 0) ? (ssize_t)off : w;
        off += (size_t)w;
    }
    return (ssize_t)off;
}
static ssize_t os_read_file(const char *path, char *buf, size_t cap) {
    int fd = open(path, O_RDONLY);
    if (fd < 0) return -1;
    ssize_t n = read(fd, buf, cap - 1);
    close(fd);
    if (n >= 0) buf[n] = '\0';
    return n;
}
static int os_path_exists(const char *path) {
    return access(path, F_OK) == 0;
}
#endif

#if defined(__x86_64__)
#include <immintrin.h>
#if (__GNUC__ >= 8) || (defined(__clang_major__) && __clang_major__ >= 7)
#define SDP_HAVE_X86_VAES_ATTR 1
#endif
#elif defined(__aarch64__) && defined(__ARM_NEON)
#include <arm_neon.h>
#if (__GNUC__ >= 6) || defined(__clang__)
#define SDP_HAVE_ARM64_CRYPTO_ATTR 1
#endif
#endif

#include "cpuprobe_cc.h"

#define MAX_WORKERS 1024
#define CC_MODULES  8
#define CC_ARENA_BYTES  (640ULL * 1024ULL) /* 640 KiB > ~495 KiB peak 7-fn TU requirement */
#define LZ_CORPUS_BYTES (4ULL * 1024ULL * 1024ULL)
#define LZ_WIN_MASK     0x3FFFFU  /* 256 KiB sliding window */
#define LZ_HASH_SIZE    65536U

/* ---------------- String / Number Output Helpers (Zero printf) ---------------- */
typedef struct {
    char *buf;
    size_t cap;
    size_t len;
} out_buf_t;

static void ob_str(out_buf_t *o, const char *s) {
    while (*s && o->len + 1 < o->cap) o->buf[o->len++] = *s++;
}
static void ob_u64(out_buf_t *o, uint64_t v) {
    char tmp[32]; int n = 0;
    if (v == 0) tmp[n++] = '0';
    while (v > 0) { tmp[n++] = (char)('0' + (v % 10)); v /= 10; }
    while (n > 0 && o->len + 1 < o->cap) o->buf[o->len++] = tmp[--n];
}
static void ob_dec1(out_buf_t *o, uint64_t tenths) {
    ob_u64(o, tenths / 10ULL);
    if (o->len + 2 < o->cap) {
        o->buf[o->len++] = '.';
        o->buf[o->len++] = (char)('0' + (tenths % 10ULL));
    }
}
static void ob_dec2(out_buf_t *o, uint64_t hundredths) {
    ob_u64(o, hundredths / 100ULL);
    if (o->len + 3 < o->cap) {
        uint64_t r = hundredths % 100ULL;
        o->buf[o->len++] = '.';
        o->buf[o->len++] = (char)('0' + (r / 10ULL));
        o->buf[o->len++] = (char)('0' + (r % 10ULL));
    }
}
static void ob_kv_str(out_buf_t *o, const char *k, const char *v) {
    ob_str(o, k); ob_str(o, "="); ob_str(o, v); ob_str(o, "\n");
}
static void ob_kv_u64(out_buf_t *o, const char *k, uint64_t v) {
    ob_str(o, k); ob_str(o, "="); ob_u64(o, v); ob_str(o, "\n");
}
static void ob_kv_dec1(out_buf_t *o, const char *k, uint64_t tenths) {
    ob_str(o, k); ob_str(o, "="); ob_dec1(o, tenths); ob_str(o, "\n");
}
static inline uint64_t rate_mbs_tenths(uint64_t bytes, uint64_t dt_ns) {
    if (dt_ns == 0 || bytes == 0) return 0;
    double mbs = ((double)bytes * 1000000000.0) / ((double)dt_ns * 1048576.0);
    return (uint64_t)(mbs * 10.0 + 0.5);
}
static inline uint64_t rate_klocs_tenths(uint64_t lines, uint64_t dt_ns) {
    if (dt_ns == 0 || lines == 0) return 0;
    double klocs = ((double)lines * 1000000.0) / (double)dt_ns;
    return (uint64_t)(klocs * 10.0 + 0.5);
}
static inline uint64_t rate_gflops_tenths(uint64_t flops, uint64_t dt_ns) {
    if (dt_ns == 0 || flops == 0) return 0;
    double gf = (double)flops / (double)dt_ns;
    return (uint64_t)(gf * 10.0 + 0.5);
}

/* ---------------- CPUID / Runtime ISA Capability Dispatch ---------------- */
enum {
    FMA_ISA_SCALAR = 0,
    FMA_ISA_SSE2   = 1,
    FMA_ISA_AVX2   = 2,
    FMA_ISA_AVX512 = 3,
    FMA_ISA_NEON   = 4
};
enum {
    AES_ISA_SOFT   = 0,
    AES_ISA_AESNI  = 1,
    AES_ISA_VAES   = 2,
    AES_ISA_ARMCE  = 3
};

static int g_fma_isa = FMA_ISA_SCALAR;
static int g_aes_isa = AES_ISA_SOFT;

static void detect_isa_caps(void) {
#if defined(__x86_64__)
    uint32_t eax, ebx, ecx, edx, max_leaf;
    __asm__ volatile("cpuid" : "=a"(max_leaf), "=b"(ebx), "=c"(ecx), "=d"(edx) : "a"(0));
    if (max_leaf < 1) return;
    __asm__ volatile("cpuid" : "=a"(eax), "=b"(ebx), "=c"(ecx), "=d"(edx) : "a"(1), "c"(0));
    int has_sse2    = (edx >> 26) & 1;
    int has_pclmul  = (ecx >> 1) & 1;
    int has_fma     = (ecx >> 12) & 1;
    int has_aes     = (ecx >> 25) & 1;
    int has_ssse3   = (ecx >> 9) & 1;
    int has_osxsave = (ecx >> 27) & 1;
    int has_avx     = (ecx >> 28) & 1;

    if (has_sse2) g_fma_isa = FMA_ISA_SSE2;
    if (has_sse2 && has_ssse3 && has_aes && has_pclmul) g_aes_isa = AES_ISA_AESNI;

    uint64_t xcr0 = 0;
    if (has_osxsave && has_avx) {
        uint32_t xlo, xhi;
        __asm__ volatile("xgetbv" : "=a"(xlo), "=d"(xhi) : "c"(0));
        xcr0 = ((uint64_t)xhi << 32) | xlo;
    }
    int os_avx    = ((xcr0 & 0x6ULL) == 0x6ULL);
    int os_avx512 = ((xcr0 & 0xE6ULL) == 0xE6ULL);

    if (max_leaf >= 7 && os_avx) {
        uint32_t b7, c7, d7;
        __asm__ volatile("cpuid" : "=a"(eax), "=b"(b7), "=c"(c7), "=d"(d7) : "a"(7), "c"(0));
        int has_avx2       = (b7 >> 5) & 1;
        int has_avx512f    = (b7 >> 16) & 1;
        int has_vaes       = (c7 >> 9) & 1;
        int has_vpclmulqdq = (c7 >> 10) & 1;

        if (has_avx2 && has_fma) g_fma_isa = FMA_ISA_AVX2;
        if (os_avx512 && has_avx512f && has_fma) g_fma_isa = FMA_ISA_AVX512;
#ifdef SDP_HAVE_X86_VAES_ATTR
        if (has_avx2 && has_aes && has_vaes && has_vpclmulqdq) g_aes_isa = AES_ISA_VAES;
#endif
    }
#elif defined(__aarch64__)
#if defined(__ARM_NEON)
    g_fma_isa = FMA_ISA_NEON;
#endif
#if defined(SDP_HAVE_ARM64_CRYPTO_ATTR) || defined(__ARM_FEATURE_CRYPTO)
    {
        unsigned long hwc = getauxval(16UL /* AT_HWCAP */);
        /* Linux arm64 uapi HWCAP_AES = (1 << 3), HWCAP_PMULL = (1 << 4) */
        if ((hwc & ((1UL << 3) | (1UL << 4))) == ((1UL << 3) | (1UL << 4))) {
            g_aes_isa = AES_ISA_ARMCE;
        }
    }
#endif
#endif
}

static const char *fma_isa_name(int id) {
    switch (id) {
        case FMA_ISA_AVX512: return "AVX-512";
        case FMA_ISA_AVX2:   return "AVX2-FMA";
        case FMA_ISA_SSE2:   return "SSE2";
        case FMA_ISA_NEON:   return "NEON";
        default:             return "Scalar";
    }
}
static const char *aes_isa_name(int id) {
    switch (id) {
        case AES_ISA_VAES:  return "VAES-256";
        case AES_ISA_AESNI: return "AES-NI";
        case AES_ISA_ARMCE: return "ARMv8-CE";
        default:            return "Soft-AES";
    }
}

/* ---------------- FIPS-197 AES-256-GCM (CTR + GHASH) Engine ---------------- */
static const uint8_t AES_SBOX[256] = {
    0x63,0x7c,0x77,0x7b,0xf2,0x6b,0x6f,0xc5,0x30,0x01,0x67,0x2b,0xfe,0xd7,0xab,0x76,
    0xca,0x82,0xc9,0x7d,0xfa,0x59,0x47,0xf0,0xad,0xd4,0xa2,0xaf,0x9c,0xa4,0x72,0xc0,
    0xb7,0xfd,0x93,0x26,0x36,0x3f,0xf7,0xcc,0x34,0xa5,0xe5,0xf1,0x71,0xd8,0x31,0x15,
    0x04,0xc7,0x23,0xc3,0x18,0x96,0x05,0x9a,0x07,0x12,0x80,0xe2,0xeb,0x27,0xb2,0x75,
    0x09,0x83,0x2c,0x1a,0x1b,0x6e,0x5a,0xa0,0x52,0x3b,0xd6,0xb3,0x29,0xe3,0x2f,0x84,
    0x53,0xd1,0x00,0xed,0x20,0xfc,0xb1,0x5b,0x6a,0xcb,0xbe,0x39,0x4a,0x4c,0x58,0xcf,
    0xd0,0xef,0xaa,0xfb,0x43,0x4d,0x33,0x85,0x45,0xf9,0x02,0x7f,0x50,0x3c,0x9f,0xa8,
    0x51,0xa3,0x40,0x8f,0x92,0x9d,0x38,0xf5,0xbc,0xb6,0xda,0x21,0x10,0xff,0xf3,0xd2,
    0xcd,0x0c,0x13,0xec,0x5f,0x97,0x44,0x17,0xc4,0xa7,0x7e,0x3d,0x64,0x5d,0x19,0x73,
    0x60,0x81,0x4f,0xdc,0x22,0x2a,0x90,0x88,0x46,0xee,0xb8,0x14,0xde,0x5e,0x0b,0xdb,
    0xe0,0x32,0x3a,0x0a,0x49,0x06,0x24,0x5c,0xc2,0xd3,0xac,0x62,0x91,0x95,0xe4,0x79,
    0xe7,0xc8,0x37,0x6d,0x8d,0xd5,0x4e,0xa9,0x6c,0x56,0xf4,0xea,0x65,0x7a,0xae,0x08,
    0xba,0x78,0x25,0x2e,0x1c,0xa6,0xb4,0xc6,0xe8,0xdd,0x74,0x1f,0x4b,0xbd,0x8b,0x8a,
    0x70,0x3e,0xb5,0x66,0x48,0x03,0xf6,0x0e,0x61,0x35,0x57,0xb9,0x86,0xc1,0x1d,0x9e,
    0xe1,0xf8,0x98,0x11,0x69,0xd9,0x8e,0x94,0x9b,0x1e,0x87,0xe9,0xce,0x55,0x28,0xdf,
    0x8c,0xa1,0x89,0x0d,0xbf,0xe6,0x42,0x68,0x41,0x99,0x2d,0x0f,0xb0,0x54,0xbb,0x16
};

static uint32_t g_aes_te0[256], g_aes_te1[256], g_aes_te2[256], g_aes_te3[256];

static inline uint8_t gf_xtime(uint8_t x) {
    return (uint8_t)((x << 1) ^ ((x & 0x80) ? 0x1B : 0));
}

static void aes_init_tables(void) {
    for (int i = 0; i < 256; i++) {
        uint8_t s = AES_SBOX[i];
        uint8_t s2 = gf_xtime(s);
        uint8_t s3 = s2 ^ s;
        g_aes_te0[i] = ((uint32_t)s2 << 24) | ((uint32_t)s << 16)  | ((uint32_t)s << 8)  | (uint32_t)s3;
        g_aes_te1[i] = ((uint32_t)s3 << 24) | ((uint32_t)s2 << 16) | ((uint32_t)s << 8)  | (uint32_t)s;
        g_aes_te2[i] = ((uint32_t)s << 24)  | ((uint32_t)s3 << 16) | ((uint32_t)s2 << 8) | (uint32_t)s;
        g_aes_te3[i] = ((uint32_t)s << 24)  | ((uint32_t)s << 16)  | ((uint32_t)s3 << 8) | (uint32_t)s2;
    }
}

static void aes256_expand_key(const uint8_t key[32], uint8_t rk[15][16]) {
    uint8_t w[240];
    for (int i = 0; i < 32; i++) w[i] = key[i];
    uint8_t rcon = 0x01;
    for (int i = 8; i < 60; i++) {
        uint8_t t[4] = { w[(i - 1) * 4 + 0], w[(i - 1) * 4 + 1], w[(i - 1) * 4 + 2], w[(i - 1) * 4 + 3] };
        if (i % 8 == 0) {
            uint8_t u = t[0];
            t[0] = AES_SBOX[t[1]] ^ rcon;
            t[1] = AES_SBOX[t[2]];
            t[2] = AES_SBOX[t[3]];
            t[3] = AES_SBOX[u];
            rcon = gf_xtime(rcon);
        } else if (i % 8 == 4) {
            t[0] = AES_SBOX[t[0]]; t[1] = AES_SBOX[t[1]];
            t[2] = AES_SBOX[t[2]]; t[3] = AES_SBOX[t[3]];
        }
        for (int k = 0; k < 4; k++) w[i * 4 + k] = w[(i - 8) * 4 + k] ^ t[k];
    }
    for (int r = 0; r < 15; r++) {
        for (int b = 0; b < 16; b++) rk[r][b] = w[r * 16 + b];
    }
}

static inline uint32_t rd_be32(const uint8_t *p) {
    return ((uint32_t)p[0] << 24) | ((uint32_t)p[1] << 16) | ((uint32_t)p[2] << 8) | (uint32_t)p[3];
}
static inline void wr_be32(uint8_t *p, uint32_t v) {
    p[0] = (uint8_t)(v >> 24); p[1] = (uint8_t)(v >> 16);
    p[2] = (uint8_t)(v >> 8);  p[3] = (uint8_t)v;
}

static void aes256_enc_soft_block(const uint8_t rk[15][16], const uint8_t in[16], uint8_t out[16]) {
    uint32_t rk_w[60];
    for (int r = 0; r < 15; r++) {
        for (int k = 0; k < 4; k++) rk_w[r * 4 + k] = rd_be32(&rk[r][k * 4]);
    }
    uint32_t s0 = rd_be32(in + 0) ^ rk_w[0];
    uint32_t s1 = rd_be32(in + 4) ^ rk_w[1];
    uint32_t s2 = rd_be32(in + 8) ^ rk_w[2];
    uint32_t s3 = rd_be32(in + 12) ^ rk_w[3];
    for (int r = 1; r < 14; r++) {
        uint32_t t0 = g_aes_te0[s0 >> 24] ^ g_aes_te1[(s1 >> 16) & 255] ^ g_aes_te2[(s2 >> 8) & 255] ^ g_aes_te3[s3 & 255] ^ rk_w[r * 4 + 0];
        uint32_t t1 = g_aes_te0[s1 >> 24] ^ g_aes_te1[(s2 >> 16) & 255] ^ g_aes_te2[(s3 >> 8) & 255] ^ g_aes_te3[s0 & 255] ^ rk_w[r * 4 + 1];
        uint32_t t2 = g_aes_te0[s2 >> 24] ^ g_aes_te1[(s3 >> 16) & 255] ^ g_aes_te2[(s0 >> 8) & 255] ^ g_aes_te3[s1 & 255] ^ rk_w[r * 4 + 2];
        uint32_t t3 = g_aes_te0[s3 >> 24] ^ g_aes_te1[(s0 >> 16) & 255] ^ g_aes_te2[(s1 >> 8) & 255] ^ g_aes_te3[s2 & 255] ^ rk_w[r * 4 + 3];
        s0 = t0; s1 = t1; s2 = t2; s3 = t3;
    }
    wr_be32(out + 0,  (((uint32_t)AES_SBOX[s0 >> 24] << 24) | ((uint32_t)AES_SBOX[(s1 >> 16) & 255] << 16) | ((uint32_t)AES_SBOX[(s2 >> 8) & 255] << 8) | (uint32_t)AES_SBOX[s3 & 255]) ^ rk_w[56]);
    wr_be32(out + 4,  (((uint32_t)AES_SBOX[s1 >> 24] << 24) | ((uint32_t)AES_SBOX[(s2 >> 16) & 255] << 16) | ((uint32_t)AES_SBOX[(s3 >> 8) & 255] << 8) | (uint32_t)AES_SBOX[s0 & 255]) ^ rk_w[57]);
    wr_be32(out + 8,  (((uint32_t)AES_SBOX[s2 >> 24] << 24) | ((uint32_t)AES_SBOX[(s3 >> 16) & 255] << 16) | ((uint32_t)AES_SBOX[(s0 >> 8) & 255] << 8) | (uint32_t)AES_SBOX[s1 & 255]) ^ rk_w[58]);
    wr_be32(out + 12, (((uint32_t)AES_SBOX[s3 >> 24] << 24) | ((uint32_t)AES_SBOX[(s0 >> 16) & 255] << 16) | ((uint32_t)AES_SBOX[(s1 >> 8) & 255] << 8) | (uint32_t)AES_SBOX[s2 & 255]) ^ rk_w[59]);
}

/* Standards-compliant NIST SP 800-38D AES-256-GCM (GCTR inc32(J0) + GF(2^128) GHASH + E_K(J0))
 * Verified at startup against official NIST SP 800-38D Appendix B Test Case 15 & 192B KAT. */
static void ghash_mul_soft(uint8_t x[16], const uint8_t h[16]) {
    uint64_t zh = 0, zl = 0, vh = 0, vl = 0;
    for (int i = 0; i < 8; i++) {
        vh = (vh << 8) | h[i];
        vl = (vl << 8) | h[i + 8];
    }
    for (int i = 0; i < 16; i++) {
        uint8_t xb = x[i];
        for (int b = 7; b >= 0; b--) {
            uint64_t m = 0ULL - (uint64_t)((xb >> b) & 1U);
            zh ^= vh & m;
            zl ^= vl & m;
            uint64_t lsb = vl & 1ULL;
            vl = (vl >> 1) | (vh << 63);
            vh = (vh >> 1) ^ (0xE100000000000000ULL & (0ULL - lsb));
        }
    }
    for (int i = 7; i >= 0; i--) {
        x[i] = (uint8_t)zh; zh >>= 8;
        x[i + 8] = (uint8_t)zl; zl >>= 8;
    }
}

static void aes256_gcm_seal_soft(const uint8_t rk[15][16], const uint8_t iv12[12],
                                 uint8_t *buf, size_t bytes, uint8_t tag_out[16]) {
    uint8_t z16[16] = {0}, h[16], j0[16], ek0[16], ctr[16], ks[16], g[16] = {0};
    aes256_enc_soft_block(rk, z16, h);
    memcpy(j0, iv12, 12);
    j0[12] = 0; j0[13] = 0; j0[14] = 0; j0[15] = 1;
    aes256_enc_soft_block(rk, j0, ek0);
    memcpy(ctr, iv12, 12);
    uint32_t c32 = 2U;
    for (size_t off = 0; off + 16 <= bytes; off += 16, c32++) {
        ctr[12] = (uint8_t)(c32 >> 24); ctr[13] = (uint8_t)(c32 >> 16);
        ctr[14] = (uint8_t)(c32 >> 8);  ctr[15] = (uint8_t)c32;
        aes256_enc_soft_block(rk, ctr, ks);
        for (int i = 0; i < 16; i++) {
            buf[off + i] ^= ks[i];
            g[i] ^= buf[off + i];
        }
        ghash_mul_soft(g, h);
    }
    uint64_t bitlen = (uint64_t)bytes * 8ULL;
    for (int i = 0; i < 8; i++) g[8 + i] ^= (uint8_t)(bitlen >> (56 - i * 8));
    ghash_mul_soft(g, h);
    for (int i = 0; i < 16; i++) tag_out[i] = g[i] ^ ek0[i];
}

static inline void gcm_iv_from_ctr(uint64_t ctr0, uint8_t iv12[12]) {
    iv12[0] = 0xCA; iv12[1] = 0xFE; iv12[2] = 0xBA; iv12[3] = 0xBE;
    for (int i = 0; i < 8; i++) iv12[4 + i] = (uint8_t)(ctr0 >> (56 - i * 8));
}

static uint64_t aes256_gcm_kern_soft(const uint8_t rk[15][16], uint8_t *buf, size_t bytes, uint64_t ctr0) {
    uint8_t iv12[12], tag[16];
    gcm_iv_from_ctr(ctr0, iv12);
    aes256_gcm_seal_soft(rk, iv12, buf, bytes, tag);
    uint64_t t64 = 0;
    memcpy(&t64, tag, 8);
    return t64;
}

#if defined(__x86_64__)
__attribute__((target("ssse3,aes,pclmul,sse2")))
static inline __m128i gcm_bswap128(__m128i x) {
    const __m128i shuf = _mm_set_epi8(0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15);
    return _mm_shuffle_epi8(x, shuf);
}

__attribute__((target("ssse3,aes,pclmul,sse2")))
static inline void gcm_clmul_raw(__m128i a, __m128i b, __m128i *r_lo, __m128i *r_hi) {
    __m128i tmp3 = _mm_clmulepi64_si128(a, b, 0x00);
    __m128i tmp6 = _mm_clmulepi64_si128(a, b, 0x11);
    __m128i tmp4 = _mm_xor_si128(_mm_shuffle_epi32(a, 78), a);
    __m128i tmp5 = _mm_xor_si128(_mm_shuffle_epi32(b, 78), b);
    tmp4 = _mm_clmulepi64_si128(tmp4, tmp5, 0x00);
    tmp4 = _mm_xor_si128(tmp4, _mm_xor_si128(tmp3, tmp6));
    *r_lo = _mm_xor_si128(tmp3, _mm_slli_si128(tmp4, 8));
    *r_hi = _mm_xor_si128(tmp6, _mm_srli_si128(tmp4, 8));
}

__attribute__((target("ssse3,aes,pclmul,sse2")))
static inline __m128i gcm_reduce_intel(__m128i tmp3, __m128i tmp6) {
    __m128i tmp7 = _mm_srli_epi32(tmp3, 31);
    __m128i tmp8 = _mm_srli_epi32(tmp6, 31);
    tmp3 = _mm_slli_epi32(tmp3, 1);
    tmp6 = _mm_slli_epi32(tmp6, 1);
    __m128i tmp9 = _mm_srli_si128(tmp7, 12);
    tmp8 = _mm_slli_si128(tmp8, 4);
    tmp7 = _mm_slli_si128(tmp7, 4);
    tmp3 = _mm_or_si128(tmp3, tmp7);
    tmp6 = _mm_or_si128(_mm_or_si128(tmp6, tmp8), tmp9);
    tmp7 = _mm_xor_si128(_mm_xor_si128(_mm_slli_epi32(tmp3, 31), _mm_slli_epi32(tmp3, 30)), _mm_slli_epi32(tmp3, 25));
    tmp8 = _mm_srli_si128(tmp7, 4);
    tmp3 = _mm_xor_si128(tmp3, _mm_slli_si128(tmp7, 12));
    __m128i tmp2 = _mm_xor_si128(_mm_xor_si128(_mm_srli_epi32(tmp3, 1), _mm_srli_epi32(tmp3, 2)),
                                 _mm_xor_si128(_mm_srli_epi32(tmp3, 7), tmp8));
    return _mm_xor_si128(tmp6, _mm_xor_si128(tmp3, tmp2));
}

__attribute__((target("ssse3,aes,pclmul,sse2")))
static inline __m128i gcm_mul128(__m128i a, __m128i b) {
    __m128i lo, hi;
    gcm_clmul_raw(a, b, &lo, &hi);
    return gcm_reduce_intel(lo, hi);
}

__attribute__((target("ssse3,aes,pclmul,sse2")))
static inline __m128i aes256_enc1_ni(__m128i b, const __m128i k[15]) {
    b = _mm_xor_si128(b, k[0]);
    for (int r = 1; r < 14; r++) b = _mm_aesenc_si128(b, k[r]);
    return _mm_aesenclast_si128(b, k[14]);
}

__attribute__((target("ssse3,aes,pclmul,sse2")))
static void aes256_ni_test_block(const uint8_t rk[15][16], const uint8_t in[16], uint8_t out[16]) {
    __m128i k[15];
    for (int r = 0; r < 15; r++) k[r] = _mm_loadu_si128((const __m128i *)rk[r]);
    _mm_storeu_si128((__m128i *)out, aes256_enc1_ni(_mm_loadu_si128((const __m128i *)in), k));
}

__attribute__((target("ssse3,aes,pclmul,sse2")))
static void aes256_gcm_seal_aesni(const uint8_t rk[15][16], const uint8_t iv12[12],
                                  uint8_t *buf, size_t bytes, uint8_t tag_out[16]) {
    __m128i k[15];
    for (int r = 0; r < 15; r++) k[r] = _mm_loadu_si128((const __m128i *)rk[r]);
    __m128i h1 = gcm_bswap128(aes256_enc1_ni(_mm_setzero_si128(), k));
    __m128i hp[9];
    hp[1] = h1;
    for (int i = 2; i <= 8; i++) hp[i] = gcm_mul128(hp[i - 1], h1);

    uint8_t j0_b[16];
    memcpy(j0_b, iv12, 12);
    j0_b[12] = 0; j0_b[13] = 0; j0_b[14] = 0; j0_b[15] = 1;
    __m128i ek0 = aes256_enc1_ni(_mm_loadu_si128((const __m128i *)j0_b), k);
    __m128i ctr_le = gcm_bswap128(_mm_loadu_si128((const __m128i *)j0_b));
    __m128i inc8 = _mm_set_epi32(0, 0, 0, 8);
    __m128i c0 = _mm_add_epi32(ctr_le, _mm_set_epi32(0,0,0,1));
    __m128i c1 = _mm_add_epi32(ctr_le, _mm_set_epi32(0,0,0,2));
    __m128i c2 = _mm_add_epi32(ctr_le, _mm_set_epi32(0,0,0,3));
    __m128i c3 = _mm_add_epi32(ctr_le, _mm_set_epi32(0,0,0,4));
    __m128i c4 = _mm_add_epi32(ctr_le, _mm_set_epi32(0,0,0,5));
    __m128i c5 = _mm_add_epi32(ctr_le, _mm_set_epi32(0,0,0,6));
    __m128i c6 = _mm_add_epi32(ctr_le, _mm_set_epi32(0,0,0,7));
    __m128i c7 = _mm_add_epi32(ctr_le, _mm_set_epi32(0,0,0,8));

    __m128i g = _mm_setzero_si128();
    size_t off = 0;
    for (; off + 128 <= bytes; off += 128) {
        __m128i b0 = _mm_xor_si128(gcm_bswap128(c0), k[0]);
        __m128i b1 = _mm_xor_si128(gcm_bswap128(c1), k[0]);
        __m128i b2 = _mm_xor_si128(gcm_bswap128(c2), k[0]);
        __m128i b3 = _mm_xor_si128(gcm_bswap128(c3), k[0]);
        __m128i b4 = _mm_xor_si128(gcm_bswap128(c4), k[0]);
        __m128i b5 = _mm_xor_si128(gcm_bswap128(c5), k[0]);
        __m128i b6 = _mm_xor_si128(gcm_bswap128(c6), k[0]);
        __m128i b7 = _mm_xor_si128(gcm_bswap128(c7), k[0]);
        c0 = _mm_add_epi32(c0, inc8); c1 = _mm_add_epi32(c1, inc8);
        c2 = _mm_add_epi32(c2, inc8); c3 = _mm_add_epi32(c3, inc8);
        c4 = _mm_add_epi32(c4, inc8); c5 = _mm_add_epi32(c5, inc8);
        c6 = _mm_add_epi32(c6, inc8); c7 = _mm_add_epi32(c7, inc8);
        for (int r = 1; r < 14; r++) {
            __m128i kr = k[r];
            b0 = _mm_aesenc_si128(b0, kr); b1 = _mm_aesenc_si128(b1, kr);
            b2 = _mm_aesenc_si128(b2, kr); b3 = _mm_aesenc_si128(b3, kr);
            b4 = _mm_aesenc_si128(b4, kr); b5 = _mm_aesenc_si128(b5, kr);
            b6 = _mm_aesenc_si128(b6, kr); b7 = _mm_aesenc_si128(b7, kr);
        }
        __m128i kl = k[14];
        b0 = _mm_xor_si128(_mm_aesenclast_si128(b0, kl), _mm_loadu_si128((const __m128i *)(buf + off + 0)));
        b1 = _mm_xor_si128(_mm_aesenclast_si128(b1, kl), _mm_loadu_si128((const __m128i *)(buf + off + 16)));
        b2 = _mm_xor_si128(_mm_aesenclast_si128(b2, kl), _mm_loadu_si128((const __m128i *)(buf + off + 32)));
        b3 = _mm_xor_si128(_mm_aesenclast_si128(b3, kl), _mm_loadu_si128((const __m128i *)(buf + off + 48)));
        b4 = _mm_xor_si128(_mm_aesenclast_si128(b4, kl), _mm_loadu_si128((const __m128i *)(buf + off + 64)));
        b5 = _mm_xor_si128(_mm_aesenclast_si128(b5, kl), _mm_loadu_si128((const __m128i *)(buf + off + 80)));
        b6 = _mm_xor_si128(_mm_aesenclast_si128(b6, kl), _mm_loadu_si128((const __m128i *)(buf + off + 96)));
        b7 = _mm_xor_si128(_mm_aesenclast_si128(b7, kl), _mm_loadu_si128((const __m128i *)(buf + off + 112)));

        _mm_storeu_si128((__m128i *)(buf + off + 0), b0);
        _mm_storeu_si128((__m128i *)(buf + off + 16), b1);
        _mm_storeu_si128((__m128i *)(buf + off + 32), b2);
        _mm_storeu_si128((__m128i *)(buf + off + 48), b3);
        _mm_storeu_si128((__m128i *)(buf + off + 64), b4);
        _mm_storeu_si128((__m128i *)(buf + off + 80), b5);
        _mm_storeu_si128((__m128i *)(buf + off + 96), b6);
        _mm_storeu_si128((__m128i *)(buf + off + 112), b7);

        /* 8-way aggregated NIST SP 800-38D GF(2^128) GHASH reduction */
        __m128i x0 = _mm_xor_si128(gcm_bswap128(b0), g);
        __m128i alo, ahi, tlo, thi;
        gcm_clmul_raw(x0, hp[8], &alo, &ahi);
        gcm_clmul_raw(gcm_bswap128(b1), hp[7], &tlo, &thi); alo = _mm_xor_si128(alo, tlo); ahi = _mm_xor_si128(ahi, thi);
        gcm_clmul_raw(gcm_bswap128(b2), hp[6], &tlo, &thi); alo = _mm_xor_si128(alo, tlo); ahi = _mm_xor_si128(ahi, thi);
        gcm_clmul_raw(gcm_bswap128(b3), hp[5], &tlo, &thi); alo = _mm_xor_si128(alo, tlo); ahi = _mm_xor_si128(ahi, thi);
        gcm_clmul_raw(gcm_bswap128(b4), hp[4], &tlo, &thi); alo = _mm_xor_si128(alo, tlo); ahi = _mm_xor_si128(ahi, thi);
        gcm_clmul_raw(gcm_bswap128(b5), hp[3], &tlo, &thi); alo = _mm_xor_si128(alo, tlo); ahi = _mm_xor_si128(ahi, thi);
        gcm_clmul_raw(gcm_bswap128(b6), hp[2], &tlo, &thi); alo = _mm_xor_si128(alo, tlo); ahi = _mm_xor_si128(ahi, thi);
        gcm_clmul_raw(gcm_bswap128(b7), hp[1], &tlo, &thi); alo = _mm_xor_si128(alo, tlo); ahi = _mm_xor_si128(ahi, thi);
        g = gcm_reduce_intel(alo, ahi);
    }
    for (; off + 16 <= bytes; off += 16) {
        __m128i ks = aes256_enc1_ni(gcm_bswap128(c0), k);
        c0 = _mm_add_epi32(c0, _mm_set_epi32(0,0,0,1));
        __m128i ct = _mm_xor_si128(ks, _mm_loadu_si128((const __m128i *)(buf + off)));
        _mm_storeu_si128((__m128i *)(buf + off), ct);
        g = gcm_mul128(_mm_xor_si128(g, gcm_bswap128(ct)), h1);
    }
    __m128i len_blk = _mm_set_epi64x(0, (long long)((uint64_t)bytes * 8ULL));
    g = gcm_mul128(_mm_xor_si128(g, len_blk), h1);
    _mm_storeu_si128((__m128i *)tag_out, _mm_xor_si128(gcm_bswap128(g), ek0));
}

__attribute__((target("ssse3,aes,pclmul,sse2")))
static uint64_t aes256_gcm_kern_aesni(const uint8_t rk[15][16], uint8_t *buf, size_t bytes, uint64_t ctr0) {
    uint8_t iv12[12], tag[16];
    gcm_iv_from_ctr(ctr0, iv12);
    aes256_gcm_seal_aesni(rk, iv12, buf, bytes, tag);
    uint64_t t64 = 0;
    memcpy(&t64, tag, 8);
    return t64;
}

#ifdef SDP_HAVE_X86_VAES_ATTR
__attribute__((target("avx2,vaes,vpclmulqdq,ssse3,aes,pclmul")))
static inline __m256i gcm_bswap256(__m256i x) {
    const __m256i shuf = _mm256_set_epi8(
        0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,
        0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15);
    return _mm256_shuffle_epi8(x, shuf);
}

__attribute__((target("avx2,vaes,vpclmulqdq,ssse3,aes,pclmul")))
static inline void gcm_vpclmul_2x(__m256i a, __m256i b, __m256i *r_lo, __m256i *r_hi) {
    __m256i tmp3 = _mm256_clmulepi64_epi128(a, b, 0x00);
    __m256i tmp6 = _mm256_clmulepi64_epi128(a, b, 0x11);
    __m256i tmp4 = _mm256_xor_si256(_mm256_shuffle_epi32(a, 78), a);
    __m256i tmp5 = _mm256_xor_si256(_mm256_shuffle_epi32(b, 78), b);
    tmp4 = _mm256_clmulepi64_epi128(tmp4, tmp5, 0x00);
    tmp4 = _mm256_xor_si256(tmp4, _mm256_xor_si256(tmp3, tmp6));
    *r_lo = _mm256_xor_si256(tmp3, _mm256_slli_si256(tmp4, 8));
    *r_hi = _mm256_xor_si256(tmp6, _mm256_srli_si256(tmp4, 8));
}

__attribute__((target("avx2,vaes,vpclmulqdq,ssse3,aes,pclmul")))
static void aes256_vaes_test_block(const uint8_t rk[15][16], const uint8_t in[16], uint8_t out[16]) {
    __m256i v = _mm256_broadcastsi128_si256(_mm_loadu_si128((const __m128i *)in));
    v = _mm256_xor_si256(v, _mm256_broadcastsi128_si256(_mm_loadu_si128((const __m128i *)rk[0])));
    for (int r = 1; r < 14; r++) {
        v = _mm256_aesenc_epi128(v, _mm256_broadcastsi128_si256(_mm_loadu_si128((const __m128i *)rk[r])));
    }
    v = _mm256_aesenclast_epi128(v, _mm256_broadcastsi128_si256(_mm_loadu_si128((const __m128i *)rk[14])));
    _mm_storeu_si128((__m128i *)out, _mm256_castsi256_si128(v));
}

__attribute__((target("avx2,vaes,vpclmulqdq,ssse3,aes,pclmul")))
static void aes256_gcm_seal_vaes(const uint8_t rk[15][16], const uint8_t iv12[12],
                                 uint8_t *buf, size_t bytes, uint8_t tag_out[16]) {
    __m128i k1[15];
    __m256i k2[15];
    for (int r = 0; r < 15; r++) {
        k1[r] = _mm_loadu_si128((const __m128i *)rk[r]);
        k2[r] = _mm256_broadcastsi128_si256(k1[r]);
    }
    __m128i h1 = gcm_bswap128(aes256_enc1_ni(_mm_setzero_si128(), k1));
    __m128i hp[9];
    hp[1] = h1;
    for (int i = 2; i <= 8; i++) hp[i] = gcm_mul128(hp[i - 1], h1);
    __m256i hp87 = _mm256_set_m128i(hp[7], hp[8]);
    __m256i hp65 = _mm256_set_m128i(hp[5], hp[6]);
    __m256i hp43 = _mm256_set_m128i(hp[3], hp[4]);
    __m256i hp21 = _mm256_set_m128i(hp[1], hp[2]);

    uint8_t j0_b[16];
    memcpy(j0_b, iv12, 12);
    j0_b[12] = 0; j0_b[13] = 0; j0_b[14] = 0; j0_b[15] = 1;
    __m128i ek0 = aes256_enc1_ni(_mm_loadu_si128((const __m128i *)j0_b), k1);
    __m128i ctr_le = gcm_bswap128(_mm_loadu_si128((const __m128i *)j0_b));
    __m256i base2 = _mm256_broadcastsi128_si256(ctr_le);
    __m256i inc8 = _mm256_set_epi32(0,0,0,8, 0,0,0,8);
    __m256i c0 = _mm256_add_epi32(base2, _mm256_set_epi32(0,0,0,2, 0,0,0,1));
    __m256i c1 = _mm256_add_epi32(base2, _mm256_set_epi32(0,0,0,4, 0,0,0,3));
    __m256i c2 = _mm256_add_epi32(base2, _mm256_set_epi32(0,0,0,6, 0,0,0,5));
    __m256i c3 = _mm256_add_epi32(base2, _mm256_set_epi32(0,0,0,8, 0,0,0,7));

    __m128i g = _mm_setzero_si128();
    size_t off = 0;
    for (; off + 128 <= bytes; off += 128) {
        __m256i v0 = _mm256_xor_si256(gcm_bswap256(c0), k2[0]);
        __m256i v1 = _mm256_xor_si256(gcm_bswap256(c1), k2[0]);
        __m256i v2 = _mm256_xor_si256(gcm_bswap256(c2), k2[0]);
        __m256i v3 = _mm256_xor_si256(gcm_bswap256(c3), k2[0]);
        c0 = _mm256_add_epi32(c0, inc8); c1 = _mm256_add_epi32(c1, inc8);
        c2 = _mm256_add_epi32(c2, inc8); c3 = _mm256_add_epi32(c3, inc8);
        for (int r = 1; r < 14; r++) {
            __m256i kr = k2[r];
            v0 = _mm256_aesenc_epi128(v0, kr); v1 = _mm256_aesenc_epi128(v1, kr);
            v2 = _mm256_aesenc_epi128(v2, kr); v3 = _mm256_aesenc_epi128(v3, kr);
        }
        __m256i kl = k2[14];
        v0 = _mm256_xor_si256(_mm256_aesenclast_epi128(v0, kl), _mm256_loadu_si256((const __m256i *)(buf + off + 0)));
        v1 = _mm256_xor_si256(_mm256_aesenclast_epi128(v1, kl), _mm256_loadu_si256((const __m256i *)(buf + off + 32)));
        v2 = _mm256_xor_si256(_mm256_aesenclast_epi128(v2, kl), _mm256_loadu_si256((const __m256i *)(buf + off + 64)));
        v3 = _mm256_xor_si256(_mm256_aesenclast_epi128(v3, kl), _mm256_loadu_si256((const __m256i *)(buf + off + 96)));

        _mm256_storeu_si256((__m256i *)(buf + off + 0), v0);
        _mm256_storeu_si256((__m256i *)(buf + off + 32), v1);
        _mm256_storeu_si256((__m256i *)(buf + off + 64), v2);
        _mm256_storeu_si256((__m256i *)(buf + off + 96), v3);

        /* 8-way 256-bit VPCLMULQDQ aggregated NIST SP 800-38D GHASH reduction */
        __m256i x0 = _mm256_xor_si256(gcm_bswap256(v0), _mm256_castsi128_si256(g));
        __m256i alo, ahi, tlo, thi;
        gcm_vpclmul_2x(x0, hp87, &alo, &ahi);
        gcm_vpclmul_2x(gcm_bswap256(v1), hp65, &tlo, &thi); alo = _mm256_xor_si256(alo, tlo); ahi = _mm256_xor_si256(ahi, thi);
        gcm_vpclmul_2x(gcm_bswap256(v2), hp43, &tlo, &thi); alo = _mm256_xor_si256(alo, tlo); ahi = _mm256_xor_si256(ahi, thi);
        gcm_vpclmul_2x(gcm_bswap256(v3), hp21, &tlo, &thi); alo = _mm256_xor_si256(alo, tlo); ahi = _mm256_xor_si256(ahi, thi);
        __m128i rlo = _mm_xor_si128(_mm256_castsi256_si128(alo), _mm256_extracti128_si256(alo, 1));
        __m128i rhi = _mm_xor_si128(_mm256_castsi256_si128(ahi), _mm256_extracti128_si256(ahi, 1));
        g = gcm_reduce_intel(rlo, rhi);
    }
    __m128i cs = _mm256_castsi256_si128(c0);
    for (; off + 16 <= bytes; off += 16) {
        __m128i ks = aes256_enc1_ni(gcm_bswap128(cs), k1);
        cs = _mm_add_epi32(cs, _mm_set_epi32(0,0,0,1));
        __m128i ct = _mm_xor_si128(ks, _mm_loadu_si128((const __m128i *)(buf + off)));
        _mm_storeu_si128((__m128i *)(buf + off), ct);
        g = gcm_mul128(_mm_xor_si128(g, gcm_bswap128(ct)), h1);
    }
    __m128i len_blk = _mm_set_epi64x(0, (long long)((uint64_t)bytes * 8ULL));
    g = gcm_mul128(_mm_xor_si128(g, len_blk), h1);
    _mm_storeu_si128((__m128i *)tag_out, _mm_xor_si128(gcm_bswap128(g), ek0));
}

__attribute__((target("avx2,vaes,vpclmulqdq,ssse3,aes,pclmul")))
static uint64_t aes256_gcm_kern_vaes(const uint8_t rk[15][16], uint8_t *buf, size_t bytes, uint64_t ctr0) {
    uint8_t iv12[12], tag[16];
    gcm_iv_from_ctr(ctr0, iv12);
    aes256_gcm_seal_vaes(rk, iv12, buf, bytes, tag);
    uint64_t t64 = 0;
    memcpy(&t64, tag, 8);
    return t64;
}
#endif
#elif defined(__aarch64__) && (defined(SDP_HAVE_ARM64_CRYPTO_ATTR) || defined(__ARM_FEATURE_CRYPTO))
#ifdef SDP_HAVE_ARM64_CRYPTO_ATTR
__attribute__((target("+crypto")))
#endif
static inline uint8x16_t aes256_enc1_armce(uint8x16_t b, const uint8x16_t k[15]) {
    for (int r = 0; r < 13; r++) b = vaesmcq_u8(vaeseq_u8(b, k[r]));
    return veorq_u8(vaeseq_u8(b, k[13]), k[14]);
}
#ifdef SDP_HAVE_ARM64_CRYPTO_ATTR
__attribute__((target("+crypto")))
#endif
static void aes256_armce_test_block(const uint8_t rk[15][16], const uint8_t in[16], uint8_t out[16]) {
    uint8x16_t k[15];
    for (int r = 0; r < 15; r++) k[r] = vld1q_u8(rk[r]);
    vst1q_u8(out, aes256_enc1_armce(vld1q_u8(in), k));
}
#ifdef SDP_HAVE_ARM64_CRYPTO_ATTR
__attribute__((target("+crypto")))
#endif
static inline uint8x16_t gcm_mul_armce(uint8x16_t a, uint8x16_t b) {
    uint64x2_t au = vreinterpretq_u64_u8(a), bu = vreinterpretq_u64_u8(b);
    poly64_t a0 = (poly64_t)vgetq_lane_u64(au, 0), a1 = (poly64_t)vgetq_lane_u64(au, 1);
    poly64_t b0 = (poly64_t)vgetq_lane_u64(bu, 0), b1 = (poly64_t)vgetq_lane_u64(bu, 1);
    uint8x16_t p00 = vreinterpretq_u8_p128(vmull_p64(a0, b0));
    uint8x16_t p11 = vreinterpretq_u8_p128(vmull_p64(a1, b1));
    uint8x16_t pm  = vreinterpretq_u8_p128(vmull_p64((poly64_t)(vgetq_lane_u64(au, 0) ^ vgetq_lane_u64(au, 1)),
                                                     (poly64_t)(vgetq_lane_u64(bu, 0) ^ vgetq_lane_u64(bu, 1))));
    pm = veorq_u8(pm, veorq_u8(p00, p11));
    uint8x16_t z = vdupq_n_u8(0);
    uint8x16_t lo = veorq_u8(p00, vextq_u8(z, pm, 8));
    uint8x16_t hi = veorq_u8(p11, vextq_u8(pm, z, 8));
    uint64x2_t hu = vreinterpretq_u64_u8(hi);
    uint8x16_t r0 = vreinterpretq_u8_p128(vmull_p64((poly64_t)vgetq_lane_u64(hu, 0), (poly64_t)0x87ULL));
    uint8x16_t r1 = vreinterpretq_u8_p128(vmull_p64((poly64_t)vgetq_lane_u64(hu, 1), (poly64_t)0x87ULL));
    lo = veorq_u8(lo, veorq_u8(r0, vextq_u8(z, r1, 8)));
    uint64_t top = vgetq_lane_u64(vreinterpretq_u64_u8(r1), 1);
    uint8x16_t r2 = vreinterpretq_u8_p128(vmull_p64((poly64_t)top, (poly64_t)0x87ULL));
    return veorq_u8(lo, r2);
}
#ifdef SDP_HAVE_ARM64_CRYPTO_ATTR
__attribute__((target("+crypto")))
#endif
static void aes256_gcm_seal_armce(const uint8_t rk[15][16], const uint8_t iv12[12],
                                  uint8_t *buf, size_t bytes, uint8_t tag_out[16]) {
    uint8x16_t k[15];
    for (int r = 0; r < 15; r++) k[r] = vld1q_u8(rk[r]);
    uint8x16_t h1 = vrbitq_u8(aes256_enc1_armce(vdupq_n_u8(0), k));
    uint8_t j0_b[16];
    memcpy(j0_b, iv12, 12);
    j0_b[12] = 0; j0_b[13] = 0; j0_b[14] = 0; j0_b[15] = 1;
    uint8x16_t ek0 = aes256_enc1_armce(vld1q_u8(j0_b), k);
    uint32_t c32 = 2U;
    uint8x16_t g = vdupq_n_u8(0);
    size_t off = 0;
    for (; off + 64 <= bytes; off += 64, c32 += 4U) {
        uint8_t cb[4][16];
        for (int j = 0; j < 4; j++) {
            uint32_t cv = c32 + (uint32_t)j;
            memcpy(cb[j], iv12, 12);
            cb[j][12] = (uint8_t)(cv >> 24); cb[j][13] = (uint8_t)(cv >> 16);
            cb[j][14] = (uint8_t)(cv >> 8);  cb[j][15] = (uint8_t)cv;
        }
        uint8x16_t b0 = vld1q_u8(cb[0]), b1 = vld1q_u8(cb[1]), b2 = vld1q_u8(cb[2]), b3 = vld1q_u8(cb[3]);
        for (int r = 0; r < 13; r++) {
            b0 = vaesmcq_u8(vaeseq_u8(b0, k[r])); b1 = vaesmcq_u8(vaeseq_u8(b1, k[r]));
            b2 = vaesmcq_u8(vaeseq_u8(b2, k[r])); b3 = vaesmcq_u8(vaeseq_u8(b3, k[r]));
        }
        b0 = veorq_u8(veorq_u8(vaeseq_u8(b0, k[13]), k[14]), vld1q_u8(buf + off + 0));
        b1 = veorq_u8(veorq_u8(vaeseq_u8(b1, k[13]), k[14]), vld1q_u8(buf + off + 16));
        b2 = veorq_u8(veorq_u8(vaeseq_u8(b2, k[13]), k[14]), vld1q_u8(buf + off + 32));
        b3 = veorq_u8(veorq_u8(vaeseq_u8(b3, k[13]), k[14]), vld1q_u8(buf + off + 48));
        vst1q_u8(buf + off + 0, b0);  vst1q_u8(buf + off + 16, b1);
        vst1q_u8(buf + off + 32, b2); vst1q_u8(buf + off + 48, b3);
        g = gcm_mul_armce(veorq_u8(g, vrbitq_u8(b0)), h1);
        g = gcm_mul_armce(veorq_u8(g, vrbitq_u8(b1)), h1);
        g = gcm_mul_armce(veorq_u8(g, vrbitq_u8(b2)), h1);
        g = gcm_mul_armce(veorq_u8(g, vrbitq_u8(b3)), h1);
    }
    for (; off + 16 <= bytes; off += 16, c32++) {
        uint8_t cb[16];
        memcpy(cb, iv12, 12);
        cb[12] = (uint8_t)(c32 >> 24); cb[13] = (uint8_t)(c32 >> 16);
        cb[14] = (uint8_t)(c32 >> 8);  cb[15] = (uint8_t)c32;
        uint8x16_t ct = veorq_u8(aes256_enc1_armce(vld1q_u8(cb), k), vld1q_u8(buf + off));
        vst1q_u8(buf + off, ct);
        g = gcm_mul_armce(veorq_u8(g, vrbitq_u8(ct)), h1);
    }
    uint8_t lb[16] = {0};
    uint64_t bitlen = (uint64_t)bytes * 8ULL;
    for (int i = 0; i < 8; i++) lb[8 + i] = (uint8_t)(bitlen >> (56 - i * 8));
    g = gcm_mul_armce(veorq_u8(g, vrbitq_u8(vld1q_u8(lb))), h1);
    vst1q_u8(tag_out, veorq_u8(vrbitq_u8(g), ek0));
}
#ifdef SDP_HAVE_ARM64_CRYPTO_ATTR
__attribute__((target("+crypto")))
#endif
static uint64_t aes256_gcm_kern_armce(const uint8_t rk[15][16], uint8_t *buf, size_t bytes, uint64_t ctr0) {
    uint8_t iv12[12], tag[16];
    gcm_iv_from_ctr(ctr0, iv12);
    aes256_gcm_seal_armce(rk, iv12, buf, bytes, tag);
    uint64_t t64 = 0;
    memcpy(&t64, tag, 8);
    return t64;
}
#endif

/* FIPS-197 Appendix C.3 + NIST SP 800-38D Appendix B Test Case 15 & 192B AES-256-GCM KAT */
static void verify_aes256_selftest(void) {
    static const uint8_t k256[32] = {
        0x00,0x01,0x02,0x03,0x04,0x05,0x06,0x07,0x08,0x09,0x0a,0x0b,0x0c,0x0d,0x0e,0x0f,
        0x10,0x11,0x12,0x13,0x14,0x15,0x16,0x17,0x18,0x19,0x1a,0x1b,0x1c,0x1d,0x1e,0x1f
    };
    static const uint8_t pt[16] = {
        0x00,0x11,0x22,0x33,0x44,0x55,0x66,0x77,0x88,0x99,0xaa,0xbb,0xcc,0xdd,0xee,0xff
    };
    static const uint8_t exp_ct[16] = {
        0x8e,0xa2,0xb7,0xca,0x51,0x67,0x45,0xbf,0xea,0xfc,0x49,0x90,0x4b,0x49,0x60,0x89
    };
    static const uint8_t k15[32] = {
        0xfe,0xff,0xe9,0x92,0x86,0x65,0x73,0x1c,0x6d,0x6a,0x8f,0x94,0x67,0x30,0x83,0x08,
        0xfe,0xff,0xe9,0x92,0x86,0x65,0x73,0x1c,0x6d,0x6a,0x8f,0x94,0x67,0x30,0x83,0x08
    };
    static const uint8_t iv15[12] = {
        0xca,0xfe,0xba,0xbe,0xfa,0xce,0xdb,0xad,0xde,0xca,0xf8,0x88
    };
    static const uint8_t pt15[64] = {
        0xd9,0x31,0x32,0x25,0xf8,0x84,0x06,0xe5,0xa5,0x59,0x09,0xc5,0xaf,0xf5,0x26,0x9a,
        0x86,0xa7,0xa9,0x53,0x15,0x34,0xf7,0xda,0x2e,0x4c,0x30,0x3d,0x8a,0x31,0x8a,0x72,
        0x1c,0x3c,0x0c,0x95,0x95,0x68,0x09,0x53,0x2f,0xcf,0x0e,0x24,0x49,0xa6,0xb5,0x25,
        0xb1,0x6a,0xed,0xf5,0xaa,0x0d,0xe6,0x57,0xba,0x63,0x7b,0x39,0x1a,0xaf,0xd2,0x55
    };
    static const uint8_t exp_ct15[64] = {
        0x52,0x2d,0xc1,0xf0,0x99,0x56,0x7d,0x07,0xf4,0x7f,0x37,0xa3,0x2a,0x84,0x42,0x7d,
        0x64,0x3a,0x8c,0xdc,0xbf,0xe5,0xc0,0xc9,0x75,0x98,0xa2,0xbd,0x25,0x55,0xd1,0xaa,
        0x8c,0xb0,0x8e,0x48,0x59,0x0d,0xbb,0x3d,0xa7,0xb0,0x8b,0x10,0x56,0x82,0x88,0x38,
        0xc5,0xf6,0x1e,0x63,0x93,0xba,0x7a,0x0a,0xbc,0xc9,0xf6,0x62,0x89,0x80,0x15,0xad
    };
    static const uint8_t exp_tag15[16] = {
        0xb0,0x94,0xda,0xc5,0xd9,0x34,0x71,0xbd,0xec,0x1a,0x50,0x22,0x70,0xe3,0xcc,0x6c
    };
    static const uint8_t exp_tag192[16] = {
        0x93,0x2e,0x2f,0x7a,0x24,0x01,0x07,0x7e,0xb6,0xc3,0xa9,0x36,0x60,0x0f,0x56,0xc3
    };
    uint8_t rk[15][16], rk15[15][16], out[16] = {0}, ref192[192], tst[192], tag[16];
    aes256_expand_key(k256, rk);
    aes256_enc_soft_block(rk, pt, out);
    if (memcmp(out, exp_ct, 16) != 0) { g_aes_isa = AES_ISA_SOFT; return; }

    aes256_expand_key(k15, rk15);
    memcpy(tst, pt15, 64);
    aes256_gcm_seal_soft(rk15, iv15, tst, 64, tag);
    if (memcmp(tst, exp_ct15, 64) != 0 || memcmp(tag, exp_tag15, 16) != 0) {
        g_aes_isa = AES_ISA_SOFT; return;
    }
    for (int i = 0; i < 192; i++) ref192[i] = (uint8_t)(i * 37 + 13);
    aes256_gcm_seal_soft(rk15, iv15, ref192, 192, tag);
    if (memcmp(tag, exp_tag192, 16) != 0) { g_aes_isa = AES_ISA_SOFT; return; }

#if defined(__x86_64__)
#ifdef SDP_HAVE_X86_VAES_ATTR
    if (g_aes_isa == AES_ISA_VAES) {
        memset(out, 0, 16);
        aes256_vaes_test_block(rk, pt, out);
        memcpy(tst, pt15, 64);
        aes256_gcm_seal_vaes(rk15, iv15, tst, 64, tag);
        int ok64 = (memcmp(out, exp_ct, 16) == 0 && memcmp(tst, exp_ct15, 64) == 0 && memcmp(tag, exp_tag15, 16) == 0);
        for (int i = 0; i < 192; i++) tst[i] = (uint8_t)(i * 37 + 13);
        aes256_gcm_seal_vaes(rk15, iv15, tst, 192, tag);
        if (!ok64 || memcmp(tst, ref192, 192) != 0 || memcmp(tag, exp_tag192, 16) != 0) {
            g_aes_isa = AES_ISA_AESNI;
        }
    }
#endif
    if (g_aes_isa == AES_ISA_AESNI) {
        memset(out, 0, 16);
        aes256_ni_test_block(rk, pt, out);
        memcpy(tst, pt15, 64);
        aes256_gcm_seal_aesni(rk15, iv15, tst, 64, tag);
        int ok64 = (memcmp(out, exp_ct, 16) == 0 && memcmp(tst, exp_ct15, 64) == 0 && memcmp(tag, exp_tag15, 16) == 0);
        for (int i = 0; i < 192; i++) tst[i] = (uint8_t)(i * 37 + 13);
        aes256_gcm_seal_aesni(rk15, iv15, tst, 192, tag);
        if (!ok64 || memcmp(tst, ref192, 192) != 0 || memcmp(tag, exp_tag192, 16) != 0) {
            g_aes_isa = AES_ISA_SOFT;
        }
    }
#elif defined(__aarch64__) && (defined(SDP_HAVE_ARM64_CRYPTO_ATTR) || defined(__ARM_FEATURE_CRYPTO))
    if (g_aes_isa == AES_ISA_ARMCE) {
        memset(out, 0, 16);
        aes256_armce_test_block(rk, pt, out);
        memcpy(tst, pt15, 64);
        aes256_gcm_seal_armce(rk15, iv15, tst, 64, tag);
        int ok64 = (memcmp(out, exp_ct, 16) == 0 && memcmp(tst, exp_ct15, 64) == 0 && memcmp(tag, exp_tag15, 16) == 0);
        for (int i = 0; i < 192; i++) tst[i] = (uint8_t)(i * 37 + 13);
        aes256_gcm_seal_armce(rk15, iv15, tst, 192, tag);
        if (!ok64 || memcmp(tst, ref192, 192) != 0 || memcmp(tag, exp_tag192, 16) != 0) {
            g_aes_isa = AES_ISA_SOFT;
        }
    }
#endif
}

/* ---------------- SIMD Dense Matrix FP32 FMA Micro-Kernels ---------------- */
#if defined(__x86_64__)
__attribute__((target("avx512f")))
static float fma_step_avx512(const float *a, const float *b, uint32_t iters) {
    __m512 a0 = _mm512_loadu_ps(a + 0);
    __m512 a1 = _mm512_loadu_ps(a + 16);
    __m512 b0 = _mm512_loadu_ps(b + 0);
    __m512 b1 = _mm512_loadu_ps(b + 16);
    __m512 c0  = _mm512_set1_ps(0.11f), c1  = _mm512_set1_ps(0.12f);
    __m512 c2  = _mm512_set1_ps(0.13f), c3  = _mm512_set1_ps(0.14f);
    __m512 c4  = _mm512_set1_ps(0.15f), c5  = _mm512_set1_ps(0.16f);
    __m512 c6  = _mm512_set1_ps(0.17f), c7  = _mm512_set1_ps(0.18f);
    __m512 c8  = _mm512_set1_ps(0.19f), c9  = _mm512_set1_ps(0.20f);
    __m512 c10 = _mm512_set1_ps(0.21f), c11 = _mm512_set1_ps(0.22f);
    __m512 c12 = _mm512_set1_ps(0.23f), c13 = _mm512_set1_ps(0.24f);
    __m512 c14 = _mm512_set1_ps(0.25f), c15 = _mm512_set1_ps(0.26f);
    /* 16 FMAs * 16 lanes * 2 FLOPs = 512 FLOPs per iteration */
    for (uint32_t i = 0; i < iters; i++) {
        c0  = _mm512_fmadd_ps(a0, b0, c0);  c1  = _mm512_fmadd_ps(a1, b0, c1);
        c2  = _mm512_fmadd_ps(a0, b1, c2);  c3  = _mm512_fmadd_ps(a1, b1, c3);
        c4  = _mm512_fmadd_ps(a0, b0, c4);  c5  = _mm512_fmadd_ps(a1, b0, c5);
        c6  = _mm512_fmadd_ps(a0, b1, c6);  c7  = _mm512_fmadd_ps(a1, b1, c7);
        c8  = _mm512_fmadd_ps(a0, b0, c8);  c9  = _mm512_fmadd_ps(a1, b0, c9);
        c10 = _mm512_fmadd_ps(a0, b1, c10); c11 = _mm512_fmadd_ps(a1, b1, c11);
        c12 = _mm512_fmadd_ps(a0, b0, c12); c13 = _mm512_fmadd_ps(a1, b0, c13);
        c14 = _mm512_fmadd_ps(a0, b1, c14); c15 = _mm512_fmadd_ps(a1, b1, c15);
    }
    c0 = _mm512_add_ps(_mm512_add_ps(c0, c1), _mm512_add_ps(c2, c3));
    c4 = _mm512_add_ps(_mm512_add_ps(c4, c5), _mm512_add_ps(c6, c7));
    c8 = _mm512_add_ps(_mm512_add_ps(c8, c9), _mm512_add_ps(c10, c11));
    c12 = _mm512_add_ps(_mm512_add_ps(c12, c13), _mm512_add_ps(c14, c15));
    c0 = _mm512_add_ps(_mm512_add_ps(c0, c4), _mm512_add_ps(c8, c12));
    return _mm512_reduce_add_ps(c0);
}

__attribute__((target("avx2,fma")))
static float fma_step_avx2(const float *a, const float *b, uint32_t iters) {
    __m256 a0 = _mm256_loadu_ps(a + 0);
    __m256 a1 = _mm256_loadu_ps(a + 8);
    __m256 b0 = _mm256_loadu_ps(b + 0);
    __m256 b1 = _mm256_loadu_ps(b + 8);
    __m256 c0 = _mm256_set1_ps(0.11f), c1 = _mm256_set1_ps(0.12f);
    __m256 c2 = _mm256_set1_ps(0.13f), c3 = _mm256_set1_ps(0.14f);
    __m256 c4 = _mm256_set1_ps(0.15f), c5 = _mm256_set1_ps(0.16f);
    __m256 c6 = _mm256_set1_ps(0.17f), c7 = _mm256_set1_ps(0.18f);
    __m256 c8 = _mm256_set1_ps(0.19f), c9 = _mm256_set1_ps(0.20f);
    __m256 c10 = _mm256_set1_ps(0.21f), c11 = _mm256_set1_ps(0.22f);
    /* 12 FMAs * 8 lanes * 2 FLOPs = 192 FLOPs per iteration */
    for (uint32_t i = 0; i < iters; i++) {
        c0  = _mm256_fmadd_ps(a0, b0, c0);  c1  = _mm256_fmadd_ps(a1, b0, c1);
        c2  = _mm256_fmadd_ps(a0, b1, c2);  c3  = _mm256_fmadd_ps(a1, b1, c3);
        c4  = _mm256_fmadd_ps(a0, b0, c4);  c5  = _mm256_fmadd_ps(a1, b0, c5);
        c6  = _mm256_fmadd_ps(a0, b1, c6);  c7  = _mm256_fmadd_ps(a1, b1, c7);
        c8  = _mm256_fmadd_ps(a0, b0, c8);  c9  = _mm256_fmadd_ps(a1, b0, c9);
        c10 = _mm256_fmadd_ps(a0, b1, c10); c11 = _mm256_fmadd_ps(a1, b1, c11);
    }
    c0 = _mm256_add_ps(_mm256_add_ps(c0, c1), _mm256_add_ps(c2, c3));
    c4 = _mm256_add_ps(_mm256_add_ps(c4, c5), _mm256_add_ps(c6, c7));
    c8 = _mm256_add_ps(_mm256_add_ps(c8, c9), _mm256_add_ps(c10, c11));
    c0 = _mm256_add_ps(c0, _mm256_add_ps(c4, c8));
    float tmp[8];
    _mm256_storeu_ps(tmp, c0);
    return tmp[0] + tmp[1] + tmp[2] + tmp[3] + tmp[4] + tmp[5] + tmp[6] + tmp[7];
}

__attribute__((target("sse2")))
static float fma_step_sse2(const float *a, const float *b, uint32_t iters) {
    __m128 a0 = _mm_loadu_ps(a + 0), a1 = _mm_loadu_ps(a + 4);
    __m128 b0 = _mm_loadu_ps(b + 0), b1 = _mm_loadu_ps(b + 4);
    __m128 c0 = _mm_set1_ps(0.11f), c1 = _mm_set1_ps(0.12f), c2 = _mm_set1_ps(0.13f), c3 = _mm_set1_ps(0.14f);
    __m128 c4 = _mm_set1_ps(0.15f), c5 = _mm_set1_ps(0.16f), c6 = _mm_set1_ps(0.17f), c7 = _mm_set1_ps(0.18f);
    /* 8 mul+add * 4 lanes * 2 FLOPs = 64 FLOPs per iteration */
    for (uint32_t i = 0; i < iters; i++) {
        c0 = _mm_add_ps(c0, _mm_mul_ps(a0, b0)); c1 = _mm_add_ps(c1, _mm_mul_ps(a1, b0));
        c2 = _mm_add_ps(c2, _mm_mul_ps(a0, b1)); c3 = _mm_add_ps(c3, _mm_mul_ps(a1, b1));
        c4 = _mm_add_ps(c4, _mm_mul_ps(a0, b0)); c5 = _mm_add_ps(c5, _mm_mul_ps(a1, b0));
        c6 = _mm_add_ps(c6, _mm_mul_ps(a0, b1)); c7 = _mm_add_ps(c7, _mm_mul_ps(a1, b1));
    }
    c0 = _mm_add_ps(_mm_add_ps(c0, c1), _mm_add_ps(c2, c3));
    c4 = _mm_add_ps(_mm_add_ps(c4, c5), _mm_add_ps(c6, c7));
    c0 = _mm_add_ps(c0, c4);
    float tmp[4];
    _mm_storeu_ps(tmp, c0);
    return tmp[0] + tmp[1] + tmp[2] + tmp[3];
}
#elif defined(__aarch64__) && defined(__ARM_NEON)
static float fma_step_neon(const float *a, const float *b, uint32_t iters) {
    float32x4_t a0 = vld1q_f32(a + 0), a1 = vld1q_f32(a + 4);
    float32x4_t b0 = vld1q_f32(b + 0), b1 = vld1q_f32(b + 4);
    float32x4_t c0 = vdupq_n_f32(0.11f), c1 = vdupq_n_f32(0.12f), c2 = vdupq_n_f32(0.13f), c3 = vdupq_n_f32(0.14f);
    float32x4_t c4 = vdupq_n_f32(0.15f), c5 = vdupq_n_f32(0.16f), c6 = vdupq_n_f32(0.17f), c7 = vdupq_n_f32(0.18f);
    float32x4_t c8 = vdupq_n_f32(0.19f), c9 = vdupq_n_f32(0.20f), c10 = vdupq_n_f32(0.21f), c11 = vdupq_n_f32(0.22f);
    float32x4_t c12 = vdupq_n_f32(0.23f), c13 = vdupq_n_f32(0.24f), c14 = vdupq_n_f32(0.25f), c15 = vdupq_n_f32(0.26f);
    /* 16 FMAs * 4 lanes * 2 FLOPs = 128 FLOPs per iteration */
    for (uint32_t i = 0; i < iters; i++) {
        c0  = vfmaq_f32(c0,  a0, b0); c1  = vfmaq_f32(c1,  a1, b0);
        c2  = vfmaq_f32(c2,  a0, b1); c3  = vfmaq_f32(c3,  a1, b1);
        c4  = vfmaq_f32(c4,  a0, b0); c5  = vfmaq_f32(c5,  a1, b0);
        c6  = vfmaq_f32(c6,  a0, b1); c7  = vfmaq_f32(c7,  a1, b1);
        c8  = vfmaq_f32(c8,  a0, b0); c9  = vfmaq_f32(c9,  a1, b0);
        c10 = vfmaq_f32(c10, a0, b1); c11 = vfmaq_f32(c11, a1, b1);
        c12 = vfmaq_f32(c12, a0, b0); c13 = vfmaq_f32(c13, a1, b0);
        c14 = vfmaq_f32(c14, a0, b1); c15 = vfmaq_f32(c15, a1, b1);
    }
    c0 = vaddq_f32(vaddq_f32(c0, c1), vaddq_f32(c2, c3));
    c4 = vaddq_f32(vaddq_f32(c4, c5), vaddq_f32(c6, c7));
    c8 = vaddq_f32(vaddq_f32(c8, c9), vaddq_f32(c10, c11));
    c12 = vaddq_f32(vaddq_f32(c12, c13), vaddq_f32(c14, c15));
    c0 = vaddq_f32(vaddq_f32(c0, c4), vaddq_f32(c8, c12));
    return vaddvq_f32(c0);
}
#endif

static float fma_step_scalar(const float *a, const float *b, uint32_t iters) {
    float c0 = 0.11f, c1 = 0.12f, c2 = 0.13f, c3 = 0.14f;
    float c4 = 0.15f, c5 = 0.16f, c6 = 0.17f, c7 = 0.18f;
    for (uint32_t i = 0; i < iters; i++) {
        c0 += a[0] * b[0]; c1 += a[1] * b[1]; c2 += a[2] * b[2]; c3 += a[3] * b[3];
        c4 += a[4] * b[4]; c5 += a[5] * b[5]; c6 += a[6] * b[6]; c7 += a[7] * b[7];
    }
    return c0 + c1 + c2 + c3 + c4 + c5 + c6 + c7;
}

#if defined(__x86_64__)
__attribute__((target("avx512f")))
static void stream_triad_avx512(double *a, const double *b, const double *c, size_t s0, size_t s1, double scalar) {
    size_t i = s0;
    __m512d sv = _mm512_set1_pd(scalar);
    while (i < s1 && (((size_t)(a + i)) & 63ULL) != 0) {
        a[i] = b[i] + scalar * c[i];
        i++;
    }
    for (; i + 8 <= s1; i += 8) {
        __m512d vb = _mm512_loadu_pd(b + i);
        __m512d vc = _mm512_loadu_pd(c + i);
        _mm512_stream_pd(a + i, _mm512_fmadd_pd(sv, vc, vb));
    }
    _mm_sfence();
    for (; i < s1; i++) a[i] = b[i] + scalar * c[i];
}
__attribute__((target("avx2,fma")))
static void stream_triad_avx2(double *a, const double *b, const double *c, size_t s0, size_t s1, double scalar) {
    size_t i = s0;
    __m256d sv = _mm256_set1_pd(scalar);
    while (i < s1 && (((size_t)(a + i)) & 31ULL) != 0) {
        a[i] = b[i] + scalar * c[i];
        i++;
    }
    for (; i + 4 <= s1; i += 4) {
        __m256d vb = _mm256_loadu_pd(b + i);
        __m256d vc = _mm256_loadu_pd(c + i);
        _mm256_stream_pd(a + i, _mm256_fmadd_pd(sv, vc, vb));
    }
    _mm_sfence();
    for (; i < s1; i++) a[i] = b[i] + scalar * c[i];
}
#endif

static double run_stream_triad_slice_vec(double *a, const double *b, const double *c, size_t s0, size_t s1, double scalar) {
#if defined(__x86_64__)
    if (g_fma_isa == FMA_ISA_AVX512) {
        stream_triad_avx512(a, b, c, s0, s1, scalar);
        return a[(s0 + s1) >> 1];
    }
    if (g_fma_isa == FMA_ISA_AVX2) {
        stream_triad_avx2(a, b, c, s0, s1, scalar);
        return a[(s0 + s1) >> 1];
    }
#endif
    for (size_t i = s0; i < s1; i++) a[i] = b[i] + scalar * c[i];
    return a[(s0 + s1) >> 1];
}

static uint64_t run_fma_burst(const float *a, const float *b, uint32_t iters, volatile float *sink) {
    float r = 0.0f;
    uint64_t flops_per_iter = 16ULL;
#if defined(__x86_64__)
    if (g_fma_isa == FMA_ISA_AVX512) {
        r = fma_step_avx512(a, b, iters);
        flops_per_iter = 512ULL;
    } else if (g_fma_isa == FMA_ISA_AVX2) {
        r = fma_step_avx2(a, b, iters);
        flops_per_iter = 192ULL;
    } else if (g_fma_isa == FMA_ISA_SSE2) {
        r = fma_step_sse2(a, b, iters);
        flops_per_iter = 64ULL;
    } else
#elif defined(__aarch64__) && defined(__ARM_NEON)
    if (g_fma_isa == FMA_ISA_NEON) {
        r = fma_step_neon(a, b, iters);
        flops_per_iter = 128ULL;
    } else
#endif
    {
        r = fma_step_scalar(a, b, iters);
        flops_per_iter = 16ULL;
    }
    *sink = *sink + r * 1e-12f;
    return (uint64_t)iters * flops_per_iter;
}

/* 1-Cycle Serial ALU Dependency Chain Effective Physical Clock Probe (penetrates KVM static /proc/cpuinfo TSC) */
static uint64_t measure_alu_clock_mhz(uint64_t dur_ns, volatile uint64_t *sink) {
#if defined(__x86_64__)
    #define SDP_ADD8(r) "add $1, " #r "\nadd $1, " #r "\nadd $1, " #r "\nadd $1, " #r "\n" \
                        "add $1, " #r "\nadd $1, " #r "\nadd $1, " #r "\nadd $1, " #r "\n"
    #define SDP_ADD64(r) SDP_ADD8(r) SDP_ADD8(r) SDP_ADD8(r) SDP_ADD8(r) SDP_ADD8(r) SDP_ADD8(r) SDP_ADD8(r) SDP_ADD8(r)
    uint64_t acc = 0, cycles = 0;
    for (uint32_t w = 0; w < 32768U; w++) { __asm__ volatile(SDP_ADD64(%0) : "+r"(acc)); }
    uint64_t w0 = now_ns(), c0 = thread_cpu_ns(), dt_cpu = 0;
    do {
        for (uint32_t k = 0; k < 16384U; k++) { __asm__ volatile(SDP_ADD64(%0) : "+r"(acc)); }
        cycles += 16384ULL * 64ULL;
        dt_cpu = thread_cpu_ns() - c0;
    } while (dt_cpu < dur_ns && (now_ns() - w0) < dur_ns * 6ULL);
    *sink ^= acc;
    #undef SDP_ADD64
    #undef SDP_ADD8
    return (dt_cpu > 0) ? (uint64_t)(((double)cycles * 1000.0) / (double)dt_cpu + 0.5) : 0ULL;
#elif defined(__aarch64__)
    #define SDP_AADD8(r) "add " #r ", " #r ", #1\nadd " #r ", " #r ", #1\nadd " #r ", " #r ", #1\nadd " #r ", " #r ", #1\n" \
                         "add " #r ", " #r ", #1\nadd " #r ", " #r ", #1\nadd " #r ", " #r ", #1\nadd " #r ", " #r ", #1\n"
    #define SDP_AADD64(r) SDP_AADD8(r) SDP_AADD8(r) SDP_AADD8(r) SDP_AADD8(r) SDP_AADD8(r) SDP_AADD8(r) SDP_AADD8(r) SDP_AADD8(r)
    uint64_t acc = 0, cycles = 0;
    for (uint32_t w = 0; w < 32768U; w++) { __asm__ volatile(SDP_AADD64(%0) : "+r"(acc)); }
    uint64_t w0 = now_ns(), c0 = thread_cpu_ns(), dt_cpu = 0;
    do {
        for (uint32_t k = 0; k < 16384U; k++) { __asm__ volatile(SDP_AADD64(%0) : "+r"(acc)); }
        cycles += 16384ULL * 64ULL;
        dt_cpu = thread_cpu_ns() - c0;
    } while (dt_cpu < dur_ns && (now_ns() - w0) < dur_ns * 6ULL);
    *sink ^= acc;
    #undef SDP_AADD64
    #undef SDP_AADD8
    return (dt_cpu > 0) ? (uint64_t)(((double)cycles * 1000.0) / (double)dt_cpu + 0.5) : 0ULL;
#else
    (void)dur_ns;
    (void)sink;
    return 0ULL;
#endif
}

/* ------ LZ77 256KiB Sliding-Window Hash-Chain Codec (Compress + Decompress) ------ */
static void lz_init_corpus(uint8_t *buf, size_t len) {
    static const char *vocab[32] = {
        "server_deep_probe_telemetry(", " -> ", "uint64_t ", "if (status == 0) { return ok; }\n",
        "\"latency_ns\": ", "\"throughput_mbs\": ", "AMD_EPYC_Zen_CCD_Infinity_Fabric_", "cache_line_align64 ",
        "for (size_t idx = 0; idx < count; idx++) { acc ^= table[idx]; }\n", "NVMe_SMART_Health_PASSED ",
        "HTTP/2 200 OK\r\ncontent-type: application/json\r\n", "AES_256_GCM_VAES_AVX512_FMA ",
        "sched_setaffinity(cpu_id, sizeof(mask), &mask);\n", "STREAM_Triad_First_Touch_NUMA ",
        "struct packet_hdr { uint32_t magic; uint16_t len; uint16_t flags; };\n", "0x9E3779B97F4A7C15ULL",
        "    register_alloc_linear_scan(&ir_fn, &code_buf);\n", "L1_L2_L3_DRAM_hierarchy ",
        "{\"node\":0,\"ccd\":1,\"iops\":148500,\"bw\":7420}\n", "vfmadd231ps %zmm0, %zmm1, %zmm2\n",
        "clock_gettime(CLOCK_MONOTONIC, &ts_now);\n", "radix_sort_bucket_histogram[256] ",
        "while (lo < hi) { mid = (lo + hi) >> 1; }\n", "ssa_gvn_hash_lookup_cse_pass ",
        "x86_64_amd64_sysv_abi_prologue ", "aarch64_neon_asimd_crypto_pmull ",
        "tcp_bbr_fq_pacing_rate_gbps ", "smartctl_power_on_hours_tbw ",
        "return (acc ^ (acc >> 31)) * 0xBF58476D1CE4E5B9ULL;\n", "futex_wake_all_workers ",
        "pci_express_gen5_x16_link_width ", "edac_ecc_ce_0_ue_0_clean\n"
    };
    uint64_t rng = 0xD1B54A32D192ED03ULL;
    size_t p = 0;
    while (p < len) {
        rng ^= rng >> 12; rng ^= rng << 25; rng ^= rng >> 27;
        uint64_t r = rng * 0x2545F4914F6CDD1DULL;
        if ((r & 7ULL) == 0 && p + 12 < len) {
            /* Inject non-trivial binary frame header + varying integer */
            size_t cur_p = p;
            buf[p++] = 0xFE;
            buf[p++] = (uint8_t)(r >> 8);
            buf[p++] = (uint8_t)(r >> 16);
            buf[p++] = (uint8_t)(r >> 24);
            buf[p++] = (uint8_t)(cur_p & 0xFF);
            buf[p++] = (uint8_t)((cur_p >> 8) & 0xFF);
        } else {
            const char *w = vocab[(r >> 32) & 31ULL];
            while (*w && p < len) buf[p++] = (uint8_t)*w++;
        }
    }
}

static inline uint32_t lz_hash4(const uint8_t *p) {
    uint32_t v = (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
    return (v * 2654435761U) >> 16;
}

/* Compress src[0..src_len) using up-to-256KiB window + 16-step hash chain -> returns compressed bytes */
static size_t lz_compress_block(const uint8_t *src, size_t src_len, uint8_t *dst, size_t dst_cap,
                                int32_t *head, int32_t *chain, size_t win_mask) {
    for (uint32_t i = 0; i < LZ_HASH_SIZE; i++) head[i] = -1;
    size_t ip = 0, anchor = 0, op = 0;
    size_t limit = (src_len > 16) ? (src_len - 12) : 0;

    while (ip < limit && op + 32 < dst_cap) {
        uint32_t h = lz_hash4(src + ip);
        int32_t cand = head[h];
        chain[ip & win_mask] = cand;
        head[h] = (int32_t)ip;

        size_t best_len = 3;
        size_t best_off = 0;
        int steps = 0;
        while (cand >= 0 && (ip - (size_t)cand) <= win_mask && steps++ < 16) {
            const uint8_t *m = src + cand;
            const uint8_t *s = src + ip;
            if (m[best_len] == s[best_len] && m[0] == s[0] && m[1] == s[1] && m[2] == s[2]) {
                size_t l = 3;
                size_t max_l = src_len - ip;
                if (max_l > 270) max_l = 270;
                while (l < max_l && m[l] == s[l]) l++;
                if (l > best_len) {
                    best_len = l;
                    best_off = ip - (size_t)cand;
                    if (l >= 128) break;
                }
            }
            cand = chain[(size_t)cand & win_mask];
        }

        if (best_len >= 4) {
            size_t lit_len = ip - anchor;
            size_t ml = best_len - 4;
            uint8_t tok = (uint8_t)(((lit_len < 15 ? lit_len : 15) << 4) | (ml < 15 ? ml : 15));
            dst[op++] = tok;
            if (lit_len >= 15) {
                size_t rem = lit_len - 15;
                while (rem >= 255 && op + 1 < dst_cap) { dst[op++] = 255; rem -= 255; }
                dst[op++] = (uint8_t)rem;
            }
            if (op + lit_len + 8 >= dst_cap) break;
            for (size_t k = 0; k < lit_len; k++) dst[op++] = src[anchor + k];
            /* 24-bit offset for 256KiB window */
            dst[op++] = (uint8_t)(best_off & 0xFF);
            dst[op++] = (uint8_t)((best_off >> 8) & 0xFF);
            dst[op++] = (uint8_t)((best_off >> 16) & 0xFF);
            if (ml >= 15) {
                size_t rem = ml - 15;
                while (rem >= 255 && op + 1 < dst_cap) { dst[op++] = 255; rem -= 255; }
                dst[op++] = (uint8_t)rem;
            }
            /* Insert intermediate positions into dictionary hash chain */
            size_t step_end = ip + best_len;
            ip++;
            while (ip < step_end && ip < limit) {
                uint32_t h2 = lz_hash4(src + ip);
                chain[ip & LZ_WIN_MASK] = head[h2];
                head[h2] = (int32_t)ip;
                ip += 2;
            }
            ip = step_end;
            anchor = ip;
        } else {
            ip++;
        }
    }

    size_t tail_lit = src_len - anchor;
    if (tail_lit > 0 && op + tail_lit + 16 < dst_cap) {
        uint8_t tok = (uint8_t)((tail_lit < 15 ? tail_lit : 15) << 4);
        dst[op++] = tok;
        if (tail_lit >= 15) {
            size_t rem = tail_lit - 15;
            while (rem >= 255 && op + 1 < dst_cap) { dst[op++] = 255; rem -= 255; }
            dst[op++] = (uint8_t)rem;
        }
        for (size_t k = 0; k < tail_lit; k++) dst[op++] = src[anchor + k];
        /* Sentinel offset 0 marks end of stream */
        dst[op++] = 0; dst[op++] = 0; dst[op++] = 0;
    }
    return op;
}

static size_t lz_decompress_block(const uint8_t *src, size_t src_len, uint8_t *dst, size_t dst_cap) {
    size_t ip = 0, op = 0;
    while (ip < src_len && op < dst_cap) {
        uint8_t tok = src[ip++];
        size_t lit_len = tok >> 4;
        size_t ml = tok & 0x0F;
        if (lit_len == 15) {
            while (ip < src_len) {
                uint8_t s = src[ip++];
                lit_len += s;
                if (s != 255) break;
            }
        }
        if (ip + lit_len > src_len || op + lit_len > dst_cap) break;
        for (size_t k = 0; k < lit_len; k++) dst[op++] = src[ip++];
        if (ip + 3 > src_len) break;
        size_t off = (size_t)src[ip] | ((size_t)src[ip + 1] << 8) | ((size_t)src[ip + 2] << 16);
        ip += 3;
        if (off == 0) break;
        if (ml == 15) {
            while (ip < src_len) {
                uint8_t s = src[ip++];
                ml += s;
                if (s != 255) break;
            }
        }
        size_t match_len = ml + 4;
        if (off > op || op + match_len > dst_cap) break;
        size_t ref = op - off;
        for (size_t k = 0; k < match_len; k++) dst[op++] = dst[ref + k];
    }
    return op;
}

/* ---------------- Sysfs CPU Topology & Affinity Helpers ---------------- */
typedef struct {
    int cpu_id;
    int pkg_id;
    int core_id;
    int l3_id;
    int has_l3;
    int node_id;
} cpu_topo_t;

static int parse_first_int_file(const char *path, int def_val) {
    char buf[64];
    if (os_read_file(path, buf, sizeof(buf)) <= 0) return def_val;
    int i = 0, neg = 0, val = 0, got = 0;
    while (buf[i] == ' ' || buf[i] == '\t') i++;
    if (buf[i] == '-') { neg = 1; i++; }
    while (buf[i] >= '0' && buf[i] <= '9') { val = val * 10 + (buf[i] - '0'); i++; got = 1; }
    if (!got) return def_val;
    return neg ? -val : val;
}

static void build_sysfs_cpu_path(char *out, int cpu_id, const char *suffix) {
    const char *pfx = "/sys/devices/system/cpu/cpu";
    int p = 0;
    while (*pfx) out[p++] = *pfx++;
    char nb[16]; int ni = 0, v = cpu_id;
    if (v == 0) nb[ni++] = '0';
    while (v > 0) { nb[ni++] = (char)('0' + (v % 10)); v /= 10; }
    while (ni > 0) out[p++] = nb[--ni];
    while (*suffix) out[p++] = *suffix++;
    out[p] = '\0';
}

static void read_cpu_topology(int cpu_id, cpu_topo_t *t) {
    char path[128], n_sfx[32];
    t->cpu_id = cpu_id;
    build_sysfs_cpu_path(path, cpu_id, "/topology/physical_package_id");
    t->pkg_id = parse_first_int_file(path, 0);
    build_sysfs_cpu_path(path, cpu_id, "/topology/core_id");
    t->core_id = parse_first_int_file(path, cpu_id);

    /* Locate genuine Level-3 cache domain across cache/index3 or cache/index2 (ARM64/monolithic safe) */
    t->has_l3 = 0;
    t->l3_id = t->pkg_id;
    for (int idx = 3; idx >= 2; idx--) {
        char l_sfx[32], s_sfx[40];
        int p = 0;
        const char *cp = "/cache/index";
        while (*cp) { l_sfx[p] = *cp; s_sfx[p] = *cp; p++; cp++; }
        l_sfx[p] = (char)('0' + idx); s_sfx[p] = (char)('0' + idx); p++;
        const char *lp = "/level";
        int pl = p;
        while (*lp) l_sfx[pl++] = *lp++;
        l_sfx[pl] = '\0';
        build_sysfs_cpu_path(path, cpu_id, l_sfx);
        if (parse_first_int_file(path, 0) == 3) {
            const char *sp = "/shared_cpu_list";
            int ps = p;
            while (*sp) s_sfx[ps++] = *sp++;
            s_sfx[ps] = '\0';
            build_sysfs_cpu_path(path, cpu_id, s_sfx);
            int lid = parse_first_int_file(path, -1);
            if (lid >= 0) {
                t->l3_id = lid;
                t->has_l3 = 1;
                break;
            }
        }
    }

    t->node_id = 0;
    for (int nd = 0; nd < 64; nd++) {
        int q = 0;
        n_sfx[q++] = '/'; n_sfx[q++] = 'n'; n_sfx[q++] = 'o'; n_sfx[q++] = 'd'; n_sfx[q++] = 'e';
        if (nd >= 10) n_sfx[q++] = (char)('0' + (nd / 10));
        n_sfx[q++] = (char)('0' + (nd % 10));
        n_sfx[q] = '\0';
        build_sysfs_cpu_path(path, cpu_id, n_sfx);
        if (os_path_exists(path)) { t->node_id = nd; break; }
    }
}

static int pin_to_cpu(int cpu_id) {
    /* 4096-byte cpumask supports Linux kernels with CONFIG_NR_CPUS / nr_cpu_ids up to 32768 */
    unsigned char mask[4096];
    for (size_t i = 0; i < sizeof(mask); i++) mask[i] = 0;
    if (cpu_id >= 0 && cpu_id < (int)(sizeof(mask) * 8U)) {
        mask[cpu_id >> 3] |= (unsigned char)(1U << (cpu_id & 7));
        size_t min_len = ((size_t)(cpu_id >> 3) + 128ULL) & ~127ULL;
        if (min_len > sizeof(mask)) min_len = sizeof(mask);
        for (size_t len = min_len; len <= sizeof(mask); len <<= 1) {
            long r = os_setaffinity(len, mask);
            if (r == 0) return 1;
            if (r != -22L /* -EINVAL */) break;
        }
    }
    return 0;
}

/* ---------------- Shared Control Segment & Worker Synchronization ---------------- */
enum {
    PHASE_IDLE = 0,
    PHASE_INIT_TOUCH,
    PHASE_C2C_SUITE,
    PHASE_STREAM_NT,
    PHASE_COMPILE_NT,
    PHASE_LZ_NT,
    PHASE_AES_NT,
    PHASE_FMA_NT,
    PHASE_CLOCK_NT,
    PHASE_EXIT
};

typedef struct {
    volatile uint64_t work_units __attribute__((aligned(64)));
    volatile uint64_t live_flops;
    volatile uint64_t sink;
    volatile uint32_t p2p_epoch;
    uint32_t pad32;
    uint64_t pad[4];
} worker_slot_t;

typedef struct {
    volatile uint32_t epoch __attribute__((aligned(64)));
    volatile uint32_t phase;
    volatile uint32_t ready_cnt;
    volatile uint32_t go_flag;
    volatile uint32_t done_cnt;
    volatile uint32_t stop_flag;
    volatile uint32_t queue_idx;
    uint32_t n_workers;
    uint32_t tu_mmap_enable;
    uint64_t duration_ns;
    size_t stream_elems;

    /* Core-to-Core CAS Ping-Pong dedicated cache line + P2P targeted futex state */
    volatile uint32_t c2c_turn __attribute__((aligned(64)));
    volatile uint32_t c2c_worker_a;
    volatile uint32_t c2c_worker_b;
    uint32_t c2c_iters;
    volatile uint64_t c2c_elapsed_ns;
    volatile uint32_t c2c_mode_exit;
    volatile uint32_t c2c_workers_parked;
    volatile uint32_t c2c_pair_ready;
    volatile uint32_t c2c_pair_done;
    volatile uint32_t c2c_pair_abort;

    /* Pre-generated C11 modules & LZ corpus in shared memory */
    uint32_t cc_mod_len[CC_MODULES];
    uint32_t cc_mod_lines[CC_MODULES];
    char cc_mod_src[CC_MODULES][16384];
    uint8_t rk256[15][16];

    worker_slot_t slot[MAX_WORKERS];
} shared_ctrl_t;

typedef struct {
    uint8_t *cc_arena;
    size_t cc_arena_cap;
    uint8_t *lz_in;
    uint8_t *lz_comp;
    uint8_t *lz_dec;
    int32_t *lz_head;
    int32_t *lz_chain;
    size_t lz_block_bytes;
    size_t lz_win_mask;
    uint8_t *aes_buf;
    size_t aes_bytes;
    float *fma_buf;
} worker_priv_t;

static void worker_init_private(worker_priv_t *pw, uint32_t wid, const uint8_t *shared_lz, size_t lz_blk) {
    pw->cc_arena_cap = CC_ARENA_BYTES;
    pw->cc_arena = (uint8_t *)os_mmap(pw->cc_arena_cap, 0);

    size_t chain_elems = (lz_blk < (size_t)(LZ_WIN_MASK + 1ULL)) ? lz_blk : (size_t)(LZ_WIN_MASK + 1ULL);
    pw->lz_block_bytes = lz_blk;
    pw->lz_win_mask = chain_elems - 1ULL;
    pw->lz_in    = (uint8_t *)os_mmap(lz_blk, 0);
    pw->lz_comp  = (uint8_t *)os_mmap(lz_blk + 65536ULL, 0);
    pw->lz_dec   = (uint8_t *)os_mmap(lz_blk, 0);
    pw->lz_head  = (int32_t *)os_mmap(LZ_HASH_SIZE * sizeof(int32_t), 0);
    pw->lz_chain = (int32_t *)os_mmap(chain_elems * sizeof(int32_t), 0);

    /* NUMA local first-touch of worker private buffers */
    if (pw->cc_arena) {
        for (size_t i = 0; i < pw->cc_arena_cap; i += 4096) pw->cc_arena[i] = (uint8_t)(wid + i);
    }
    if (pw->lz_in && shared_lz) {
        memcpy(pw->lz_in, shared_lz, lz_blk);
        /* Salt frame headers per worker so KSM cannot fold pages across workers */
        for (size_t i = 0; i + 8 < lz_blk; i += 4096) {
            pw->lz_in[i] ^= (uint8_t)(wid * 131U + 17U);
        }
    }
    if (pw->lz_comp) {
        for (size_t i = 0; i < lz_blk; i += 4096) pw->lz_comp[i] = (uint8_t)wid;
    }
    if (pw->lz_dec) {
        for (size_t i = 0; i < lz_blk; i += 4096) pw->lz_dec[i] = (uint8_t)(wid ^ 0x5AU);
    }

    pw->aes_bytes = 65536ULL; /* L1/L2 resident 64 KiB pipeline buffer */
    pw->aes_buf = (uint8_t *)os_mmap(pw->aes_bytes, 0);
    if (pw->aes_buf) {
        uint64_t r = 0x9E3779B97F4A7C15ULL ^ ((uint64_t)wid * 0xBF58476D1CE4E5B9ULL);
        for (size_t i = 0; i < pw->aes_bytes; i += 8) {
            r ^= r >> 12; r ^= r << 25; r ^= r >> 27;
            *(uint64_t *)(pw->aes_buf + i) = r * 0x2545F4914F6CDD1DULL;
        }
    }

    pw->fma_buf = (float *)os_mmap(4096, 0);
    if (pw->fma_buf) {
        for (int i = 0; i < 128; i++) {
            pw->fma_buf[i] = 0.001f * (float)((i + wid + 1) & 31) + 0.5f;
        }
    }
}

static void exec_phase_work(shared_ctrl_t *ctrl, uint32_t wid, worker_priv_t *pw,
                            double *st_a, double *st_b, double *st_c, const uint8_t *shared_lz) {
    uint32_t ph = ctrl->phase;
    uint32_t nw = ctrl->n_workers;
    worker_slot_t *sl = &ctrl->slot[wid];

    if (ph == PHASE_INIT_TOUCH) {
        worker_init_private(pw, wid, shared_lz, pw->lz_block_bytes);
        if (st_a && st_b && st_c && ctrl->stream_elems > 0) {
            size_t chunk = ctrl->stream_elems / nw;
            size_t s0 = wid * chunk;
            size_t s1 = (wid + 1 == nw) ? ctrl->stream_elems : (s0 + chunk);
            uint64_t rng = 0x9E3779B97F4A7C15ULL ^ ((uint64_t)wid << 32) ^ s0;
            for (size_t i = s0; i < s1; i++) {
                rng ^= rng >> 12; rng ^= rng << 25; rng ^= rng >> 27;
                double v = (double)((rng * 0x2545F4914F6CDD1DULL) & 0xFFFFFULL) * 1e-6 + 1.0;
                st_a[i] = v;
                st_b[i] = v * 1.125 + 0.5;
                st_c[i] = v * 0.875 + 0.25;
            }
        }
        return;
    }

    if (ph == PHASE_STREAM_NT) {
        if (!st_a || !st_b || !st_c || ctrl->stream_elems == 0) return;
        size_t chunk = ctrl->stream_elems / nw;
        size_t s0 = wid * chunk;
        size_t s1 = (wid + 1 == nw) ? ctrl->stream_elems : (s0 + chunk);
        if (s1 <= s0) return;
        uint64_t t_end = now_ns() + ctrl->duration_ns;
        uint64_t bytes_done = 0;
        double scalar = 3.0;
        double sink_acc = 0.0;
        do {
            sink_acc += run_stream_triad_slice_vec(st_a, st_b, st_c, s0, s1, scalar);
            st_b[s0] += 1e-9;
            bytes_done += (uint64_t)(s1 - s0) * 24ULL; /* 2 reads + 1 write of 8-byte double */
        } while (now_ns() < t_end);
        sl->work_units = bytes_done;
        sl->sink ^= (uint64_t)(sink_acc * 1000.0);
        return;
    }

    if (ph == PHASE_COMPILE_NT) {
        if (!pw->cc_arena) return;
        uint64_t t_end = now_ns() + ctrl->duration_ns;
        uint64_t lines_done = 0, csum = 0;
        uint32_t local_step = 0;
        while (now_ns() < t_end) {
            /* Dynamic atomic work-queue across compilation units + periodic 640KiB VMA mmap/munmap when budget permits */
            uint32_t job = __atomic_fetch_add(&ctrl->queue_idx, 1U, __ATOMIC_RELAXED);
            uint32_t mid = job & (CC_MODULES - 1U);
            void *tu_arena = (ctrl->tu_mmap_enable && ((++local_step & 15U) == 0U)) ? os_mmap(CC_ARENA_BYTES, 0) : (void *)0;
            void *use_buf = tu_arena ? tu_arena : pw->cc_arena;
            size_t use_cap = tu_arena ? CC_ARENA_BYTES : pw->cc_arena_cap;
            size_t code_sz = 0;
            uint64_t h = cc_compile_unit(ctrl->cc_mod_src[mid], ctrl->cc_mod_len[mid], use_buf, use_cap, &code_sz);
            if (tu_arena) os_munmap(tu_arena, CC_ARENA_BYTES);
            if (h != 0 && code_sz > 0) {
                lines_done += ctrl->cc_mod_lines[mid];
                csum ^= h + code_sz;
            }
        }
        sl->work_units = lines_done;
        sl->sink ^= csum;
        return;
    }

    if (ph == PHASE_LZ_NT) {
        if (!pw->lz_in || !pw->lz_comp || !pw->lz_dec || !pw->lz_head || !pw->lz_chain) return;
        uint64_t t_end = now_ns() + ctrl->duration_ns;
        uint64_t bytes_done = 0, csum = 0;
        size_t blk = pw->lz_block_bytes;
        uint32_t pass = 0;
        while (now_ns() < t_end) {
            pw->lz_in[(pass * 4096U) & (blk - 1)] ^= (uint8_t)(pass + 1U);
            size_t c_sz = lz_compress_block(pw->lz_in, blk, pw->lz_comp, blk + 65536ULL, pw->lz_head, pw->lz_chain, pw->lz_win_mask);
            size_t d_sz = lz_decompress_block(pw->lz_comp, c_sz, pw->lz_dec, blk);
            bytes_done += (uint64_t)(blk + d_sz);
            csum ^= (uint64_t)c_sz + pw->lz_dec[d_sz > 0 ? (d_sz - 1) : 0];
            pass++;
        }
        sl->work_units = bytes_done;
        sl->sink ^= csum;
        return;
    }

    if (ph == PHASE_AES_NT) {
        if (!pw->aes_buf) return;
        uint64_t t_end = now_ns() + ctrl->duration_ns;
        uint64_t bytes_done = 0, tag = 0, ctr = ((uint64_t)wid << 40) + 1ULL;
        while (now_ns() < t_end) {
            for (int rep = 0; rep < 8; rep++) {
#if defined(__x86_64__)
#ifdef SDP_HAVE_X86_VAES_ATTR
                if (g_aes_isa == AES_ISA_VAES) {
                    tag ^= aes256_gcm_kern_vaes(ctrl->rk256, pw->aes_buf, pw->aes_bytes, ctr);
                } else
#endif
                if (g_aes_isa == AES_ISA_AESNI) {
                    tag ^= aes256_gcm_kern_aesni(ctrl->rk256, pw->aes_buf, pw->aes_bytes, ctr);
                } else
#elif defined(__aarch64__) && (defined(SDP_HAVE_ARM64_CRYPTO_ATTR) || defined(__ARM_FEATURE_CRYPTO))
                if (g_aes_isa == AES_ISA_ARMCE) {
                    tag ^= aes256_gcm_kern_armce(ctrl->rk256, pw->aes_buf, pw->aes_bytes, ctr);
                } else
#endif
                {
                    tag ^= aes256_gcm_kern_soft(ctrl->rk256, pw->aes_buf, pw->aes_bytes, ctr);
                }
                ctr += (pw->aes_bytes >> 4);
                bytes_done += pw->aes_bytes;
            }
        }
        sl->work_units = bytes_done;
        sl->sink ^= tag;
        return;
    }

    if (ph == PHASE_FMA_NT) {
        if (!pw->fma_buf) return;
        const float *fa = pw->fma_buf;
        const float *fb = pw->fma_buf + 64;
        volatile float fsink = 0.0f;
        uint64_t total_flops = 0;
        __atomic_store_n(&sl->live_flops, 0ULL, __ATOMIC_RELAXED);
        /* Keep crunching until Master signals stop_flag after all 10 windows (8s safety ceiling) */
        uint64_t t_end = now_ns() + ctrl->duration_ns + 3000000000ULL;
        while (!__atomic_load_n(&ctrl->stop_flag, __ATOMIC_RELAXED)) {
            uint64_t fl = run_fma_burst(fa, fb, 8192U, &fsink);
            total_flops += fl;
            __atomic_store_n(&sl->live_flops, total_flops, __ATOMIC_RELAXED);
            if (now_ns() >= t_end) break;
        }
        sl->work_units = total_flops;
        sl->sink ^= (uint64_t)(fsink * 1000.0f);
        return;
    }

    if (ph == PHASE_CLOCK_NT) {
        sl->work_units = measure_alu_clock_mhz(ctrl->duration_ns, &sl->sink);
        return;
    }

    if (ph == PHASE_C2C_SUITE) {
        if (wid == 0) return;
        /* Snapshot p2p_epoch BEFORE signaling c2c_workers_parked to eliminate Master wakeup race */
        uint32_t my_ep = __atomic_load_n(&sl->p2p_epoch, __ATOMIC_ACQUIRE);
        uint32_t pk = __atomic_fetch_add(&ctrl->c2c_workers_parked, 1U, __ATOMIC_ACQ_REL) + 1U;
        if (pk + 1U >= nw) os_futex_wake(&ctrl->c2c_workers_parked, 1);

        while (!__atomic_load_n(&ctrl->c2c_mode_exit, __ATOMIC_ACQUIRE)) {
            uint32_t cur = __atomic_load_n(&sl->p2p_epoch, __ATOMIC_ACQUIRE);
            if (cur == my_ep) {
                os_futex_wait(&sl->p2p_epoch, my_ep, 2000);
                continue;
            }
            my_ep = cur;
            if (__atomic_load_n(&ctrl->c2c_mode_exit, __ATOMIC_ACQUIRE)) break;

            __atomic_fetch_add(&ctrl->c2c_pair_ready, 1U, __ATOMIC_ACQ_REL);
            uint64_t rw0 = now_ns();
            while (__atomic_load_n(&ctrl->c2c_pair_ready, __ATOMIC_ACQUIRE) < 2U &&
                   !__atomic_load_n(&ctrl->c2c_pair_abort, __ATOMIC_ACQUIRE) &&
                   !__atomic_load_n(&ctrl->c2c_mode_exit, __ATOMIC_ACQUIRE)) {
                if (now_ns() - rw0 > 1500000000ULL) {
                    __atomic_store_n(&ctrl->c2c_pair_abort, 1U, __ATOMIC_RELEASE);
                    break;
                }
            }

            /* Never fall through into CAS spin if partner timed out or suite exited! */
            if (__atomic_load_n(&ctrl->c2c_mode_exit, __ATOMIC_ACQUIRE) ||
                __atomic_load_n(&ctrl->c2c_pair_abort, __ATOMIC_ACQUIRE) ||
                __atomic_load_n(&ctrl->c2c_pair_ready, __ATOMIC_ACQUIRE) < 2U) {
                __atomic_store_n(&ctrl->c2c_pair_abort, 1U, __ATOMIC_RELEASE);
                uint32_t pd_ab = __atomic_fetch_add(&ctrl->c2c_pair_done, 1U, __ATOMIC_ACQ_REL) + 1U;
                if (pd_ab >= 2U) os_futex_wake(&ctrl->c2c_pair_done, 1);
                continue;
            }

            uint32_t wa = ctrl->c2c_worker_a;
            uint32_t wb = ctrl->c2c_worker_b;
            uint32_t iters = ctrl->c2c_iters;
            uint64_t spin_t0 = now_ns();
            int aborted = 0;
            if (wid == wa) {
                for (uint32_t i = 0; i < 500U && !aborted; i++) {
                    uint32_t exp = 0, sp = 0;
                    while (!__atomic_compare_exchange_n(&ctrl->c2c_turn, &exp, 1U, 0, __ATOMIC_ACQ_REL, __ATOMIC_RELAXED)) {
                        exp = 0;
                        if (((++sp & 0xFFFFU) == 0U) && (__atomic_load_n(&ctrl->c2c_pair_abort, __ATOMIC_RELAXED) ||
                            __atomic_load_n(&ctrl->c2c_mode_exit, __ATOMIC_RELAXED) || (now_ns() - spin_t0 > 1500000000ULL))) {
                            __atomic_store_n(&ctrl->c2c_pair_abort, 1U, __ATOMIC_RELEASE);
                            aborted = 1;
                            break;
                        }
                    }
                }
                uint64_t t0 = now_ns();
                for (uint32_t i = 0; i < iters && !aborted; i++) {
                    uint32_t exp = 0, sp = 0;
                    while (!__atomic_compare_exchange_n(&ctrl->c2c_turn, &exp, 1U, 0, __ATOMIC_ACQ_REL, __ATOMIC_RELAXED)) {
                        exp = 0;
                        if (((++sp & 0xFFFFU) == 0U) && (__atomic_load_n(&ctrl->c2c_pair_abort, __ATOMIC_RELAXED) ||
                            __atomic_load_n(&ctrl->c2c_mode_exit, __ATOMIC_RELAXED) || (now_ns() - spin_t0 > 1500000000ULL))) {
                            __atomic_store_n(&ctrl->c2c_pair_abort, 1U, __ATOMIC_RELEASE);
                            aborted = 1;
                            break;
                        }
                    }
                }
                uint32_t sp_end = 0;
                while (!aborted && __atomic_load_n(&ctrl->c2c_turn, __ATOMIC_ACQUIRE) != 0U) {
                    if (((++sp_end & 0xFFFFU) == 0U) && (__atomic_load_n(&ctrl->c2c_pair_abort, __ATOMIC_RELAXED) ||
                        __atomic_load_n(&ctrl->c2c_mode_exit, __ATOMIC_RELAXED) || (now_ns() - spin_t0 > 1500000000ULL))) {
                        __atomic_store_n(&ctrl->c2c_pair_abort, 1U, __ATOMIC_RELEASE);
                        aborted = 1;
                        break;
                    }
                }
                if (!aborted) ctrl->c2c_elapsed_ns = now_ns() - t0;
            } else if (wid == wb) {
                uint32_t tot = 500U + iters;
                for (uint32_t i = 0; i < tot && !aborted; i++) {
                    uint32_t exp = 1, sp = 0;
                    while (!__atomic_compare_exchange_n(&ctrl->c2c_turn, &exp, 0U, 0, __ATOMIC_ACQ_REL, __ATOMIC_RELAXED)) {
                        exp = 1;
                        if (((++sp & 0xFFFFU) == 0U) && (__atomic_load_n(&ctrl->c2c_pair_abort, __ATOMIC_RELAXED) ||
                            __atomic_load_n(&ctrl->c2c_mode_exit, __ATOMIC_RELAXED) || (now_ns() - spin_t0 > 1500000000ULL))) {
                            __atomic_store_n(&ctrl->c2c_pair_abort, 1U, __ATOMIC_RELEASE);
                            aborted = 1;
                            break;
                        }
                    }
                }
            }

            uint32_t pd = __atomic_fetch_add(&ctrl->c2c_pair_done, 1U, __ATOMIC_ACQ_REL) + 1U;
            if (pd >= 2U) os_futex_wake(&ctrl->c2c_pair_done, 1);
        }
        return;
    }
}

static void worker_loop(shared_ctrl_t *ctrl, uint32_t wid, int cpu_id,
                        double *st_a, double *st_b, double *st_c,
                        const uint8_t *shared_lz, size_t lz_blk) {
    pin_to_cpu(cpu_id);
    worker_priv_t pw;
    for (size_t z = 0; z < sizeof(pw); z++) ((unsigned char *)&pw)[z] = 0;
    pw.lz_block_bytes = lz_blk;

    uint32_t seen_epoch = 0;
    while (1) {
        uint32_t ep;
        while ((ep = __atomic_load_n(&ctrl->epoch, __ATOMIC_ACQUIRE)) == seen_epoch) {
            os_futex_wait(&ctrl->epoch, seen_epoch, 5000);
        }
        seen_epoch = ep;
        if (ctrl->phase == PHASE_EXIT) os_exit(0);

        __atomic_fetch_add(&ctrl->ready_cnt, 1U, __ATOMIC_ACQ_REL);
        while (!__atomic_load_n(&ctrl->go_flag, __ATOMIC_ACQUIRE)) {
            if (ctrl->phase == PHASE_EXIT) os_exit(0);
        }

        exec_phase_work(ctrl, wid, &pw, st_a, st_b, st_c, shared_lz);

        uint32_t done = __atomic_fetch_add(&ctrl->done_cnt, 1U, __ATOMIC_ACQ_REL) + 1U;
        if (done == ctrl->n_workers) {
            os_futex_wake(&ctrl->done_cnt, 1);
        }
    }
}

/* Dispatch a parallel phase across all N workers synchronously; returns wall elapsed ns */
static uint64_t master_run_nt_phase(shared_ctrl_t *ctrl, worker_priv_t *pw0,
                                    double *st_a, double *st_b, double *st_c,
                                    const uint8_t *shared_lz, uint32_t phase, uint64_t duration_ns,
                                    uint64_t *fma_win_flops /* optional 10-slot array */,
                                    uint64_t *fma_win_dt    /* optional 10-slot window duration ns */) {
    uint32_t nw = ctrl->n_workers;
    for (uint32_t w = 0; w < nw; w++) {
        ctrl->slot[w].work_units = 0;
        ctrl->slot[w].live_flops = 0;
    }
    ctrl->phase = phase;
    ctrl->duration_ns = duration_ns;
    ctrl->ready_cnt = 1U; /* Master is ready */
    ctrl->done_cnt = 0U;
    ctrl->go_flag = 0U;
    ctrl->stop_flag = 0U;
    ctrl->queue_idx = 0U;

    __atomic_fetch_add(&ctrl->epoch, 1U, __ATOMIC_ACQ_REL);
    if (nw > 1) os_futex_wake(&ctrl->epoch, MAX_WORKERS);

    uint64_t wait_t0 = now_ns();
    while (__atomic_load_n(&ctrl->ready_cnt, __ATOMIC_ACQUIRE) < nw) {
        if (now_ns() - wait_t0 > 10000000000ULL) break;
    }

    uint64_t t0 = now_ns();
    __atomic_store_n(&ctrl->go_flag, 1U, __ATOMIC_RELEASE);

    if (phase == PHASE_FMA_NT && fma_win_flops) {
        /* Master also crunches FMA on Core 0 while sampling 0.5s aggregate windows with exact dt! */
        const float *fa = pw0->fma_buf;
        const float *fb = pw0->fma_buf + 64;
        volatile float fsink = 0.0f;
        uint64_t my_flops = 0;
        uint32_t win_idx = 0;
        uint64_t prev_ts = t0;
        uint64_t next_tick = t0 + 500000000ULL;
        uint64_t prev_sum = 0;

        while (win_idx < 10) {
            uint64_t fl = run_fma_burst(fa, fb, 4096U, &fsink);
            my_flops += fl;
            __atomic_store_n(&ctrl->slot[0].live_flops, my_flops, __ATOMIC_RELAXED);
            uint64_t now = now_ns();
            if (now >= next_tick) {
                uint64_t cur_sum = 0;
                for (uint32_t w = 0; w < nw; w++) {
                    cur_sum += __atomic_load_n(&ctrl->slot[w].live_flops, __ATOMIC_RELAXED);
                }
                fma_win_flops[win_idx] = (cur_sum > prev_sum) ? (cur_sum - prev_sum) : 0ULL;
                if (fma_win_dt) fma_win_dt[win_idx] = (now > prev_ts) ? (now - prev_ts) : 500000000ULL;
                prev_sum = cur_sum;
                prev_ts = now;
                win_idx++;
                next_tick = now + 500000000ULL;
            }
        }
        __atomic_store_n(&ctrl->stop_flag, 1U, __ATOMIC_RELEASE);
        ctrl->slot[0].work_units = my_flops;
        ctrl->slot[0].sink ^= (uint64_t)(fsink * 1000.0f);
    } else {
        exec_phase_work(ctrl, 0, pw0, st_a, st_b, st_c, shared_lz);
    }

    __atomic_fetch_add(&ctrl->done_cnt, 1U, __ATOMIC_ACQ_REL);
    uint64_t end_wait0 = now_ns();
    while (1) {
        uint32_t d = __atomic_load_n(&ctrl->done_cnt, __ATOMIC_ACQUIRE);
        if (d >= nw) break;
        if (now_ns() - end_wait0 > 15000000000ULL) break;
        os_futex_wait(&ctrl->done_cnt, d, 50);
    }
    return now_ns() - t0;
}

/* Enter/exit quiet P2P C2C mode so non-participating workers (up to 1022 cores) stay 100% asleep */
static void c2c_begin_quiet_suite(shared_ctrl_t *ctrl) {
    uint32_t nw = ctrl->n_workers;
    if (nw < 2) return;
    for (uint32_t w = 1; w < nw; w++) {
        __atomic_store_n(&ctrl->slot[w].p2p_epoch, 0U, __ATOMIC_RELAXED);
    }
    ctrl->c2c_mode_exit = 0U;
    ctrl->c2c_workers_parked = 0U;
    ctrl->c2c_pair_abort = 0U;
    ctrl->phase = PHASE_C2C_SUITE;
    ctrl->ready_cnt = 1U;
    ctrl->done_cnt = 0U;
    ctrl->go_flag = 0U;
    __atomic_fetch_add(&ctrl->epoch, 1U, __ATOMIC_ACQ_REL);
    os_futex_wake(&ctrl->epoch, MAX_WORKERS);
    uint64_t w0 = now_ns();
    while (__atomic_load_n(&ctrl->ready_cnt, __ATOMIC_ACQUIRE) < nw) {
        if (now_ns() - w0 > 5000000000ULL) break;
    }
    __atomic_store_n(&ctrl->go_flag, 1U, __ATOMIC_RELEASE);
    /* Wait until every worker has snapshotted p2p_epoch == 0 inside PHASE_C2C_SUITE */
    uint64_t p0 = now_ns();
    while (1) {
        uint32_t pk = __atomic_load_n(&ctrl->c2c_workers_parked, __ATOMIC_ACQUIRE);
        if (pk + 1U >= nw) break;
        if (now_ns() - p0 > 5000000000ULL) break;
        os_futex_wait(&ctrl->c2c_workers_parked, pk, 20);
    }
}

static void c2c_end_quiet_suite(shared_ctrl_t *ctrl) {
    uint32_t nw = ctrl->n_workers;
    if (nw < 2) return;
    __atomic_store_n(&ctrl->c2c_pair_abort, 1U, __ATOMIC_RELEASE);
    __atomic_store_n(&ctrl->c2c_mode_exit, 1U, __ATOMIC_RELEASE);
    for (uint32_t w = 1; w < nw; w++) {
        __atomic_fetch_add(&ctrl->slot[w].p2p_epoch, 1U, __ATOMIC_ACQ_REL);
        os_futex_wake(&ctrl->slot[w].p2p_epoch, 1);
    }
    __atomic_fetch_add(&ctrl->done_cnt, 1U, __ATOMIC_ACQ_REL);
    uint64_t w0 = now_ns();
    while (1) {
        uint32_t d = __atomic_load_n(&ctrl->done_cnt, __ATOMIC_ACQUIRE);
        if (d >= nw) break;
        if (now_ns() - w0 > 5000000000ULL) break;
        os_futex_wait(&ctrl->done_cnt, d, 50);
    }
}

/* Measure 1-way Core-to-Core CAS cache-line latency in tenths of ns waking ONLY wa & wb */
static uint64_t measure_c2c_pair_tenths_ns(shared_ctrl_t *ctrl, uint32_t wa, uint32_t wb) {
    if (wa == wb || wa >= ctrl->n_workers || wb >= ctrl->n_workers) return 0;
    ctrl->c2c_turn = 0U;
    ctrl->c2c_worker_a = wa;
    ctrl->c2c_worker_b = wb;
    ctrl->c2c_iters = 6000U;
    ctrl->c2c_elapsed_ns = 0ULL;
    __atomic_store_n(&ctrl->c2c_pair_abort, 0U, __ATOMIC_RELEASE);
    __atomic_store_n(&ctrl->c2c_pair_ready, (wa == 0U || wb == 0U) ? 1U : 0U, __ATOMIC_RELEASE);
    __atomic_store_n(&ctrl->c2c_pair_done, 0U, __ATOMIC_RELEASE);

    if (wa > 0U) {
        __atomic_fetch_add(&ctrl->slot[wa].p2p_epoch, 1U, __ATOMIC_ACQ_REL);
        os_futex_wake(&ctrl->slot[wa].p2p_epoch, 1);
    }
    if (wb > 0U) {
        __atomic_fetch_add(&ctrl->slot[wb].p2p_epoch, 1U, __ATOMIC_ACQ_REL);
        os_futex_wake(&ctrl->slot[wb].p2p_epoch, 1);
    }

    if (wa == 0U || wb == 0U) {
        uint64_t rw0 = now_ns();
        while (__atomic_load_n(&ctrl->c2c_pair_ready, __ATOMIC_ACQUIRE) < 2U) {
            if (now_ns() - rw0 > 1500000000ULL) {
                __atomic_store_n(&ctrl->c2c_pair_abort, 1U, __ATOMIC_RELEASE);
                break;
            }
        }
        if (!__atomic_load_n(&ctrl->c2c_pair_abort, __ATOMIC_ACQUIRE) &&
            __atomic_load_n(&ctrl->c2c_pair_ready, __ATOMIC_ACQUIRE) >= 2U) {
            uint32_t iters = ctrl->c2c_iters;
            uint64_t spin_t0 = now_ns();
            int aborted = 0;
            if (wa == 0U) {
                for (uint32_t i = 0; i < 500U && !aborted; i++) {
                    uint32_t exp = 0, sp = 0;
                    while (!__atomic_compare_exchange_n(&ctrl->c2c_turn, &exp, 1U, 0, __ATOMIC_ACQ_REL, __ATOMIC_RELAXED)) {
                        exp = 0;
                        if (((++sp & 0xFFFFU) == 0U) && (__atomic_load_n(&ctrl->c2c_pair_abort, __ATOMIC_RELAXED) ||
                            (now_ns() - spin_t0 > 1500000000ULL))) {
                            __atomic_store_n(&ctrl->c2c_pair_abort, 1U, __ATOMIC_RELEASE);
                            aborted = 1;
                            break;
                        }
                    }
                }
                uint64_t t0 = now_ns();
                for (uint32_t i = 0; i < iters && !aborted; i++) {
                    uint32_t exp = 0, sp = 0;
                    while (!__atomic_compare_exchange_n(&ctrl->c2c_turn, &exp, 1U, 0, __ATOMIC_ACQ_REL, __ATOMIC_RELAXED)) {
                        exp = 0;
                        if (((++sp & 0xFFFFU) == 0U) && (__atomic_load_n(&ctrl->c2c_pair_abort, __ATOMIC_RELAXED) ||
                            (now_ns() - spin_t0 > 1500000000ULL))) {
                            __atomic_store_n(&ctrl->c2c_pair_abort, 1U, __ATOMIC_RELEASE);
                            aborted = 1;
                            break;
                        }
                    }
                }
                uint32_t sp_end = 0;
                while (!aborted && __atomic_load_n(&ctrl->c2c_turn, __ATOMIC_ACQUIRE) != 0U) {
                    if (((++sp_end & 0xFFFFU) == 0U) && (__atomic_load_n(&ctrl->c2c_pair_abort, __ATOMIC_RELAXED) ||
                        (now_ns() - spin_t0 > 1500000000ULL))) {
                        __atomic_store_n(&ctrl->c2c_pair_abort, 1U, __ATOMIC_RELEASE);
                        aborted = 1;
                        break;
                    }
                }
                if (!aborted) ctrl->c2c_elapsed_ns = now_ns() - t0;
            } else {
                uint32_t tot = 500U + iters;
                for (uint32_t i = 0; i < tot && !aborted; i++) {
                    uint32_t exp = 1, sp = 0;
                    while (!__atomic_compare_exchange_n(&ctrl->c2c_turn, &exp, 0U, 0, __ATOMIC_ACQ_REL, __ATOMIC_RELAXED)) {
                        exp = 1;
                        if (((++sp & 0xFFFFU) == 0U) && (__atomic_load_n(&ctrl->c2c_pair_abort, __ATOMIC_RELAXED) ||
                            (now_ns() - spin_t0 > 1500000000ULL))) {
                            __atomic_store_n(&ctrl->c2c_pair_abort, 1U, __ATOMIC_RELEASE);
                            aborted = 1;
                            break;
                        }
                    }
                }
            }
        }
        __atomic_fetch_add(&ctrl->c2c_pair_done, 1U, __ATOMIC_ACQ_REL);
    }

    uint64_t dw0 = now_ns();
    while (1) {
        uint32_t pd = __atomic_load_n(&ctrl->c2c_pair_done, __ATOMIC_ACQUIRE);
        if (pd >= 2U) break;
        if (now_ns() - dw0 > 2000000000ULL) {
            __atomic_store_n(&ctrl->c2c_pair_abort, 1U, __ATOMIC_RELEASE);
            break;
        }
        os_futex_wait(&ctrl->c2c_pair_done, pd, 20);
    }
    if (__atomic_load_n(&ctrl->c2c_pair_abort, __ATOMIC_ACQUIRE) || ctrl->c2c_elapsed_ns == 0) return 0;
    return (ctrl->c2c_elapsed_ns * 10ULL) / (2ULL * (uint64_t)ctrl->c2c_iters);
}

static void sort_u64(uint64_t *a, uint32_t n) {
    for (uint32_t i = 1; i < n; i++) {
        uint64_t k = a[i];
        uint32_t j = i;
        while (j > 0 && a[j - 1] > k) { a[j] = a[j - 1]; j--; }
        a[j] = k;
    }
}

/* Exact byte-level per-worker + shared memory estimator (prevents budget overflow at any core count) */
static size_t estimate_worker_bytes(size_t lz_blk, int tu_enable) {
    size_t chain_elems = (lz_blk < (size_t)(LZ_WIN_MASK + 1ULL)) ? lz_blk : (size_t)(LZ_WIN_MASK + 1ULL);
    size_t b = CC_ARENA_BYTES
             + (3ULL * lz_blk + 65536ULL)
             + (LZ_HASH_SIZE * sizeof(int32_t))
             + (chain_elems * sizeof(int32_t))
             + 65536ULL + 4096ULL
             + 131072ULL; /* COW stack, BSS & kernel page-table cushion per worker process */
    if (tu_enable) b += CC_ARENA_BYTES;
    return b;
}

void __attribute__((used)) c_main(int argc, char **argv) {
    size_t avail_mb = 512;
    int is_dedicated = 0;
    int skip_stream = 0;
    if (argc > 1 && argv[1]) {
        size_t v = 0; const char *s = argv[1];
        while (*s >= '0' && *s <= '9') { v = v * 10 + (size_t)(*s - '0'); s++; }
        if (v >= 16) avail_mb = v;
    }
    if (argc > 2 && argv[2] && argv[2][0] == '1') is_dedicated = 1;
    if (argc > 3 && argv[3] && argv[3][0] == '1') skip_stream = 1;

    detect_isa_caps();
    aes_init_tables();
    verify_aes256_selftest();

    /* Discover online allowed logical CPUs via sched_getaffinity (up to 32768 CPUs / 4096-byte mask) */
    unsigned char aff_mask[4096];
    for (size_t i = 0; i < sizeof(aff_mask); i++) aff_mask[i] = 0;
    long aff_ret = -22L;
    for (size_t len = 128ULL; len <= sizeof(aff_mask); len <<= 1) {
        aff_ret = os_getaffinity(len, aff_mask);
        if (aff_ret > 0 || aff_ret != -22L /* -EINVAL */) break;
    }
    int cpu_ids[MAX_WORKERS];
    uint32_t n_cpus = 0;
    if (aff_ret > 0) {
        for (int b = 0; b < (int)aff_ret * 8 && n_cpus < MAX_WORKERS; b++) {
            if (aff_mask[b >> 3] & (1U << (b & 7))) cpu_ids[n_cpus++] = b;
        }
    }
    if (n_cpus == 0) { cpu_ids[0] = 0; n_cpus = 1; }

    /* Strict total memory budget ceiling: keep total mapped + dirty RSS <= 88% of avail_mb */
    size_t budget_bytes = (avail_mb * 1024ULL * 1024ULL * 88ULL) / 100ULL;
    size_t ctrl_bytes = (sizeof(shared_ctrl_t) + 4095ULL) & ~4095ULL;
    size_t min_stream_bytes = skip_stream ? 0ULL : (6ULL * 1024ULL * 1024ULL);

    /* Clamp worker count on low-RAM containers running atop 128..1024-core hosts without cpuset */
    size_t min_wk_b = estimate_worker_bytes(65536ULL, 0);
    size_t fixed_min_b = ctrl_bytes + 65536ULL + min_stream_bytes;
    if (budget_bytes <= fixed_min_b + min_wk_b) {
        n_cpus = 1;
    } else {
        size_t max_wk = (budget_bytes - fixed_min_b) / min_wk_b;
        if (max_wk < 1ULL) max_wk = 1ULL;
        if ((size_t)n_cpus > max_wk) n_cpus = (uint32_t)max_wk;
    }

    /* Select highest LZ block tier & periodic TU mmap stress tier that fits strictly inside budget_bytes */
    static const size_t cand_blks[4] = { 4ULL * 1024ULL * 1024ULL, 1024ULL * 1024ULL, 262144ULL, 65536ULL };
    static const int    cand_tu[4]   = { 1, 1, 0, 0 };
    size_t lz_blk = 65536ULL;
    uint32_t tu_enable = 0U;
    size_t used_non_stream = ctrl_bytes + 65536ULL + (size_t)n_cpus * min_wk_b;
    for (int ti = 0; ti < 4; ti++) {
        size_t wb = estimate_worker_bytes(cand_blks[ti], cand_tu[ti]);
        size_t need = ctrl_bytes + cand_blks[ti] + (size_t)n_cpus * wb;
        size_t min_st_tier = skip_stream ? 0ULL : ((ti <= 1) ? (24ULL * 1024ULL * 1024ULL) : min_stream_bytes);
        if (need + min_st_tier <= budget_bytes) {
            lz_blk = cand_blks[ti];
            tu_enable = (uint32_t)cand_tu[ti];
            used_non_stream = need;
            break;
        }
    }

    /* Adaptive STREAM Triad total working set (3 arrays: A, B, C) strictly within remaining budget */
    size_t stream_tot_mb = 0;
    if (!skip_stream && budget_bytes > used_non_stream + (6ULL * 1024ULL * 1024ULL)) {
        size_t rem_mb = (budget_bytes - used_non_stream) / (1024ULL * 1024ULL);
        if (rem_mb >= 2048) stream_tot_mb = 1536;
        else if (rem_mb >= 1024) stream_tot_mb = 768;
        else if (rem_mb >= 512) stream_tot_mb = 384;
        else if (rem_mb >= 240) stream_tot_mb = 192;
        else if (rem_mb >= 112) stream_tot_mb = 96;
        else if (rem_mb >= 54)  stream_tot_mb = 48;
        else if (rem_mb >= 24)  stream_tot_mb = 24;
        else if (rem_mb >= 12)  stream_tot_mb = 12;
        else                    stream_tot_mb = 6;
    }

    size_t arr_bytes = (stream_tot_mb / 3ULL) * 1024ULL * 1024ULL;
    size_t stream_elems = arr_bytes / sizeof(double);

    shared_ctrl_t *ctrl = (shared_ctrl_t *)os_mmap(sizeof(shared_ctrl_t), 1);
    uint8_t *shared_lz  = (uint8_t *)os_mmap(lz_blk, 1);
    if (!ctrl || !shared_lz) os_exit_group(1);

    double *st_a = (double *)0, *st_b = (double *)0, *st_c = (double *)0;
    if (arr_bytes > 0) {
        st_a = (double *)os_mmap(arr_bytes, 1);
        st_b = (double *)os_mmap(arr_bytes, 1);
        st_c = (double *)os_mmap(arr_bytes, 1);
        if (!st_a || !st_b || !st_c) {
            if (st_a) { os_munmap(st_a, arr_bytes); st_a = (double *)0; }
            if (st_b) { os_munmap(st_b, arr_bytes); st_b = (double *)0; }
            if (st_c) { os_munmap(st_c, arr_bytes); st_c = (double *)0; }
            stream_elems = 0;
            stream_tot_mb = 0;
        }
    }

    /* Initialize shared C11 benchmark modules, LZ dictionary corpus, and AES-256 key schedule */
    for (uint32_t m = 0; m < CC_MODULES; m++) {
        uint32_t lns = 0;
        size_t slen = cc_generate_c_module(ctrl->cc_mod_src[m], sizeof(ctrl->cc_mod_src[m]), m, &lns);
        ctrl->cc_mod_len[m] = (uint32_t)slen;
        ctrl->cc_mod_lines[m] = lns;
    }
    lz_init_corpus(shared_lz, lz_blk);
    uint8_t bench_key[32];
    for (int i = 0; i < 32; i++) bench_key[i] = (uint8_t)(i * 7 + 0x3AU);
    aes256_expand_key(bench_key, ctrl->rk256);

    /* Read CPU sysfs topology for all allowed logical CPUs */
    static cpu_topo_t topo[MAX_WORKERS];
    for (uint32_t i = 0; i < n_cpus; i++) read_cpu_topology(cpu_ids[i], &topo[i]);

    int pin_ok = pin_to_cpu(cpu_ids[0]);

    /* Spawn N-1 persistent futex-sleeping worker processes */
    static long child_pids[MAX_WORKERS];
    uint32_t actual_n = 1;
    for (uint32_t w = 1; w < n_cpus; w++) {
        long pid = os_fork();
        if (pid < 0) break;
        if (pid == 0) {
            worker_loop(ctrl, w, cpu_ids[w], st_a, st_b, st_c, shared_lz, lz_blk);
            os_exit(0);
        }
        child_pids[actual_n++] = pid;
    }
    ctrl->n_workers = actual_n;
    ctrl->tu_mmap_enable = tu_enable;
    ctrl->stream_elems = stream_elems;

    worker_priv_t pw0;
    for (size_t z = 0; z < sizeof(pw0); z++) ((unsigned char *)&pw0)[z] = 0;
    pw0.lz_block_bytes = lz_blk;

    /* Phase 0: Parallel NUMA First-Touch Initialization across all cores */
    (void)master_run_nt_phase(ctrl, &pw0, st_a, st_b, st_c, shared_lz, PHASE_INIT_TOUCH, 0ULL, (uint64_t *)0, (uint64_t *)0);

    /* ---------------- Phase 1: Core-to-Core CAS Latency Topology ---------------- */
    uint32_t uniq_pkgs = 0, uniq_l3 = 0, uniq_nodes = 0, uniq_cores = 0;
    int any_has_l3 = 0;
    for (uint32_t i = 0; i < actual_n; i++) {
        if (topo[i].has_l3) any_has_l3 = 1;
        int seen_p = 0, seen_l = 0, seen_n = 0, seen_c = 0;
        for (uint32_t j = 0; j < i; j++) {
            if (topo[j].pkg_id == topo[i].pkg_id) seen_p = 1;
            if (topo[j].l3_id == topo[i].l3_id) seen_l = 1;
            if (topo[j].node_id == topo[i].node_id) seen_n = 1;
            if (topo[j].pkg_id == topo[i].pkg_id && topo[j].core_id == topo[i].core_id) seen_c = 1;
        }
        if (!seen_p) uniq_pkgs++;
        if (!seen_l) uniq_l3++;
        if (!seen_n) uniq_nodes++;
        if (!seen_c) uniq_cores++;
    }
    if (!any_has_l3) uniq_l3 = uniq_pkgs;
    /* Detect genuine multi-core sysfs topology vs KVM fake "N sockets x 1 core" or fake per-vCPU L3 */
    int topo_authentic = 0;
    if (actual_n >= 2 && pin_ok) {
        if (is_dedicated && (uniq_pkgs < actual_n || actual_n <= 2)) {
            topo_authentic = 1;
        } else if (!is_dedicated && uniq_pkgs < actual_n &&
                   ((any_has_l3 && uniq_l3 < actual_n) || uniq_cores < actual_n || (uniq_nodes > 1 && uniq_nodes < actual_n))) {
            topo_authentic = 1;
        }
    }

    uint64_t c2c_smt = 0, c2c_ccd = 0, c2c_xccd = 0, c2c_numa = 0;
    uint64_t c2c_samples[32];
    uint32_t n_c2c = 0;

    if (actual_n >= 2) {
        c2c_begin_quiet_suite(ctrl);
        if (topo_authentic) {
            uint64_t smt_s = 0, ccd_s = 0, xccd_s = 0, numa_s = 0;
            uint32_t smt_n = 0, ccd_n = 0, xccd_n = 0, numa_n = 0;
            for (uint32_t i = 0; i < actual_n && (smt_n < 2 || ccd_n < 3 || xccd_n < 3 || numa_n < 3); i += (actual_n > 32 ? actual_n / 16 : 1)) {
                for (uint32_t j = i + 1; j < actual_n; j++) {
                    int same_pkg  = (topo[i].pkg_id == topo[j].pkg_id);
                    int same_node = (topo[i].node_id == topo[j].node_id);
                    int same_l3   = (topo[i].l3_id == topo[j].l3_id);
                    int same_core = (same_pkg && topo[i].core_id == topo[j].core_id);
                    if (same_core && smt_n < 2) {
                        uint64_t v = measure_c2c_pair_tenths_ns(ctrl, i, j);
                        if (v > 0) { smt_s += v; smt_n++; if (n_c2c < 32) c2c_samples[n_c2c++] = v; }
                    } else if (!same_core && same_l3 && same_pkg && ccd_n < 3) {
                        uint64_t v = measure_c2c_pair_tenths_ns(ctrl, i, j);
                        if (v > 0) { ccd_s += v; ccd_n++; if (n_c2c < 32) c2c_samples[n_c2c++] = v; }
                    } else if (!same_l3 && same_pkg && same_node && xccd_n < 3) {
                        uint64_t v = measure_c2c_pair_tenths_ns(ctrl, i, j);
                        if (v > 0) { xccd_s += v; xccd_n++; if (n_c2c < 32) c2c_samples[n_c2c++] = v; }
                    } else if ((!same_pkg || !same_node) && numa_n < 3) {
                        uint64_t v = measure_c2c_pair_tenths_ns(ctrl, i, j);
                        if (v > 0) { numa_s += v; numa_n++; if (n_c2c < 32) c2c_samples[n_c2c++] = v; }
                    }
                }
            }
            if (smt_n > 0)  c2c_smt  = smt_s / smt_n;
            if (ccd_n > 0)  c2c_ccd  = ccd_s / ccd_n;
            if (xccd_n > 0) c2c_xccd = xccd_s / xccd_n;
            if (numa_n > 0) c2c_numa = numa_s / numa_n;
        }
        /* Stratified empirical sampling ONLY when sysfs topology is virtual/flat or produced 0 pairs */
        if (!topo_authentic || n_c2c == 0) {
            uint32_t step = (actual_n <= 16) ? 1U : (actual_n / 16U);
            if (step < 1U) step = 1U;
            for (uint32_t j = 1; j < actual_n && n_c2c < 22; j += step) {
                uint64_t v = measure_c2c_pair_tenths_ns(ctrl, 0, j);
                if (v > 0) c2c_samples[n_c2c++] = v;
            }
            if (actual_n >= 4 && n_c2c < 28) {
                uint64_t v1 = measure_c2c_pair_tenths_ns(ctrl, actual_n / 2, actual_n - 1);
                if (v1 > 0) c2c_samples[n_c2c++] = v1;
                uint64_t v2 = measure_c2c_pair_tenths_ns(ctrl, actual_n / 4, (actual_n * 3) / 4);
                if (v2 > 0) c2c_samples[n_c2c++] = v2;
                if (actual_n >= 8 && n_c2c < 30) {
                    uint64_t v3 = measure_c2c_pair_tenths_ns(ctrl, 1, 2);
                    if (v3 > 0) c2c_samples[n_c2c++] = v3;
                    uint64_t v4 = measure_c2c_pair_tenths_ns(ctrl, actual_n / 2, actual_n / 2 + 1);
                    if (v4 > 0) c2c_samples[n_c2c++] = v4;
                }
            }
        }
        c2c_end_quiet_suite(ctrl);
        if (n_c2c > 0) sort_u64(c2c_samples, n_c2c);
    }
    uint64_t c2c_min = (n_c2c > 0) ? c2c_samples[0] : 0;
    uint64_t c2c_p50 = (n_c2c > 0) ? c2c_samples[n_c2c / 2] : 0;
    uint64_t c2c_max = (n_c2c > 0) ? c2c_samples[n_c2c - 1] : 0;

    /* Gap-based bimodal/multi-cluster analyzer (eliminates cliff-edge P50 instability on 2-CCD / 2-NUMA VMs) */
    uint32_t c2c_clusters = (n_c2c > 0) ? 1U : 0U;
    uint64_t c2c_near = 0, c2c_far = 0;
    if (n_c2c >= 2) {
        uint32_t best_k = 0;
        uint64_t best_gap = 0;
        if (c2c_max >= 520ULL) { /* >= 52.0 ns */
            for (uint32_t k = 1; k < n_c2c; k++) {
                uint64_t prev = c2c_samples[k - 1], cur = c2c_samples[k];
                if (prev > 0 && cur >= (prev * 15ULL) / 10ULL && (cur - prev) >= 180ULL) {
                    if ((cur - prev) > best_gap) {
                        best_gap = cur - prev;
                        best_k = k;
                    }
                }
            }
        }
        if (best_k > 0) {
            c2c_clusters = 2U;
            uint64_t s_lo = 0, s_hi = 0;
            for (uint32_t k = 0; k < best_k; k++) s_lo += c2c_samples[k];
            for (uint32_t k = best_k; k < n_c2c; k++) s_hi += c2c_samples[k];
            c2c_near = s_lo / best_k;
            c2c_far  = s_hi / (n_c2c - best_k);
        } else {
            uint64_t s_all = 0;
            for (uint32_t k = 0; k < n_c2c; k++) s_all += c2c_samples[k];
            c2c_near = s_all / n_c2c;
            c2c_far  = c2c_near;
        }
    } else if (n_c2c == 1) {
        c2c_near = c2c_far = c2c_samples[0];
    }

    /* ------ Phase 2: All 1T Single-Core Baselines (Workers 1..N-1 asleep in futex!) ------ */
    /* Let non-master cores settle into C-states briefly for genuine Single-Core Boost */
    if (actual_n > 1) os_sleep_ms(25);

    /* 2.0 1T Real Silicon Boost Clock Probe (35ms 1-cycle ALU chain) */
    uint64_t clk_1t_mhz = measure_alu_clock_mhz(35000000ULL, &ctrl->slot[0].sink);

    /* 2A. 1T STREAM Triad (penetrates L3 using up to 384 MiB working set) */
    uint64_t stream_1t_tenths = 0;
    if (stream_elems > 0) {
        size_t s1_elems = stream_elems;
        size_t max_1t_elems = (128ULL * 1024ULL * 1024ULL) / sizeof(double); /* 3 * 128 = 384 MiB */
        if (s1_elems > max_1t_elems) s1_elems = max_1t_elems;
        uint64_t t0 = now_ns(), dt = 0, bytes = 0;
        double scalar = 3.0, sink_acc = 0.0;
        do {
            sink_acc += run_stream_triad_slice_vec(st_a, st_b, st_c, 0, s1_elems, scalar);
            st_b[0] += 1e-9;
            bytes += (uint64_t)s1_elems * 24ULL;
            dt = now_ns() - t0;
        } while (dt < 450000000ULL);
        ctrl->slot[0].sink ^= (uint64_t)(sink_acc * 1000.0);
        stream_1t_tenths = rate_mbs_tenths(bytes, dt);
    }

    /* 2B. 1T C11/SSA Optimizing Compilation */
    uint64_t comp_1t_tenths = 0;
    if (pw0.cc_arena) {
        uint64_t t0 = now_ns(), dt = 0, lines = 0;
        uint32_t job = 0;
        do {
            uint32_t mid = (job++) & (CC_MODULES - 1U);
            void *tu_arena = (tu_enable && ((job & 15U) == 0U)) ? os_mmap(CC_ARENA_BYTES, 0) : (void *)0;
            void *use_buf = tu_arena ? tu_arena : pw0.cc_arena;
            size_t use_cap = tu_arena ? CC_ARENA_BYTES : pw0.cc_arena_cap;
            size_t csz = 0;
            uint64_t h = cc_compile_unit(ctrl->cc_mod_src[mid], ctrl->cc_mod_len[mid], use_buf, use_cap, &csz);
            if (tu_arena) os_munmap(tu_arena, CC_ARENA_BYTES);
            if (h != 0 && csz > 0) {
                lines += ctrl->cc_mod_lines[mid];
                ctrl->slot[0].sink ^= h;
            }
            dt = now_ns() - t0;
        } while (dt < 750000000ULL);
        comp_1t_tenths = rate_klocs_tenths(lines, dt);
    }

    /* 2C. 1T LZ Dictionary Compression + Decompression */
    uint64_t lz_1t_tenths = 0;
    if (pw0.lz_in && pw0.lz_comp && pw0.lz_dec && pw0.lz_head && pw0.lz_chain) {
        uint64_t t0 = now_ns(), dt = 0, bytes = 0;
        uint32_t pass = 0;
        do {
            pw0.lz_in[(pass * 4096U) & (lz_blk - 1)] ^= (uint8_t)(pass + 1U);
            size_t csz = lz_compress_block(pw0.lz_in, lz_blk, pw0.lz_comp, lz_blk + 65536ULL, pw0.lz_head, pw0.lz_chain, pw0.lz_win_mask);
            size_t dsz = lz_decompress_block(pw0.lz_comp, csz, pw0.lz_dec, lz_blk);
            bytes += (uint64_t)(lz_blk + dsz);
            ctrl->slot[0].sink ^= csz + dsz;
            pass++;
            dt = now_ns() - t0;
        } while (dt < 750000000ULL);
        lz_1t_tenths = rate_mbs_tenths(bytes, dt);
    }

    /* 2D. 1T AES-256-GCM Authenticated Crypto */
    uint64_t aes_1t_tenths = 0;
    if (pw0.aes_buf) {
        uint64_t t0 = now_ns(), dt = 0, bytes = 0, ctr = 1ULL, tag = 0;
        do {
            for (int r = 0; r < 8; r++) {
#if defined(__x86_64__)
#ifdef SDP_HAVE_X86_VAES_ATTR
                if (g_aes_isa == AES_ISA_VAES) tag ^= aes256_gcm_kern_vaes(ctrl->rk256, pw0.aes_buf, pw0.aes_bytes, ctr);
                else
#endif
                if (g_aes_isa == AES_ISA_AESNI) tag ^= aes256_gcm_kern_aesni(ctrl->rk256, pw0.aes_buf, pw0.aes_bytes, ctr);
                else
#elif defined(__aarch64__) && (defined(SDP_HAVE_ARM64_CRYPTO_ATTR) || defined(__ARM_FEATURE_CRYPTO))
                if (g_aes_isa == AES_ISA_ARMCE) tag ^= aes256_gcm_kern_armce(ctrl->rk256, pw0.aes_buf, pw0.aes_bytes, ctr);
                else
#endif
                tag ^= aes256_gcm_kern_soft(ctrl->rk256, pw0.aes_buf, pw0.aes_bytes, ctr);
                ctr += (pw0.aes_bytes >> 4);
                bytes += pw0.aes_bytes;
            }
            dt = now_ns() - t0;
        } while (dt < 600000000ULL);
        ctrl->slot[0].sink ^= tag;
        aes_1t_tenths = rate_mbs_tenths(bytes, dt);
    }

    /* 2E. 1T SIMD Dense Matrix FP32 FMA */
    uint64_t fma_1t_tenths = 0;
    if (pw0.fma_buf) {
        volatile float fsink = 0.0f;
        /* Quick warmup for AVX-512 clock transition */
        (void)run_fma_burst(pw0.fma_buf, pw0.fma_buf + 64, 16384U, &fsink);
        uint64_t t0 = now_ns(), dt = 0, flops = 0;
        do {
            flops += run_fma_burst(pw0.fma_buf, pw0.fma_buf + 64, 16384U, &fsink);
            dt = now_ns() - t0;
        } while (dt < 700000000ULL);
        ctrl->slot[0].sink ^= (uint64_t)(fsink * 1000.0f);
        fma_1t_tenths = rate_gflops_tenths(flops, dt);
    }

    /* ---------------- Phase 3: All-Core NT Throughput & 5s FMA Burn ---------------- */
    uint64_t stream_nt_tenths = stream_1t_tenths;
    uint64_t comp_nt_tenths   = comp_1t_tenths;
    uint64_t lz_nt_tenths     = lz_1t_tenths;
    uint64_t aes_nt_tenths    = aes_1t_tenths;
    uint64_t fma_nt_tenths    = fma_1t_tenths;
    uint64_t fma_peak_tenths  = fma_1t_tenths;
    uint64_t fma_sust_tenths  = 1000ULL; /* 100.0% */

    /* 3A. NT STREAM Triad (if >= 2 workers) */
    if (actual_n >= 2 && stream_elems > 0) {
        uint64_t dt = master_run_nt_phase(ctrl, &pw0, st_a, st_b, st_c, shared_lz,
                                          PHASE_STREAM_NT, 550000000ULL, (uint64_t *)0, (uint64_t *)0);
        uint64_t tot_b = 0;
        for (uint32_t w = 0; w < actual_n; w++) tot_b += ctrl->slot[w].work_units;
        stream_nt_tenths = rate_mbs_tenths(tot_b, dt);
    }

    /* 3B. NT C11/SSA Compilation (-jN dynamic work queue) */
    if (actual_n >= 2) {
        uint64_t dt = master_run_nt_phase(ctrl, &pw0, st_a, st_b, st_c, shared_lz,
                                          PHASE_COMPILE_NT, 1200000000ULL, (uint64_t *)0, (uint64_t *)0);
        uint64_t tot_lines = 0;
        for (uint32_t w = 0; w < actual_n; w++) tot_lines += ctrl->slot[w].work_units;
        comp_nt_tenths = rate_klocs_tenths(tot_lines, dt);
    }

    /* 3C. NT LZ Dictionary Codec */
    if (actual_n >= 2) {
        uint64_t dt = master_run_nt_phase(ctrl, &pw0, st_a, st_b, st_c, shared_lz,
                                          PHASE_LZ_NT, 1200000000ULL, (uint64_t *)0, (uint64_t *)0);
        uint64_t tot_b = 0;
        for (uint32_t w = 0; w < actual_n; w++) tot_b += ctrl->slot[w].work_units;
        lz_nt_tenths = rate_mbs_tenths(tot_b, dt);
    }

    /* 3D. NT AES-256-GCM Crypto */
    if (actual_n >= 2) {
        uint64_t dt = master_run_nt_phase(ctrl, &pw0, st_a, st_b, st_c, shared_lz,
                                          PHASE_AES_NT, 1000000000ULL, (uint64_t *)0, (uint64_t *)0);
        uint64_t tot_b = 0;
        for (uint32_t w = 0; w < actual_n; w++) tot_b += ctrl->slot[w].work_units;
        aes_nt_tenths = rate_mbs_tenths(tot_b, dt);
    }

    /* 3E. Continuous 5.0s Uninterrupted All-Core SIMD FMA Burn (runs even on 1C to test thermal/burst throttling!) */
    {
        uint64_t win_flops[10] = {0};
        uint64_t win_dt[10] = {0};
        uint64_t dt = master_run_nt_phase(ctrl, &pw0, st_a, st_b, st_c, shared_lz,
                                          PHASE_FMA_NT, 5100000000ULL, win_flops, win_dt);
        uint64_t tot_flops = 0;
        for (uint32_t w = 0; w < actual_n; w++) tot_flops += ctrl->slot[w].work_units;
        fma_nt_tenths = rate_gflops_tenths(tot_flops, dt);
        if (actual_n == 1 && fma_1t_tenths == 0) fma_1t_tenths = fma_nt_tenths;

        /* Compute true peak ~1.0s rolling rate across all 2-window pairs vs final ~1.5s steady rate */
        uint64_t peak_t = 0;
        for (int wi = 0; wi < 9; wi++) {
            uint64_t w_fl = win_flops[wi] + win_flops[wi + 1];
            uint64_t w_dt = win_dt[wi] + win_dt[wi + 1];
            uint64_t w_rt = rate_gflops_tenths(w_fl, w_dt);
            if (w_rt > peak_t) peak_t = w_rt;
        }
        if (fma_nt_tenths > peak_t) peak_t = fma_nt_tenths;
        uint64_t tail_fl = win_flops[7] + win_flops[8] + win_flops[9];
        uint64_t tail_dt = win_dt[7] + win_dt[8] + win_dt[9];
        uint64_t tail_t = rate_gflops_tenths(tail_fl, tail_dt);
        if (tail_t > peak_t) peak_t = tail_t;

        if (peak_t > 0) {
            fma_peak_tenths = peak_t;
            double pct = ((double)tail_t * 100.0) / (double)peak_t;
            uint64_t pct_t = (uint64_t)(pct * 10.0 + 0.5);
            if (pct_t > 1000ULL) pct_t = 1000ULL;
            if (pct_t > 0) fma_sust_tenths = pct_t;
        }
    }

    /* 3F. Simultaneous All-Core Steady-State Effective Silicon Clock Probe (40ms right after 5s burn) */
    uint64_t clk_nt_mhz = clk_1t_mhz;
    {
        (void)master_run_nt_phase(ctrl, &pw0, st_a, st_b, st_c, shared_lz,
                                  PHASE_CLOCK_NT, 40000000ULL, (uint64_t *)0, (uint64_t *)0);
        uint64_t sum_mhz = 0, cnt_mhz = 0;
        for (uint32_t w = 0; w < actual_n; w++) {
            if (ctrl->slot[w].work_units > 100ULL) {
                sum_mhz += ctrl->slot[w].work_units;
                cnt_mhz++;
            }
        }
        if (cnt_mhz > 0) clk_nt_mhz = (sum_mhz + cnt_mhz / 2ULL) / cnt_mhz;
        if (actual_n == 1 && clk_1t_mhz == 0) clk_1t_mhz = clk_nt_mhz;
    }

    /* Shut down & reap all worker processes cleanly */
    ctrl->phase = PHASE_EXIT;
    __atomic_store_n(&ctrl->go_flag, 1U, __ATOMIC_RELEASE);
    __atomic_fetch_add(&ctrl->epoch, 1U, __ATOMIC_ACQ_REL);
    if (actual_n > 1) {
        os_futex_wake(&ctrl->epoch, MAX_WORKERS);
        for (uint32_t w = 1; w < actual_n; w++) (void)os_waitpid(child_pids[w], 0);
    }

    /* Emit structured key=value report */
    char out_raw[2048];
    out_buf_t ob = { out_raw, sizeof(out_raw), 0 };
    ob_kv_str(&ob,  "status", "ok");
    ob_kv_u64(&ob,  "threads", actual_n);
    ob_kv_str(&ob,  "fma_isa", fma_isa_name(g_fma_isa));
    ob_kv_str(&ob,  "aes_isa", aes_isa_name(g_aes_isa));
    ob_kv_u64(&ob,  "clk_1t_mhz", clk_1t_mhz);
    ob_kv_u64(&ob,  "clk_nt_mhz", clk_nt_mhz);
    ob_kv_u64(&ob,  "stream_ws_mb", stream_tot_mb);
    ob_kv_dec1(&ob, "stream_1t_mbs", stream_1t_tenths);
    ob_kv_dec1(&ob, "stream_nt_mbs", stream_nt_tenths);
    ob_kv_dec1(&ob, "compile_1t_klocs", comp_1t_tenths);
    ob_kv_dec1(&ob, "compile_nt_klocs", comp_nt_tenths);
    ob_kv_dec1(&ob, "lz_1t_mbs", lz_1t_tenths);
    ob_kv_dec1(&ob, "lz_nt_mbs", lz_nt_tenths);
    ob_kv_dec1(&ob, "fma_1t_gflops", fma_1t_tenths);
    ob_kv_dec1(&ob, "fma_nt_gflops", fma_nt_tenths);
    ob_kv_dec1(&ob, "fma_peak_gflops", fma_peak_tenths);
    ob_kv_dec1(&ob, "fma_sust_pct", fma_sust_tenths);
    ob_kv_dec1(&ob, "aes_1t_mbs", aes_1t_tenths);
    ob_kv_dec1(&ob, "aes_nt_mbs", aes_nt_tenths);
    ob_kv_u64(&ob,  "topo_authentic", (uint64_t)topo_authentic);
    ob_kv_u64(&ob,  "topo_pkgs", uniq_pkgs);
    ob_kv_u64(&ob,  "topo_ccds", uniq_l3);
    ob_kv_u64(&ob,  "topo_nodes", uniq_nodes);
    ob_kv_u64(&ob,  "c2c_clusters", c2c_clusters);
    ob_kv_dec1(&ob, "c2c_smt_ns", c2c_smt);
    ob_kv_dec1(&ob, "c2c_ccd_ns", c2c_ccd);
    ob_kv_dec1(&ob, "c2c_xccd_ns", c2c_xccd);
    ob_kv_dec1(&ob, "c2c_numa_ns", c2c_numa);
    ob_kv_dec1(&ob, "c2c_near_ns", c2c_near);
    ob_kv_dec1(&ob, "c2c_far_ns", c2c_far);
    ob_kv_dec1(&ob, "c2c_min_ns", c2c_min);
    ob_kv_dec1(&ob, "c2c_p50_ns", c2c_p50);
    ob_kv_dec1(&ob, "c2c_max_ns", c2c_max);
    (void)os_write_stdout(ob.buf, ob.len);
    os_exit_group(0);
}

#ifdef FREESTANDING_X86_64
__asm__(
    ".global _start\n"
    "_start:\n"
    "mov (%rsp), %rdi\n"
    "lea 8(%rsp), %rsi\n"
    "and $-16, %rsp\n"
    "call c_main\n"
);
#else
int main(int argc, char **argv) {
    c_main(argc, argv);
    return 0;
}
#endif
