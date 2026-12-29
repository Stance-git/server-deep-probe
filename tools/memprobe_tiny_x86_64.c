/*
 * Copyright (c) 2026 Stance-git
 * SPDX-License-Identifier: AGPL-3.0-only
 *
 * Freestanding Linux x86_64 SIMD Non-Temporal DRAM Bandwidth (AVX-512/AVX2/SSE2),
 * L1/L2/L3/DRAM Pointer-Chasing Latency Ladder & vCPU Wakeup Jitter Probe.
 * Zero libc dependency (raw Linux syscalls: write, mmap, nanosleep, clock_gettime, exit_group).
 * Build: gcc -ffreestanding -nostdlib -static -O3 -fno-tree-loop-distribute-patterns \
 *            -fno-stack-protector -fno-ident -fno-asynchronous-unwind-tables \
 *            -Wl,--build-id=none -s tools/memprobe_tiny_x86_64.c -o memprobe_tiny
 * Output: write_mbs|read_mbs|copy_mbs|dram_ns|l1_ns|l2_ns|l3_ns|jit_p50_us|jit_p99_us
 */
typedef unsigned long size_t;
typedef unsigned long uint64_t;
typedef unsigned int uint32_t;
struct k_timespec { long tv_sec; long tv_nsec; };

#include <immintrin.h>

static inline long sys1(long n, long a) {
    long r; __asm__ volatile("syscall" : "=a"(r) : "a"(n), "D"(a) : "rcx", "r11", "memory"); return r;
}
static inline long sys2(long n, long a, long b) {
    long r; __asm__ volatile("syscall" : "=a"(r) : "a"(n), "D"(a), "S"(b) : "rcx", "r11", "memory"); return r;
}
static inline long sys3(long n, long a, long b, long c) {
    long r; __asm__ volatile("syscall" : "=a"(r) : "a"(n), "D"(a), "S"(b), "d"(c) : "rcx", "r11", "memory"); return r;
}
static inline void *sys_mmap(size_t len) {
    long r;
    register long r10 __asm__("r10") = 0x22; /* MAP_PRIVATE | MAP_ANONYMOUS */
    register long r8  __asm__("r8")  = -1;
    register long r9  __asm__("r9")  = 0;
    __asm__ volatile("syscall" : "=a"(r) : "a"(9), "D"(0L), "S"(len), "d"(3L), "r"(r10), "r"(r8), "r"(r9) : "rcx", "r11", "memory");
    return (r < 0 && r > -4096) ? (void *)0 : (void *)r;
}
static uint64_t now_ns(void) {
    struct k_timespec ts;
    sys2(228, 1 /* CLOCK_MONOTONIC */, (long)&ts);
    return (uint64_t)ts.tv_sec * 1000000000ULL + (uint64_t)ts.tv_nsec;
}
static int u64_to_dec1(char *out, uint64_t tenths) {
    char tmp[32]; int n = 0, p = 0;
    uint64_t whole = tenths / 10, frac = tenths % 10;
    if (whole == 0) tmp[n++] = '0';
    while (whole > 0) { tmp[n++] = (char)('0' + (whole % 10)); whole /= 10; }
    while (n > 0) out[p++] = tmp[--n];
    out[p++] = '.';
    out[p++] = (char)('0' + frac);
    return p;
}
static inline uint64_t rate_mbs_tenths(uint64_t total_mb, uint64_t dt_ns) {
    if (dt_ns == 0 || total_mb == 0) return 0;
    double mbs = ((double)total_mb * 1000000000.0) / (double)dt_ns;
    return (uint64_t)(mbs * 10.0 + 0.5);
}

/* Runtime SIMD level detector: 2 = AVX-512F, 1 = AVX2, 0 = SSE2 */
static int detect_mem_simd(void) {
    uint32_t eax, ebx, ecx, edx, max_leaf;
    __asm__ volatile("cpuid" : "=a"(max_leaf), "=b"(ebx), "=c"(ecx), "=d"(edx) : "a"(0));
    if (max_leaf < 7) return 0;
    __asm__ volatile("cpuid" : "=a"(eax), "=b"(ebx), "=c"(ecx), "=d"(edx) : "a"(1), "c"(0));
    if (!((ecx >> 27) & 1) || !((ecx >> 28) & 1)) return 0;
    uint32_t xlo, xhi;
    __asm__ volatile("xgetbv" : "=a"(xlo), "=d"(xhi) : "c"(0));
    uint64_t xcr0 = ((uint64_t)xhi << 32) | xlo;
    if ((xcr0 & 0x6ULL) != 0x6ULL) return 0;
    uint32_t b7, c7, d7;
    __asm__ volatile("cpuid" : "=a"(eax), "=b"(b7), "=c"(c7), "=d"(d7) : "a"(7), "c"(0));
    if (((xcr0 & 0xE6ULL) == 0xE6ULL) && ((b7 >> 16) & 1)) return 2;
    if ((b7 >> 5) & 1) return 1;
    return 0;
}

