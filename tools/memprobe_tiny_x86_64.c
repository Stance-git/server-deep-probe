/*
 * Copyright (c) 2026 Stance-git (https://github.com/Stance-git/server-deep-probe)
 * SPDX-License-Identifier: LicenseRef-Stance-NCSA-NoClaude-1.0
 * License: NCSA-NC-1.0 (Share-Alike | Non-Commercial & Ad-Free | No Claude)
 *
 * Freestanding Linux x86_64 DRAM Bandwidth, L1/L2/L3/DRAM Pointer-Chasing
 * Latency Ladder & vCPU Scheduling Wakeup Jitter Probe.
 * Zero libc dependency (raw Linux syscalls: write, mmap, nanosleep, clock_gettime, exit_group).
 * Build: gcc -nostdlib -static -O3 -fno-tree-loop-distribute-patterns -fno-stack-protector \
 *            -fno-ident -fno-asynchronous-unwind-tables -Wl,--build-id=none -s \
 *            tools/memprobe_tiny_x86_64.c -o memprobe_tiny
 * Output: write_mbs|read_mbs|copy_mbs|dram_ns|l1_ns|l2_ns|l3_ns|jit_p50_us|jit_p99_us
 */
typedef unsigned long size_t;
typedef unsigned long uint64_t;
typedef unsigned int uint32_t;
struct timespec { long tv_sec; long tv_nsec; };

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
    struct timespec ts;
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

    /* 1. Sequential Write (unique per-cacheline pattern prevents KSM/compression folding) */
    uint64_t t0 = now_ns(), dt = 0, passes = 0;
    do {
        volatile uint64_t *p = a; uint64_t v = 0x123456789ABCDEF0ULL + passes * 0x9E3779B97F4A7C15ULL;
        for (size_t i = 0; i < words; i += 4) {
            uint64_t m = v ^ (uint64_t)i;
            p[i] = m; p[i+1] = ~m; p[i+2] = m + 0x55AA55AA55AA55AAULL; p[i+3] = m ^ 0xAA55AA55AA55AA55ULL;
        }
        passes++; dt = now_ns() - t0;
    } while (dt < 650000000ULL && passes < 64);
    uint64_t w_t = (mb * passes * 10000000000ULL) / (dt ? dt : 1);

    /* 2. Sequential Read */
    t0 = now_ns(); passes = 0;
    volatile uint64_t sink = 0;
    do {
        uint64_t s0 = 0, s1 = 0, s2 = 0, s3 = 0; const uint64_t *p = a;
        for (size_t i = 0; i < words; i += 4) { s0 += p[i]; s1 += p[i+1]; s2 += p[i+2]; s3 += p[i+3]; }
        sink = sink ^ (s0 + s1 + s2 + s3);
        passes++; dt = now_ns() - t0;
    } while (dt < 650000000ULL && passes < 64);
    uint64_t r_t = (mb * passes * 10000000000ULL) / (dt ? dt : 1);

    /* 3. Memory Copy (ERMS/FSRM rep movsq) */
    t0 = now_ns(); passes = 0;
    do {
        void *dst = b; const void *src = a; size_t cnt = words;
        __asm__ volatile("rep movsq" : "+D"(dst), "+S"(src), "+c"(cnt) :: "memory");
        a[passes % words] ^= sink;
        passes++; dt = now_ns() - t0;
    } while (dt < 650000000ULL && passes < 64);
    uint64_t c_t = (mb * passes * 10000000000ULL) / (dt ? dt : 1);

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
        struct timespec req;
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
