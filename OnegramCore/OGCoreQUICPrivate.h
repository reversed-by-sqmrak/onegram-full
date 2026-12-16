#ifndef OG_CORE_QUIC_PRIVATE_H
#define OG_CORE_QUIC_PRIVATE_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include <openssl/aes.h>
#include <openssl/bio.h>
#include <openssl/crypto.h>
#include <openssl/ec.h>
#include <openssl/err.h>
#include <openssl/evp.h>
#include <openssl/hmac.h>
#include <openssl/obj_mac.h>
#include <openssl/pem.h>
#include <openssl/rsa.h>
#include <openssl/sha.h>
#include <openssl/x509.h>
#include <openssl/x509v3.h>

#include <arpa/inet.h>

#include "monocypher.h"
#include "OGCoreQUIC.h"
#include "OGCoreQUICTLS.h"
#include "OGCoreTLSIdentity.h"

typedef uint8_t _BYTE;
typedef uint16_t _WORD;
typedef uint32_t _DWORD;
typedef uint64_t _QWORD;
typedef uint32_t _BOOL4;
#if OPENSSL_VERSION_NUMBER < 0x10100000L
typedef _STACK STACK;
#else
typedef OPENSSL_STACK STACK;
#endif

static inline bool is_mul_ok(uint32_t a, uint32_t b)
{
    return (uint64_t)a * b <= 0xFFFFFFFFu;
}

int ogquic_verify_certificate(int a1, X509 *a2);

static inline void ogquic_x509_free(void *certificate)
{
    X509_free((X509 *)certificate);
}

#define __PAIR64__(hi, lo) (((uint64_t)(uint32_t)(hi) << 32) | (uint32_t)(lo))
#define __SPAIR64__(hi, lo) ((int64_t)__PAIR64__(hi, lo))
#define __CFADD__(a, b) ((uint32_t)((uint32_t)(a) + (uint32_t)(b)) < (uint32_t)(a))
#define __memcpy_chk(dest, src, length, capacity) memcpy((dest), (src), (length))
#define __snprintf_chk(buffer, size, flag, object_size, ...) snprintf((buffer), (size), __VA_ARGS__)

typedef uint16_t og_aliased_u16 __attribute__((may_alias));
typedef uint32_t og_aliased_u32 __attribute__((may_alias));
typedef int32_t og_aliased_i32 __attribute__((may_alias));

#define LOBYTE(x) (*(uint8_t *)&(x))
#define BYTE1(x) (*(uint8_t *)((uint8_t *)&(x) + ((sizeof(x) > 1) ? 1 : 0)))
#define BYTE2(x) (*(uint8_t *)((uint8_t *)&(x) + ((sizeof(x) > 2) ? 2 : ((sizeof(x) > 1) ? 1 : 0))))
#define BYTE3(x) (*(uint8_t *)((uint8_t *)&(x) + ((sizeof(x) > 3) ? 3 : ((sizeof(x) > 2) ? 2 : ((sizeof(x) > 1) ? 1 : 0)))))
#define HIBYTE(x) (*(uint8_t *)((uint8_t *)&(x) + sizeof(x) - 1))
#define LOWORD(x) (*(og_aliased_u16 *)&(x))
#define LODWORD(x) (*(og_aliased_u32 *)&(x))
#define HIDWORD(x) (*(og_aliased_u32 *)((uint8_t *)&(x) + 4))
#define SHIDWORD(x) (*(og_aliased_i32 *)((uint8_t *)&(x) + 4))

#if OPENSSL_VERSION_NUMBER < 0x10100000L
#define EVP_MD_CTX_new EVP_MD_CTX_create
#define EVP_MD_CTX_free EVP_MD_CTX_destroy
#define OPENSSL_sk_new_null sk_new_null
#define OPENSSL_sk_push sk_push
#define OPENSSL_sk_pop_free sk_pop_free
#endif

static const uint8_t ogquic_initial_salt[20] = {
    0x38, 0x76, 0x2c, 0xf7, 0xf5, 0x59, 0x34, 0xb3, 0x4d, 0x17,
    0x9a, 0xe6, 0xa4, 0xc8, 0x0c, 0xad, 0xcc, 0xbb, 0x7f, 0x0a
};

static const uint8_t ogquic_zero32[32] = {0};
static const uint8_t ogquic_zero5[5] = {0};

static const uint8_t ogquic_initial_fixed_key[16] = {
    0xbe, 0x0c, 0x69, 0x0b, 0x9f, 0x66, 0x57, 0x5a,
    0x1d, 0x76, 0x6b, 0x54, 0xe3, 0x68, 0xc8, 0x4e
};

static const uint8_t ogquic_initial_fixed_iv[12] = {
    0x46, 0x15, 0x99, 0xd3, 0x5d, 0x63, 0x2b, 0xf2, 0x23, 0x98, 0x25, 0xbb
};

static const uint8_t ogquic_client_hello_prefix[6] = {
    0x01, 0x00, 0x00, 0x00, 0x03, 0x03
};

static const uint8_t ogquic_extension_supported_groups[10] = {
    0x00, 0x0a, 0x00, 0x06, 0x00, 0x04, 0x00, 0x1d, 0x00, 0x17
};

static const uint8_t ogquic_extension_signature_algorithms[22] = {
    0x00, 0x0d, 0x00, 0x12, 0x00, 0x10, 0x04, 0x03,
    0x08, 0x04, 0x04, 0x01, 0x05, 0x03, 0x08, 0x05,
    0x05, 0x01, 0x08, 0x06, 0x06, 0x01
};

static const uint8_t ogquic_extension_supported_versions[7] = {
    0x00, 0x2b, 0x00, 0x03, 0x02, 0x03, 0x04
};

static const uint8_t ogquic_hello_retry_random[32] = {
    0xcf, 0x21, 0xad, 0x74, 0xe5, 0x9a, 0x61, 0x11,
    0xbe, 0x1d, 0x8c, 0x02, 0x1e, 0x65, 0xb8, 0x91,
    0xc2, 0xa2, 0x11, 0x16, 0x7a, 0xbb, 0x8c, 0x5e,
    0x07, 0x9e, 0x09, 0xe2, 0xc8, 0xa8, 0x33, 0x9c
};

#endif