__attribute__((target("avx512f")))
static void nt_write_avx512(uint64_t *dst, size_t bytes, uint64_t seed) {
    __m512i v0 = _mm512_set_epi64(seed ^ 0x77ULL, ~seed, seed + 0x55AAULL, seed ^ 0xAA55ULL,
                                  seed + 0x1234ULL, ~(seed + 7ULL), seed ^ 0xF00DULL, seed);
    __m512i step = _mm512_set1_epi64(0x9E3779B97F4A7C15ULL);
    unsigned char *p = (unsigned char *)dst;
    for (size_t off = 0; off + 256 <= bytes; off += 256) {
        _mm512_stream_si512((__m512i *)(p + off + 0), v0);
        v0 = _mm512_add_epi64(v0, step);
        _mm512_stream_si512((__m512i *)(p + off + 64), v0);
        _mm512_stream_si512((__m512i *)(p + off + 128), v0);
        _mm512_stream_si512((__m512i *)(p + off + 192), v0);
    }
    _mm_sfence();
}

__attribute__((target("avx2")))
static void nt_write_avx2(uint64_t *dst, size_t bytes, uint64_t seed) {
    __m256i v0 = _mm256_set_epi64x(seed ^ 0x77ULL, ~seed, seed + 0x55AAULL, seed);
    __m256i step = _mm256_set1_epi64x(0x9E3779B97F4A7C15ULL);
    unsigned char *p = (unsigned char *)dst;
    for (size_t off = 0; off + 128 <= bytes; off += 128) {
        _mm256_stream_si256((__m256i *)(p + off + 0), v0);
        v0 = _mm256_add_epi64(v0, step);
        _mm256_stream_si256((__m256i *)(p + off + 32), v0);
        _mm256_stream_si256((__m256i *)(p + off + 64), v0);
        _mm256_stream_si256((__m256i *)(p + off + 96), v0);
    }
    _mm_sfence();
}

static void nt_write_sse2(uint64_t *dst, size_t bytes, uint64_t seed) {
    __m128i v0 = _mm_set_epi64x(~seed, seed);
    __m128i step = _mm_set1_epi64x(0x9E3779B97F4A7C15ULL);
    unsigned char *p = (unsigned char *)dst;
    for (size_t off = 0; off + 64 <= bytes; off += 64) {
        _mm_stream_si128((__m128i *)(p + off + 0), v0);
        v0 = _mm_add_epi64(v0, step);
        _mm_stream_si128((__m128i *)(p + off + 16), v0);
        _mm_stream_si128((__m128i *)(p + off + 32), v0);
        _mm_stream_si128((__m128i *)(p + off + 48), v0);
    }
    _mm_sfence();
}

__attribute__((target("avx512f")))
static uint64_t wide_read_avx512(const uint64_t *src, size_t bytes) {
    __m512i a0 = _mm512_setzero_si512(), a1 = _mm512_setzero_si512();
    __m512i a2 = _mm512_setzero_si512(), a3 = _mm512_setzero_si512();
    const unsigned char *p = (const unsigned char *)src;
    for (size_t off = 0; off + 256 <= bytes; off += 256) {
        a0 = _mm512_add_epi64(a0, _mm512_load_si512((const __m512i *)(p + off + 0)));
        a1 = _mm512_add_epi64(a1, _mm512_load_si512((const __m512i *)(p + off + 64)));
        a2 = _mm512_add_epi64(a2, _mm512_load_si512((const __m512i *)(p + off + 128)));
        a3 = _mm512_add_epi64(a3, _mm512_load_si512((const __m512i *)(p + off + 192)));
    }
    a0 = _mm512_add_epi64(_mm512_add_epi64(a0, a1), _mm512_add_epi64(a2, a3));
    return (uint64_t)_mm_cvtsi128_si64(_mm512_castsi512_si128(a0));
}

