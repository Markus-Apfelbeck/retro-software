/* made by constants.py; do not edit */
static const X LN2 = C(0xb17217f7, 0xd1cf79ac, 0);
static const X INVLN2 = C(0xb8aa3b29, 0x5c17f0bc, 1);
static const X INVLN10 = C(0xde5bd8a9, 0x37287195, -1);
static const X HALFPI = C(0xc90fdaa2, 0x2168c235, 1);
static const X QUARTER = C(0xc90fdaa2, 0x2168c235, 0);
static const X SIXTH = C(0x860a91c1, 0x6b9b2c23, 0);
static const X SQRT3 = C(0xddb3d742, 0xc265539e, 1);
static const X TAN15 = C(0x8930a2f4, 0xf66ab18a, -1);
#define SQRTHALF 0xb504f333f9de6484ull
enum { NEXPC = 16 };
static const u64 EXPC[] = {
    0x8000000000000000ull,
    0x4000000000000000ull,
    0x1555555555555555ull,
    0x0555555555555555ull,
    0x0111111111111111ull,
    0x002d82d82d82d82eull,
    0x0006806806806807ull,
    0x0000d00d00d00d01ull,
    0x0000171de3a556c7ull,
    0x0000024fc9f6ef14ull,
    0x00000035cc8acfebull,
    0x000000047bb63bfeull,
    0x000000005849184full,
    0x00000000064e5d2aull,
    0x00000000006b9fd0ull,
    0x000000000006b9fdull,
};
static const u64 ODD[] = {
    0x8000000000000000ull,
    0x2aaaaaaaaaaaaaabull,
    0x199999999999999aull,
    0x1249249249249249ull,
    0x0e38e38e38e38e39ull,
    0x0ba2e8ba2e8ba2e9ull,
    0x09d89d89d89d89d9ull,
    0x0888888888888889ull,
    0x0787878787878788ull,
    0x06bca1af286bca1bull,
    0x0618618618618618ull,
    0x0590b21642c8590bull,
    0x051eb851eb851eb8ull,
};
enum { NLOG = 10, NATAN = 13 };
enum { NSIN = 9 };
static const u64 SINC[] = {
    0x8000000000000000ull,
    0x1555555555555555ull,
    0x0111111111111111ull,
    0x0006806806806807ull,
    0x0000171de3a556c7ull,
    0x00000035cc8acfebull,
    0x000000005849184full,
    0x00000000006b9fd0ull,
    0x000000000000654bull,
};
enum { NCOS = 10 };
static const u64 COSC[] = {
    0x8000000000000000ull,
    0x4000000000000000ull,
    0x0555555555555555ull,
    0x002d82d82d82d82eull,
    0x0000d00d00d00d01ull,
    0x0000024fc9f6ef14ull,
    0x000000047bb63bfeull,
    0x00000000064e5d2aull,
    0x000000000006b9fdull,
    0x00000000000005a1ull,
};
static const u32 TWOPI[8] = { 0xa2f9836eu, 0x4e441529u, 0xfc2757d1u, 0xf534ddc0u, 0xdb629599u, 0x3c439041u, 0xfe5163abu, 0xdebbc561u };