__attribute__((target("avx2")))
static uint64_t wide_read_avx2(const uint64_t *src, size_t bytes) {
    __m256i a0 = _mm256_setzero_si256(), a1 = _mm256_setzero_si256();
    __m256i a2 = _mm256_setzero_si256(), a3 = _mm256_setzero_si256();
    const unsigned char *p = (const unsigned char *)src;
    for (size_t off = 0; off + 128 <= bytes; off += 128) {
        a0 = _mm256_add_epi64(a0, _mm256_load_si256((const __m256i *)(p + off + 0)));
        a1 = _mm256_add_epi64(a1, _mm256_load_si256((const __m256i *)(p + off + 32)));
        a2 = _mm256_add_epi64(a2, _mm256_load_si256((const __m256i *)(p + off + 64)));
        a3 = _mm256_add_epi64(a3, _mm256_load_si256((const __m256i *)(p + off + 96)));
    }
    a0 = _mm256_add_epi64(_mm256_add_epi64(a0, a1), _mm256_add_epi64(a2, a3));
    return (uint64_t)_mm_cvtsi128_si64(_mm256_castsi256_si128(a0));
}

static uint64_t wide_read_sse2(const uint64_t *src, size_t bytes) {
    __m128i a0 = _mm_setzero_si128(), a1 = _mm_setzero_si128();
    const unsigned char *p = (const unsigned char *)src;
    for (size_t off = 0; off + 64 <= bytes; off += 64) {
        a0 = _mm_add_epi64(a0, _mm_load_si128((const __m128i *)(p + off + 0)));
        a1 = _mm_add_epi64(a1, _mm_load_si128((const __m128i *)(p + off + 16)));
        a0 = _mm_add_epi64(a0, _mm_load_si128((const __m128i *)(p + off + 32)));
        a1 = _mm_add_epi64(a1, _mm_load_si128((const __m128i *)(p + off + 48)));
    }
    return (uint64_t)_mm_cvtsi128_si64(_mm_add_epi64(a0, a1));
}

__attribute__((target("avx512f")))
static void nt_copy_avx512(uint64_t *dst, const uint64_t *src, size_t bytes) {
    unsigned char *d = (unsigned char *)dst;
    const unsigned char *s = (const unsigned char *)src;
    for (size_t off = 0; off + 256 <= bytes; off += 256) {
        __m512i v0 = _mm512_load_si512((const __m512i *)(s + off + 0));
        __m512i v1 = _mm512_load_si512((const __m512i *)(s + off + 64));
        __m512i v2 = _mm512_load_si512((const __m512i *)(s + off + 128));
        __m512i v3 = _mm512_load_si512((const __m512i *)(s + off + 192));
        _mm512_stream_si512((__m512i *)(d + off + 0), v0);
        _mm512_stream_si512((__m512i *)(d + off + 64), v1);
        _mm512_stream_si512((__m512i *)(d + off + 128), v2);
        _mm512_stream_si512((__m512i *)(d + off + 192), v3);
    }
    _mm_sfence();
}

__attribute__((target("avx2")))
static void nt_copy_avx2(uint64_t *dst, const uint64_t *src, size_t bytes) {
    unsigned char *d = (unsigned char *)dst;
    const unsigned char *s = (const unsigned char *)src;
    for (size_t off = 0; off + 128 <= bytes; off += 128) {
        __m256i v0 = _mm256_load_si256((const __m256i *)(s + off + 0));
        __m256i v1 = _mm256_load_si256((const __m256i *)(s + off + 32));
        __m256i v2 = _mm256_load_si256((const __m256i *)(s + off + 64));
        __m256i v3 = _mm256_load_si256((const __m256i *)(s + off + 96));
        _mm256_stream_si256((__m256i *)(d + off + 0), v0);
        _mm256_stream_si256((__m256i *)(d + off + 32), v1);
        _mm256_stream_si256((__m256i *)(d + off + 64), v2);
        _mm256_stream_si256((__m256i *)(d + off + 96), v3);
    }
    _mm_sfence();
}

static void nt_copy_sse2(uint64_t *dst, const uint64_t *src, size_t bytes) {
    unsigned char *d = (unsigned char *)dst;
    const unsigned char *s = (const unsigned char *)src;
    for (size_t off = 0; off + 64 <= bytes; off += 64) {
        __m128i v0 = _mm_load_si128((const __m128i *)(s + off + 0));
        __m128i v1 = _mm_load_si128((const __m128i *)(s + off + 16));
        __m128i v2 = _mm_load_si128((const __m128i *)(s + off + 32));
        __m128i v3 = _mm_load_si128((const __m128i *)(s + off + 48));
        _mm_stream_si128((__m128i *)(d + off + 0), v0);
        _mm_stream_si128((__m128i *)(d + off + 16), v1);
        _mm_stream_si128((__m128i *)(d + off + 32), v2);
        _mm_stream_si128((__m128i *)(d + off + 48), v3);
    }
    _mm_sfence();
}

static uint64_t chase_lat_tenths_ns(uint64_t *a, uint32_t *perm, size_t span_bytes, size_t steps, volatile uint64_t *sink_p) {
    size_t n_nodes = span_bytes / 64ULL;
    if (n_nodes < 16 || !perm) return 0;
    for (size_t i = 0; i < n_nodes; i++) perm[i] = (uint32_t)i;
    uint64_t rng = 0x9E3779B97F4A7C15ULL ^ (uint64_t)span_bytes;
    for (size_t i = n_nodes - 1; i > 0; i--) {
        rng ^= rng >> 12; rng ^= rng << 25; rng ^= rng >> 27;
        size_t j = (size_t)((rng * 0x2545F4914F6CDD1DULL) % i);
        uint32_t tmp = perm[i]; perm[i] = perm[j]; perm[j] = tmp;
    }
    for (size_t i = 0; i < n_nodes - 1; i++) a[(size_t)perm[i] * 8ULL] = (uint64_t)perm[i + 1] * 8ULL;
    a[(size_t)perm[n_nodes - 1] * 8ULL] = (uint64_t)perm[0] * 8ULL;

    size_t idx = 0;
    for (size_t w = 0; w < n_nodes; w++) idx = (size_t)a[idx];

    size_t loops = steps / 8ULL;
    if (loops < 1) loops = 1;
    uint64_t t0 = now_ns();
    for (size_t s = 0; s < loops; s++) {
        idx = (size_t)a[idx]; idx = (size_t)a[idx];
        idx = (size_t)a[idx]; idx = (size_t)a[idx];
        idx = (size_t)a[idx]; idx = (size_t)a[idx];
        idx = (size_t)a[idx]; idx = (size_t)a[idx];
    }
    uint64_t dt = now_ns() - t0;
    *sink_p = *sink_p ^ idx;
    return (dt * 10ULL) / (loops * 8ULL);
}

void __attribute__((used)) c_main(int argc, char **argv) {
    size_t mb = 128;
    if (argc > 1 && argv[1]) {
        long v = 0; const char *s = argv[1];
        while (*s >= '0' && *s <= '9') { v = v * 10 + (*s - '0'); s++; }
        if (v >= 16 && v <= 2048) mb = (size_t)v;
    }
    int simd = detect_mem_simd();
    size_t bytes = mb * 1024ULL * 1024ULL;
    size_t words = bytes / 8;
    uint64_t *a = (uint64_t *)sys_mmap(bytes);
    uint64_t *b = (uint64_t *)sys_mmap(bytes);
    if (!a || !b) sys1(231, 1);

    /* Non-compressible pseudo-random page touch: defeats Linux KSM same-page merging & Zswap/Zram zero-page overcommit */
    uint64_t rng = 0x9E3779B97F4A7C15ULL ^ (uint64_t)bytes;
    for (size_t i = 0; i < words; i += 4) {
        rng ^= rng >> 12; rng ^= rng << 25; rng ^= rng >> 27;
        uint64_t r1 = rng * 0x2545F4914F6CDD1DULL;
        uint64_t r2 = r1 ^ ((uint64_t)i * 0xBF58476D1CE4E5B9ULL);
        a[i] = r1;  a[i+1] = ~r2; a[i+2] = r1 ^ 0xA5A55A5AA5A55A5AULL; a[i+3] = r2 + (uint64_t)i;
        b[i] = ~r1; b[i+1] = r2;  b[i+2] = r2 ^ 0x5A5AA5A55A5AA5A5ULL; b[i+3] = r1 + (uint64_t)i;
    }

    /* 1. Sequential Write (Non-temporal streaming stores bypass RFO cache-allocate overhead) */
    uint64_t t0 = now_ns(), dt = 0, passes = 0;
    do {
        uint64_t seed = 0x123456789ABCDEF0ULL + passes * 0x9E3779B97F4A7C15ULL;
        if (simd == 2) nt_write_avx512(a, bytes, seed);
        else if (simd == 1) nt_write_avx2(a, bytes, seed);
        else nt_write_sse2(a, bytes, seed);
        passes++; dt = now_ns() - t0;
    } while (dt < 550000000ULL && passes < 64);
    uint64_t w_t = rate_mbs_tenths(mb * passes, dt);

    /* 2. Sequential Read (Wide SIMD load reduction alternating across both A and B spans = 2 * mb working set) */
    t0 = now_ns(); passes = 0;
    volatile uint64_t sink = 0;
    do {
        const uint64_t *rsrc = (passes & 1ULL) ? b : a;
        uint64_t acc = (simd == 2) ? wide_read_avx512(rsrc, bytes)
                     : (simd == 1) ? wide_read_avx2(rsrc, bytes)
                                   : wide_read_sse2(rsrc, bytes);
        sink = sink ^ acc;
        passes++; dt = now_ns() - t0;
    } while (dt < 550000000ULL && passes < 64);
    uint64_t r_t = rate_mbs_tenths(mb * passes, dt);

    /* 3. Memory Copy (STREAM Copy convention: Read src + Non-temporal Write dst = 2 * mb DRAM bus traffic) */
    t0 = now_ns(); passes = 0;
    do {
        if (simd == 2) nt_copy_avx512(b, a, bytes);
        else if (simd == 1) nt_copy_avx2(b, a, bytes);
        else nt_copy_sse2(b, a, bytes);
        a[passes % words] ^= sink;
        passes++; dt = now_ns() - t0;
    } while (dt < 550000000ULL && passes < 64);
    uint64_t c_t = rate_mbs_tenths(mb * 2ULL * passes, dt);

    /* 4. Cache & DRAM Latency Ladder: 16KB (L1) -> 256KB (L2) -> 8MB (L3) -> up to 256MB (DRAM, penetrates 96-192MB server L3) */
    size_t dram_mb = (mb >= 256 ? 256 : (mb >= 128 ? 128 : (mb >= 64 ? 64 : mb)));
    size_t l3_mb   = (mb >= 8 ? 8 : mb);
    size_t max_nodes = (dram_mb * 1024ULL * 1024ULL) / 64ULL;
    uint32_t *perm = (uint32_t *)sys_mmap(max_nodes * 4ULL);
    uint64_t l1_t = 0, l2_t = 0, l3_t = 0, dram_t = 0;
    if (perm) {
        l1_t   = chase_lat_tenths_ns(a, perm, 16ULL * 1024ULL,               16000000ULL, &sink);
        l2_t   = chase_lat_tenths_ns(a, perm, 256ULL * 1024ULL,              10000000ULL, &sink);
        l3_t   = chase_lat_tenths_ns(a, perm, l3_mb * 1024ULL * 1024ULL,      5000000ULL, &sink);
        dram_t = chase_lat_tenths_ns(a, perm, dram_mb * 1024ULL * 1024ULL,    4500000ULL, &sink);
    }

    /* 5. vCPU / Kernel Scheduling Wakeup Jitter (480 samples @ 500us nanosleep) */
    uint64_t *jit = (uint64_t *)sys_mmap(512 * sizeof(uint64_t));
    uint64_t p50_t = 0, p99_t = 0;
    if (jit) {
        struct k_timespec req;
        size_t cnt = 0;
        for (size_t k = 0; k < 484; k++) {
            req.tv_sec = 0;
            req.tv_nsec = 500000L;
            uint64_t s0 = now_ns();
            sys2(35 /* __NR_nanosleep */, (long)&req, 0L);
            uint64_t el = now_ns() - s0;
            if (k >= 4) {
                uint64_t ov = (el > 500000ULL) ? (el - 500000ULL) : 0ULL;
                jit[cnt++] = (ov + 50ULL) / 100ULL; /* tenths of us */
            }
        }
        for (size_t i = 1; i < cnt; i++) {
            uint64_t key = jit[i];
            size_t j = i;
            while (j > 0 && jit[j - 1] > key) {
                jit[j] = jit[j - 1];
                j--;
            }
            jit[j] = key;
        }
        if (cnt > 0) {
            p50_t = jit[cnt / 2];
            p99_t = jit[(cnt * 99) / 100];
        }
    }

    char out[192]; int pos = 0;
    pos += u64_to_dec1(out + pos, w_t);    out[pos++] = '|';
    pos += u64_to_dec1(out + pos, r_t);    out[pos++] = '|';
    pos += u64_to_dec1(out + pos, c_t);    out[pos++] = '|';
    pos += u64_to_dec1(out + pos, dram_t); out[pos++] = '|';
    pos += u64_to_dec1(out + pos, l1_t);   out[pos++] = '|';
    pos += u64_to_dec1(out + pos, l2_t);   out[pos++] = '|';
    pos += u64_to_dec1(out + pos, l3_t);   out[pos++] = '|';
    pos += u64_to_dec1(out + pos, p50_t);  out[pos++] = '|';
    pos += u64_to_dec1(out + pos, p99_t);  out[pos++] = '\n';
    sys3(1, 1, (long)out, pos);
    sys1(231, 0);
}
__asm__(
    ".global _start\n"
    "_start:\n"
    "mov (%rsp), %rdi\n"
    "lea 8(%rsp), %rsi\n"
    "and $-16, %rsp\n"
    "call c_main\n"
);
