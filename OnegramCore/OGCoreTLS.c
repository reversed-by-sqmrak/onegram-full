#include "OGCoreTLS.h"
#include "OGCoreTLSData.h"
#include "OGCoreSocket.h"
#include "OGCoreBrotli.h"
#include "VLESSMLKEM.h"
#include "monocypher.h"

#include <openssl/asn1.h>
#include <openssl/bio.h>
#include <openssl/crypto.h>
#include <openssl/ec.h>
#include <openssl/err.h>
#include <openssl/evp.h>
#include <openssl/hmac.h>
#include <openssl/obj_mac.h>
#include <openssl/pem.h>
#include <openssl/rsa.h>
#include <openssl/ecdh.h>
#include <openssl/rand.h>
#include <openssl/sha.h>
#include <openssl/x509.h>
#include <openssl/x509v3.h>
#include <openssl/x509_vfy.h>

#include <errno.h>
#include <pthread.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <sys/poll.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <time.h>
#include <unistd.h>
#include <zlib.h>

#define OG_TLS_MAX_RECORD 0x4800
#define OG_TLS_MAX_PLAINTEXT 0x4000
#define OG_TLS_HANDSHAKE_LIMIT 0x40000
#define OG_TLS_RECORD_BUFFER 0x4805
#define OG_TLS_RANDOM_PROFILE_DEFAULT 0


typedef struct {
    uint8_t *data;
    size_t len;
    size_t cap;
    int failed;
} OGTLSBuf;

static void og_buf_free(OGTLSBuf *buf)
{
    free(buf->data);
    buf->data = NULL;
    buf->len = 0;
    buf->cap = 0;
    buf->failed = 0;
}

static int og_buf_reserve(OGTLSBuf *buf, size_t extra)
{
    uint8_t *grown;
    size_t capacity;
    if (buf->failed) return 0;
    if (extra > 0x100000U - buf->len) {
        buf->failed = 1;
        return 0;
    }
    if (buf->len + extra <= buf->cap) return 1;
    capacity = buf->cap ? buf->cap : 512U;
    while (capacity < buf->len + extra) {
        if (capacity > 0x80000U) {
            capacity = 0x100000U;
            break;
        }
        capacity *= 2U;
    }
    grown = (uint8_t *)realloc(buf->data, capacity);
    if (grown == NULL) {
        buf->failed = 1;
        return 0;
    }
    buf->data = grown;
    buf->cap = capacity;
    return 1;
}

static void og_buf_bytes(OGTLSBuf *buf, const void *bytes, size_t length)
{
    if (length == 0) return;
    if (!og_buf_reserve(buf, length)) return;
    memcpy(buf->data + buf->len, bytes, length);
    buf->len += length;
}

static void og_buf_u8(OGTLSBuf *buf, uint8_t value)
{
    if (!og_buf_reserve(buf, 1)) return;
    buf->data[buf->len++] = value;
}

static void og_buf_u16(OGTLSBuf *buf, uint16_t value)
{
    if (!og_buf_reserve(buf, 2)) return;
    buf->data[buf->len++] = (uint8_t)(value >> 8);
    buf->data[buf->len++] = (uint8_t)value;
}

static void og_buf_u24(OGTLSBuf *buf, uint32_t value)
{
    if (!og_buf_reserve(buf, 3)) return;
    buf->data[buf->len++] = (uint8_t)(value >> 16);
    buf->data[buf->len++] = (uint8_t)(value >> 8);
    buf->data[buf->len++] = (uint8_t)value;
}

static uint16_t og_read_u16(const uint8_t *bytes)
{
    return (uint16_t)(((uint16_t)bytes[0] << 8) | bytes[1]);
}

static uint32_t og_read_u24(const uint8_t *bytes)
{
    return ((uint32_t)bytes[0] << 16) | ((uint32_t)bytes[1] << 8) | bytes[2];
}

static const OGCoreTLSCipherInfo *og_tls_cipher_info(unsigned int id)
{
    size_t i;
    for (i = 0; i < sizeof(kOGCoreTLSCiphers) / sizeof(kOGCoreTLSCiphers[0]); i++) {
        if (kOGCoreTLSCiphers[i].id == (uint16_t)id) return &kOGCoreTLSCiphers[i];
    }
    return NULL;
}

static size_t og_tls_aead_hash_length(const OGCoreTLSCipherInfo *cipher)
{
    return cipher->sha384 ? 48U : 32U;
}

static const EVP_MD *og_tls_hash_md(const OGCoreTLSCipherInfo *cipher)
{
    return cipher->sha384 ? EVP_sha384() : EVP_sha256();
}

static int og_tls_random_u32(uint32_t *value)
{
    unsigned char bytes[4];
    if (RAND_bytes(bytes, 4) != 1) return 0;
    *value = ((uint32_t)bytes[0] << 24) | ((uint32_t)bytes[1] << 16) |
             ((uint32_t)bytes[2] << 8) | bytes[3];
    return 1;
}

static uint32_t og_tls_random_below(uint32_t upper)
{
    uint32_t value = 0;
    if (upper <= 1) return 0;
    if (!og_tls_random_u32(&value)) return 0;
    return value % upper;
}

static void og_shuffle_u16(uint16_t *items, size_t count)
{
    size_t i;
    for (i = count; i > 1; i--) {
        size_t j = (size_t)og_tls_random_below((uint32_t)i);
        uint16_t swap = items[i - 1];
        items[i - 1] = items[j];
        items[j] = swap;
    }
}

static void og_shuffle_u8(uint8_t *items, size_t count)
{
    size_t i;
    for (i = count; i > 1; i--) {
        size_t j = (size_t)og_tls_random_below((uint32_t)i);
        uint8_t swap = items[i - 1];
        items[i - 1] = items[j];
        items[j] = swap;
    }
}

static int og_random_profile_value;
static pthread_once_t og_random_profile_once = PTHREAD_ONCE_INIT;

static void og_choose_random_profile(void)
{
    uint32_t value = 0;
    if (!og_tls_random_u32(&value)) {
        og_random_profile_value = OG_TLS_RANDOM_PROFILE_DEFAULT;
        return;
    }
    og_random_profile_value = kOGCoreTLSRandomProfileChoices[value % 6U];
}

int OGCoreTLSProfileNamed(const char *name)
{
    if (name == NULL || *name == 0) return OGCoreTLSProfileChrome;
    if (strcasecmp(name, "chrome") == 0) return OGCoreTLSProfileChrome;
    if (strcasecmp(name, "firefox") == 0) return OGCoreTLSProfileFirefox;
    if (strcasecmp(name, "safari") == 0) return OGCoreTLSProfileSafari;
    if (strcasecmp(name, "ios") == 0) return OGCoreTLSProfileIOS;
    if (strcasecmp(name, "android") == 0) return OGCoreTLSProfileAndroid;
    if (strcasecmp(name, "edge") == 0) return OGCoreTLSProfileEdge;
    if (strcasecmp(name, "360") == 0) return OGCoreTLSProfile360;
    if (strcasecmp(name, "qq") == 0) return OGCoreTLSProfileQQ;
    if (strcasecmp(name, "randomized") == 0) return OGCoreTLSProfileRandomized;
    if (strcasecmp(name, "randomizednoalpn") == 0) return OGCoreTLSProfileRandomized;
    if (strcasecmp(name, "random") == 0) {
        pthread_once(&og_random_profile_once, og_choose_random_profile);
        return og_random_profile_value;
    }
    return OGCoreTLSProfileChrome;
}

int OGCoreTLSProfileModern(int profile)
{
    return profile != OGCoreTLSProfileAndroid && profile != OGCoreTLSProfile360;
}

const char *OGCoreTLSCipherName(int cipher)
{
    size_t i;
    for (i = 0; i < sizeof(kOGCoreTLSCiphers) / sizeof(kOGCoreTLSCiphers[0]); i++) {
        if (kOGCoreTLSCiphers[i].id == (uint16_t)cipher) return kOGCoreTLSCiphers[i].name;
    }
    return "unknown";
}

const char *OGCoreTLSVersionName(int version)
{
    if (version == 772) return "TLSv1.3";
    if (version == 771) return "TLSv1.2";
    return "unknown";
}

void *OGCoreTLSTrustCreate(const char *const *certificates, int count)
{
    X509_STORE *store;
    X509_STORE **handle;
    int i;

    handle = (X509_STORE **)calloc(1, sizeof(X509_STORE *));
    if (handle == NULL) return NULL;
    store = X509_STORE_new();
    *handle = store;
    if (store == NULL) {
        free(handle);
        return NULL;
    }
    if (certificates != NULL && count > 0) {
        for (i = 0; i < count; i++) {
            BIO *bio;
            X509 *certificate;
            if (certificates[i] == NULL) continue;
            bio = BIO_new_mem_buf((void *)certificates[i], -1);
            if (bio == NULL) continue;
            while ((certificate = PEM_read_bio_X509(bio, NULL, NULL, NULL)) != NULL) {
                X509_STORE_add_cert(store, certificate);
                X509_free(certificate);
            }
            BIO_free(bio);
        }
    }
    ERR_clear_error();
    return handle;
}

static void og_copy_profile_plan(OGCoreTLSHelloPlan *plan, const OGTLSProfile *profile,
                                 unsigned int index)
{
    if (profile->cipherCount <= 40) {
        memcpy(plan->ciphers, profile->ciphers, profile->cipherCount * sizeof(uint16_t));
        plan->cipherCount = profile->cipherCount;
    }
    if (profile->extensionCount <= 40) {
        memcpy(plan->extensions, profile->extensions, profile->extensionCount);
        plan->extensionCount = profile->extensionCount;
    }
    if (profile->groupCount <= 40) {
        memcpy(plan->groups, profile->groups, profile->groupCount * sizeof(uint16_t));
        plan->groupCount = profile->groupCount;
    }
    if (profile->signatureAlgorithmCount <= 40) {
        memcpy(plan->signatureAlgorithms, profile->signatureAlgorithms,
               profile->signatureAlgorithmCount * sizeof(uint16_t));
        plan->signatureAlgorithmCount = profile->signatureAlgorithmCount;
    }
    if ((index | 2U) != 6U) {
        if (profile->shareCount <= 4) {
            memcpy(plan->shares, profile->shares, profile->shareCount * sizeof(uint16_t));
            plan->shareCount = profile->shareCount;
        }
        if (profile->versionCount <= 6) {
            memcpy(plan->supportedVersions, profile->versions,
                   profile->versionCount * sizeof(uint16_t));
            plan->supportedVersionCount = profile->versionCount;
        }
    }
    if (((0x58U >> index) & 1U) == 0U && profile->compressionCount <= 4) {
        memcpy(plan->certificateCompressionAlgorithms, profile->compressions,
               profile->compressionCount * sizeof(uint16_t));
        plan->certificateCompressionCount = profile->compressionCount;
    }
    plan->greaseExtension = profile->greaseExtension;
}

static void og_shuffle_chrome_extensions(OGCoreTLSHelloPlan *plan)
{
    uint32_t count = plan->extensionCount;
    uint32_t start = 0;
    uint32_t end = count;
    uint32_t i;

    while (start < end && plan->extensions[start] == 1) start++;
    if (start >= end) return;
    while (end > start && (plan->extensions[end - 1] == 2 ||
                           plan->extensions[end - 1] == 20)) {
        end--;
    }
    if (end <= start) return;
    for (i = end; i > start + 1; i--) {
        uint32_t j = start + og_tls_random_below(i - start);
        uint8_t swap = plan->extensions[i - 1];
        plan->extensions[i - 1] = plan->extensions[j];
        plan->extensions[j] = swap;
    }
}

static void og_build_randomized_plan(OGCoreTLSHelloPlan *plan)
{
    uint16_t pool[12];
    uint16_t group_pool[3];
    uint32_t value;
    size_t i;
    size_t add;
    uint32_t group_copy;
    size_t extra_index;

    memcpy(plan->ciphers, kOGCoreTLSRandomBaseCiphers, sizeof(kOGCoreTLSRandomBaseCiphers));
    value = og_tls_random_below(3);
    { uint16_t swap = plan->ciphers[0]; plan->ciphers[0] = plan->ciphers[value]; plan->ciphers[value] = swap; }
    value = og_tls_random_below(2);
    { uint16_t swap = plan->ciphers[1]; plan->ciphers[1] = plan->ciphers[value]; plan->ciphers[value] = swap; }
    plan->cipherCount = 3;
    plan->ciphers[3] = 0xc02b;
    plan->ciphers[4] = 0xc02f;
    plan->cipherCount = 5;

    memcpy(pool, kOGCoreTLSRandomCiphers, sizeof(pool));
    og_shuffle_u16(pool, 12);
    add = (size_t)og_tls_random_below(11) + 2;
    memcpy(&plan->ciphers[5], pool, add * sizeof(uint16_t));
    plan->cipherCount = (uint32_t)(5 + add);
    for (i = plan->cipherCount; i > 3; i--) {
        size_t j = 3 + (size_t)og_tls_random_below((uint32_t)(i - 3));
        uint16_t swap = plan->ciphers[i - 1];
        plan->ciphers[i - 1] = plan->ciphers[j];
        plan->ciphers[j] = swap;
    }

    plan->groups[0] = 0x001d;
    memcpy(group_pool, kOGCoreTLSRandomGroups, sizeof(group_pool));
    value = og_tls_random_below(3);
    { uint16_t swap = group_pool[1]; group_pool[1] = group_pool[value]; group_pool[value] = swap; }
    value = og_tls_random_below(2);
    { uint16_t swap = group_pool[1]; group_pool[1] = group_pool[value]; group_pool[value] = swap; }
    group_copy = og_tls_random_below(3);
    memcpy(&plan->groups[1], group_pool, (group_copy + 1) * sizeof(uint16_t));
    plan->groupCount = group_copy + 2;

    memcpy(plan->signatureAlgorithms, kOGCoreTLSRandomSignatureAlgorithms,
           sizeof(kOGCoreTLSRandomSignatureAlgorithms));
    value = og_tls_random_below(3);
    plan->signatureAlgorithmCount = value + 8;
    for (i = plan->signatureAlgorithmCount - 1; i > 1; i--) {
        size_t j = 1 + (size_t)og_tls_random_below((uint32_t)i);
        uint16_t swap = plan->signatureAlgorithms[i];
        plan->signatureAlgorithms[i] = plan->signatureAlgorithms[j];
        plan->signatureAlgorithms[j] = swap;
    }

    plan->shares[0] = 0x001d;
    plan->shareCount = 1;
    plan->supportedVersions[0] = 0x0304;
    plan->supportedVersions[1] = 0x0303;
    plan->supportedVersionCount = 2;
    memcpy(plan->extensions, kOGCoreTLSRandomExtensions, sizeof(kOGCoreTLSRandomExtensions));
    plan->extensionCount = sizeof(kOGCoreTLSRandomExtensions);

    {
        static const uint8_t extras[4] = { 7, 8, 10, 12 };
        for (extra_index = 0; extra_index < 4; extra_index++) {
            value = 0;
            if (og_tls_random_u32(&value) && (value & 1U) != 0 &&
                plan->extensionCount < 40) {
                plan->extensions[plan->extensionCount++] = extras[extra_index];
            }
        }
    }
    og_shuffle_u8(plan->extensions, plan->extensionCount);
    value = 0;
    if (og_tls_random_u32(&value) && (value & 1U) != 0 && plan->extensionCount < 40) {
        plan->extensions[plan->extensionCount++] = 20;
    }
    plan->alpnOffered = 1;
}

int OGCoreTLSHelloPlanCreate(OGCoreTLSHelloPlan *plan_pointer, unsigned int profile)
{
    OGCoreTLSHelloPlan *plan = plan_pointer;
    unsigned char grease[6];
    uint16_t grease_values[6];
    size_t i;

    if (plan == NULL) return 0;
    memset(plan, 0, sizeof(*plan));
    if (profile > 8) profile = 0;
    plan->profile = (int)profile;
    if (RAND_bytes(plan->random, (int)sizeof(plan->random)) != 1) return 0;
    if (RAND_bytes(plan->sessionId, (int)sizeof(plan->sessionId)) != 1) return 0;
    if (RAND_bytes(grease, (int)sizeof(grease)) != 1) return 0;
    for (i = 0; i < 6; i++) {
        uint16_t nibble = (uint16_t)((grease[i] & 0xF0U) | 0x0AU);
        grease_values[i] = (uint16_t)(nibble | (nibble << 8));
    }
    plan->greaseCipher = grease_values[0];
    plan->greaseGroup = grease_values[1];
    plan->greaseExtension1 = grease_values[2];
    plan->greaseExtension2 = grease_values[3];
    plan->greaseVersion = grease_values[4];
    plan->greaseSignatureAlgorithm = grease_values[5];
    if (grease_values[2] == grease_values[3]) {
        plan->greaseExtension2 = (uint16_t)(grease_values[2] ^ 0x1010U);
    }

    if (profile == OGCoreTLSProfileRandomized) {
        og_build_randomized_plan(plan);
    } else {
        const OGTLSProfile *source = &kOGCoreTLSProfiles[profile];
        og_copy_profile_plan(plan, source, profile);
        if (profile == OGCoreTLSProfileChrome) {
            og_shuffle_chrome_extensions(plan);
        }
        if (profile <= OGCoreTLSProfileFirefox) {
            uint32_t config_index = 0;
            uint32_t length_index = 0;
            if (profile == OGCoreTLSProfileFirefox && source->echConfigCount > 0) {
                config_index = og_tls_random_below(source->echConfigCount);
            }
            if (profile == OGCoreTLSProfileChrome && source->echPayloadCount > 0) {
                length_index = og_tls_random_below(source->echPayloadCount);
            }
            plan->echConfigId = source->echConfigIds[2 * config_index];
            plan->echPayloadLength = source->echPayloadLengths[length_index];
            if (plan->echPayloadLength > sizeof(plan->echPayload)) return 0;
            if (RAND_bytes(&plan->echOuter, 1) != 1) return 0;
            if (RAND_bytes(plan->echPublicName, (int)sizeof(plan->echPublicName)) != 1) return 0;
            if (plan->echPayloadLength > 0 &&
                RAND_bytes(plan->echPayload, (int)plan->echPayloadLength) != 1) return 0;
        }
    }

    for (i = 0; i < plan->extensionCount; i++) {
        if (plan->extensions[i] == 9) plan->alpnOffered = 1;
    }
    plan->sessionIdLength = plan->supportedVersionCount != 0 ? 32 : 0;
    return 1;
}

int OGCoreTLSHelloPlanOffersCipher(const OGCoreTLSHelloPlan *plan, unsigned int cipher)
{
    uint32_t i;
    if (plan == NULL) return 0;
    if (cipher == 0x0a0a) return 0;
    for (i = 0; i < plan->cipherCount && i < 40; i++) {
        if (plan->ciphers[i] == (uint16_t)cipher) return 1;
    }
    return 0;
}

int OGCoreTLSHelloPlanOffersGroup(const OGCoreTLSHelloPlan *plan, unsigned int group)
{
    uint32_t i;
    if (plan == NULL) return 0;
    if (group == 0x0a0a) return 0;
    for (i = 0; i < plan->groupCount && i < 40; i++) {
        if (plan->groups[i] == (uint16_t)group) return 1;
    }
    return 0;
}

int OGCoreTLSHelloPlanOffersShare(const OGCoreTLSHelloPlan *plan, unsigned int group)
{
    uint32_t i;
    if (plan == NULL) return 0;
    if (group == 0x0a0a) return 0;
    for (i = 0; i < plan->shareCount && i < 4; i++) {
        if (plan->shares[i] == (uint16_t)group) return 1;
    }
    return 0;
}

int OGCoreTLSHelloPlanOffersModern(const OGCoreTLSHelloPlan *plan)
{
    uint32_t i;
    if (plan == NULL) return 0;
    for (i = 0; i < plan->supportedVersionCount && i < 6; i++) {
        if (plan->supportedVersions[i] == 0x0304) return 1;
    }
    return 0;
}

int OGCoreTLSHelloPlanOffersExtension(const OGCoreTLSHelloPlan *plan,
                                      unsigned int extension)
{
    uint32_t i;
    if (plan == NULL) return 0;
    for (i = 0; i < plan->extensionCount && i < 40; i++) {
        unsigned int kind = plan->extensions[i];
        unsigned int offered = 0;
        if (kind == 1 || kind == 2) continue;
        switch (kind) {
            case 3: offered = 0; break;
            case 4: offered = 23; break;
            case 5: offered = 0xff01; break;
            case 6: offered = 10; break;
            case 7: offered = 11; break;
            case 8: offered = 35; break;
            case 9: offered = 16; break;
            case 10: offered = 5; break;
            case 11: offered = 13; break;
            case 12: offered = 18; break;
            case 13: offered = 51; break;
            case 14: offered = 45; break;
            case 15: offered = 43; break;
            case 16: offered = 27; break;
            case 17: offered = plan->greaseExtension; break;
            case 18: offered = 0xca34; break;
            case 19: offered = 0xfe0d; break;
            case 20: offered = 21; break;
            case 21: offered = 34; break;
            case 22: offered = 28; break;
            case 23: offered = 13172; break;
            default: offered = 30031; break;
        }
        if (offered == extension) return 1;
    }
    return 0;
}

static int og_tls_plan_offers_signature_algorithm(const OGCoreTLSHelloPlan *plan,
                                                  uint16_t scheme)
{
    uint32_t i;
    for (i = 0; i < plan->signatureAlgorithmCount && i < 40; i++) {
        if (plan->signatureAlgorithms[i] == scheme) return 1;
    }
    return 0;
}

static int og_is_ip_address(const char *host)
{
    const unsigned char *cursor;
    if (host == NULL || *host == 0) return 1;
    if (strchr(host, ':') != NULL) return 1;
    cursor = (const unsigned char *)host;
    while (*cursor != 0) {
        if ((*cursor < '0' || *cursor > '9') && *cursor != '.') return 0;
        cursor++;
    }
    return 1;
}

static int og_append_extension(OGTLSBuf *ext, uint16_t type, const OGTLSBuf *body)
{
    if (ext->failed || body->failed || body->len > 0xffffU) return 0;
    og_buf_u16(ext, type);
    og_buf_u16(ext, (uint16_t)body->len);
    og_buf_bytes(ext, body->data, body->len);
    return !ext->failed;
}

static int og_append_extension_case(OGTLSBuf *ext, const OGCoreTLSHelloPlan *plan,
                                    const OGCoreTLSHelloBuildConfig *config,
                                    unsigned int kind, size_t body_prefix_length)
{
    OGTLSBuf body = { NULL, 0, 0, 0 };
    uint32_t i;
    int result = 1;

    switch (kind) {
        case 1:
            result = og_append_extension(ext, plan->greaseExtension1, &body);
            break;
        case 2: {
            uint8_t zero = 0;
            og_buf_u8(&body, zero);
            result = og_append_extension(ext, plan->greaseExtension2, &body);
            break;
        }
        case 3: {
            size_t name_length;
            if (og_is_ip_address(config->sni)) break;
            name_length = strlen(config->sni);
            og_buf_u16(&body, (uint16_t)(name_length + 3));
            og_buf_u8(&body, 0);
            og_buf_u16(&body, (uint16_t)name_length);
            og_buf_bytes(&body, config->sni, name_length);
            result = og_append_extension(ext, 0, &body);
            break;
        }
        case 4:
            result = og_append_extension(ext, 23, &body);
            break;
        case 5: {
            uint8_t value = 0;
            og_buf_u8(&body, value);
            result = og_append_extension(ext, 0xff01, &body);
            break;
        }
        case 6: {
            uint32_t count = plan->groupCount > 40 ? 40 : plan->groupCount;
            og_buf_u16(&body, (uint16_t)(count * 2));
            for (i = 0; i < count; i++) {
                uint16_t value = plan->groups[i];
                if (value == 0x0a0a) value = plan->greaseGroup;
                og_buf_u16(&body, value);
            }
            result = og_append_extension(ext, 10, &body);
            break;
        }
        case 7: {
            uint8_t values[2] = { 1, 0 };
            og_buf_bytes(&body, values, sizeof(values));
            result = og_append_extension(ext, 11, &body);
            break;
        }
        case 8:
            result = og_append_extension(ext, 35, &body);
            break;
        case 9: {
            uint32_t count = config->alpnCount > 8 ? 8 : config->alpnCount;
            uint32_t total = 0;
            for (i = 0; i < count; i++) {
                size_t length;
                if (config->alpn == NULL || config->alpn[i] == NULL) { result = 0; break; }
                length = strlen(config->alpn[i]);
                if (length == 0 || length > 255) { result = 0; break; }
                total += (uint32_t)length + 1;
            }
            if (result) {
                og_buf_u16(&body, (uint16_t)total);
                for (i = 0; i < count; i++) {
                    size_t length = strlen(config->alpn[i]);
                    og_buf_u8(&body, (uint8_t)length);
                    og_buf_bytes(&body, config->alpn[i], length);
                }
                result = og_append_extension(ext, 16, &body);
            }
            break;
        }
        case 10: {
            uint8_t values[5] = { 1, 0, 0, 0, 0 };
            og_buf_bytes(&body, values, sizeof(values));
            result = og_append_extension(ext, 5, &body);
            break;
        }
        case 11: {
            uint32_t count = plan->signatureAlgorithmCount > 40 ? 40 :
                             plan->signatureAlgorithmCount;
            og_buf_u16(&body, (uint16_t)(count * 2));
            for (i = 0; i < count; i++) {
                uint16_t value = plan->signatureAlgorithms[i];
                if (value == 0x0a0a) value = plan->greaseSignatureAlgorithm;
                og_buf_u16(&body, value);
            }
            result = og_append_extension(ext, 13, &body);
            break;
        }
        case 12:
            result = og_append_extension(ext, 18, &body);
            break;
        case 13: {
            if (config->overrideGroup != 0) {
                uint32_t key_length = config->overridePublicKeyLength;
                if (key_length > 0xffffU - 4U) { result = 0; break; }
                og_buf_u16(&body, (uint16_t)(key_length + 4U));
                og_buf_u16(&body, config->overrideGroup);
                og_buf_u16(&body, (uint16_t)key_length);
                og_buf_bytes(&body, config->overridePublicKey, key_length);
            } else {
                OGTLSBuf entries = { NULL, 0, 0, 0 };
                uint32_t count = plan->shareCount > 4 ? 4 : plan->shareCount;
                for (i = 0; i < count; i++) {
                    uint16_t group = plan->shares[i];
                    uint16_t share_length = 0;
                    const uint8_t *share_data = NULL;
                    uint8_t zero = 0;
                    uint8_t hybrid[1216];
                    if (group == 0x0a0a) {
                        group = plan->greaseGroup;
                        share_data = &zero;
                        share_length = 1;
                    } else if (group == 0x001d) {
                        group = 0x001d;
                        share_data = config->x25519PublicKey;
                        share_length = 32;
                    } else if (group == 0x11ec) {
                        if (config->mlkemPublicKey == NULL || config->x25519PublicKey == NULL) continue;
                        group = 0x11ec;
                        memcpy(hybrid, config->mlkemPublicKey, VL_MLKEM_PUBLIC_BYTES);
                        memcpy(hybrid + VL_MLKEM_PUBLIC_BYTES, config->x25519PublicKey, 32);
                        share_data = hybrid;
                        share_length = (uint16_t)(VL_MLKEM_PUBLIC_BYTES + 32);
                    } else if (group == 0x0017) {
                        group = 0x0017;
                        share_data = config->ecPublicKey;
                        share_length = 65;
                    } else {
                        continue;
                    }
                    if (share_data == NULL) continue;
                    og_buf_u16(&entries, group);
                    og_buf_u16(&entries, share_length);
                    og_buf_bytes(&entries, share_data, share_length);
                    if (entries.len > 0xffffU - 2U) { entries.failed = 1; break; }
                }
                if (!entries.failed && entries.len <= 0xffffU - 2U) {
                    og_buf_u16(&body, (uint16_t)entries.len);
                    og_buf_bytes(&body, entries.data, entries.len);
                } else {
                    body.failed = 1;
                }
                og_buf_free(&entries);
            }
            if (!body.failed) result = og_append_extension(ext, 51, &body);
            else result = 0;
            break;
        }
        case 14: {
            uint8_t values[2] = { 1, 1 };
            og_buf_bytes(&body, values, sizeof(values));
            result = og_append_extension(ext, 45, &body);
            break;
        }
        case 15: {
            uint32_t count = plan->supportedVersionCount > 6 ? 6 :
                             plan->supportedVersionCount;
            og_buf_u8(&body, (uint8_t)(count * 2));
            for (i = 0; i < count; i++) {
                uint16_t value = plan->supportedVersions[i];
                if (value == 0x0a0a) value = plan->greaseVersion;
                og_buf_u16(&body, value);
            }
            result = og_append_extension(ext, 43, &body);
            break;
        }
        case 16: {
            uint32_t count = plan->certificateCompressionCount > 4 ? 4 :
                             plan->certificateCompressionCount;
            og_buf_u8(&body, (uint8_t)(count * 2));
            for (i = 0; i < count; i++) {
                uint16_t value = plan->certificateCompressionAlgorithms[i];
                if (value == 0x0a0a) value = 0;
                og_buf_u16(&body, value);
            }
            result = og_append_extension(ext, 27, &body);
            break;
        }
        case 17: {
            uint8_t values[3] = { 2, 0x68, 0x32 };
            og_buf_bytes(&body, values, sizeof(values));
            result = og_append_extension(ext, plan->greaseExtension, &body);
            break;
        }
        case 18:
            og_buf_bytes(&body, kOGCoreTLSDelegatedCredentialExtension,
                         sizeof(kOGCoreTLSDelegatedCredentialExtension));
            result = og_append_extension(ext, 0xca34, &body);
            break;
        case 19: {
            uint32_t payload_length = plan->echPayloadLength;
            if (payload_length > sizeof(plan->echPayload)) { result = 0; break; }
            og_buf_u8(&body, 0);
            og_buf_u16(&body, 1);
            og_buf_u16(&body, plan->echConfigId);
            og_buf_u8(&body, plan->echOuter);
            og_buf_u16(&body, 32);
            og_buf_bytes(&body, plan->echPublicName, sizeof(plan->echPublicName));
            og_buf_u16(&body, (uint16_t)payload_length);
            og_buf_bytes(&body, plan->echPayload, payload_length);
            result = og_append_extension(ext, 0xfe0d, &body);
            break;
        }
        case 20: {
            size_t current = 4 + body_prefix_length + 2 + ext->len;
            if (current >= 256 && current <= 511) {
                size_t pad = current <= 508 ? 508 - current : 1;
                size_t j;
                for (j = 0; j < pad; j++) og_buf_u8(&body, 0);
                result = og_append_extension(ext, 21, &body);
            }
            break;
        }
        case 21: {
            og_buf_u16(&body, 8);
            og_buf_u16(&body, 0x0403);
            og_buf_u16(&body, 0x0503);
            og_buf_u16(&body, 0x0603);
            og_buf_u16(&body, 0x0203);
            result = og_append_extension(ext, 34, &body);
            break;
        }
        case 22:
            og_buf_u16(&body, 0x4001);
            result = og_append_extension(ext, 28, &body);
            break;
        case 23:
            result = og_append_extension(ext, 13172, &body);
            break;
        default:
            result = og_append_extension(ext, 30031, &body);
            break;
    }
    og_buf_free(&body);
    return result && !ext->failed;
}

unsigned char *OGCoreTLSHelloBuild(const OGCoreTLSHelloPlan *plan,
                                   const OGCoreTLSHelloBuildConfig *config,
                                   unsigned int *length, int *sessionIdOffset)
{
    OGTLSBuf prefix = { NULL, 0, 0, 0 };
    OGTLSBuf ext = { NULL, 0, 0, 0 };
    OGTLSBuf body = { NULL, 0, 0, 0 };
    OGTLSBuf message = { NULL, 0, 0, 0 };
    uint32_t i;
    uint32_t alpn_count;
    uint32_t session_length;
    int inserted = 0;
    int ok = 0;

    if (plan == NULL || config == NULL || length == NULL || sessionIdOffset == NULL) return NULL;
    if (plan->cipherCount > 40 || plan->extensionCount > 40 || plan->groupCount > 40 ||
        plan->signatureAlgorithmCount > 40 || plan->shareCount > 4 ||
        plan->supportedVersionCount > 6 || plan->certificateCompressionCount > 4) return NULL;
    if (config->clientCertificateLength > 0x1000) return NULL;
    if (config->cookieLength > 0xffffU) return NULL;
    if (config->cookieLength != 0 && config->cookie == NULL) return NULL;
    if (config->sni != NULL && strlen(config->sni) > 0xfd) return NULL;
    alpn_count = config->alpnCount > 8 ? 8 : config->alpnCount;
    if (alpn_count > 0 && config->alpn == NULL) return NULL;
    for (i = 0; i < alpn_count; i++) {
        size_t name_length;
        if (config->alpn[i] == NULL) return NULL;
        name_length = strlen(config->alpn[i]);
        if (name_length == 0 || name_length > 255) return NULL;
    }
    session_length = plan->sessionIdLength;
    if (session_length > sizeof(plan->sessionId)) return NULL;

    og_buf_u16(&prefix, 0x0303);
    og_buf_bytes(&prefix, plan->random, sizeof(plan->random));
    og_buf_u8(&prefix, (uint8_t)session_length);
    og_buf_bytes(&prefix, plan->sessionId, session_length);
    og_buf_u16(&prefix, (uint16_t)(plan->cipherCount * 2));
    for (i = 0; i < plan->cipherCount; i++) {
        uint16_t value = plan->ciphers[i];
        if (value == 0x0a0a) value = plan->greaseCipher;
        og_buf_u16(&prefix, value);
    }
    og_buf_u8(&prefix, 1);
    og_buf_u8(&prefix, 0);

    for (i = 0; i < plan->extensionCount; i++) {
        unsigned int kind = plan->extensions[i];
        if ((kind == 20 || kind == 2) && !inserted && plan->alpnOffered == 0 &&
            config->alpnCount != 0) {
            if (!og_append_extension_case(&ext, plan, config, 9, prefix.len)) goto done;
            inserted = 1;
        }
        if (!og_append_extension_case(&ext, plan, config, kind, prefix.len)) goto done;
        if (kind == 15 && config->clientCertificateLength != 0) {
            OGTLSBuf client = { NULL, 0, 0, 0 };
            og_buf_u16(&client, (uint16_t)config->clientCertificateLength);
            og_buf_bytes(&client, config->clientCertificate, config->clientCertificateLength);
            if (!og_append_extension(&ext, 0x2c00, &client)) {
                og_buf_free(&client);
                goto done;
            }
            og_buf_free(&client);
        }
    }
    if (!inserted && plan->alpnOffered == 0 && config->alpnCount != 0) {
        if (!og_append_extension_case(&ext, plan, config, 9, prefix.len)) goto done;
    }
    if (config->cookie != NULL && config->cookieLength != 0) {
        OGTLSBuf cookie = { NULL, 0, 0, 0 };
        og_buf_u16(&cookie, (uint16_t)config->cookieLength);
        og_buf_bytes(&cookie, config->cookie, config->cookieLength);
        if (!og_append_extension(&ext, 44, &cookie)) {
            og_buf_free(&cookie);
            goto done;
        }
        og_buf_free(&cookie);
    }
    if (prefix.failed || ext.failed || ext.len > 0xffffU) goto done;

    og_buf_bytes(&body, prefix.data, prefix.len);
    og_buf_u16(&body, (uint16_t)ext.len);
    og_buf_bytes(&body, ext.data, ext.len);
    if (body.failed || body.len > 0xffffffU) goto done;

    og_buf_u8(&message, 1);
    og_buf_u24(&message, (uint32_t)body.len);
    og_buf_bytes(&message, body.data, body.len);
    if (message.failed) goto done;

    *length = (unsigned int)message.len;
    *sessionIdOffset = 39;
    ok = 1;

done:
    og_buf_free(&prefix);
    og_buf_free(&ext);
    og_buf_free(&body);
    if (!ok) {
        og_buf_free(&message);
        return NULL;
    }
    return message.data;
}


typedef struct {
    int active;
    const OGCoreTLSCipherInfo *cipher;
    uint8_t key[32];
    uint8_t iv[16];
    uint8_t secret[48];
    uint8_t macKey[48];
    size_t macKeyLength;
    uint64_t sequence;
    int tls12;
    EVP_CIPHER_CTX *evp;
} OGTLSRecordCrypto;

struct OGCoreTLS {
    int fd;
    uint16_t version;
    const OGCoreTLSCipherInfo *cipher;
    int failed;
    int eof;
    int peerAlert;
    int alertSeen;
    int detached;
    int handshakeComplete;
    uint64_t deadlineMs;
    pthread_mutex_t lock;
    OGTLSRecordCrypto recv;
    OGTLSRecordCrypto send;
    uint8_t *raw;
    size_t rawLength;
    size_t rawCapacity;
    size_t rawOffset;
    uint8_t *plain;
    size_t plainLength;
    size_t plainCapacity;
    size_t plainOffset;
    uint8_t *hs;
    size_t hsLength;
    size_t hsCapacity;
    size_t hsOffset;
    uint8_t record[OG_TLS_RECORD_BUFFER];
    uint8_t authKey[32];
    int reality;
    uint8_t clientRandom[32];
    uint8_t sessionId[32];
    size_t sessionIdLength;
};

static int og_tls_now_milliseconds(uint64_t *value)
{
    struct timeval time_value;
    if (gettimeofday(&time_value, NULL) != 0) return 0;
    *value = (uint64_t)time_value.tv_sec * 1000ULL +
             (uint64_t)time_value.tv_usec / 1000ULL;
    return 1;
}

static void og_tls_crypto_clear(OGTLSRecordCrypto *crypto)
{
    if (crypto->evp != NULL) {
        EVP_CIPHER_CTX_free(crypto->evp);
        crypto->evp = NULL;
    }
    OPENSSL_cleanse(crypto, sizeof(*crypto));
}

static int og_tls_hmac(const EVP_MD *digest, const uint8_t *key, size_t keyLength,
                       const uint8_t *data, size_t dataLength, uint8_t *output,
                       size_t *outputLength)
{
    unsigned int length = 0;
    if (HMAC(digest, key, (int)keyLength, data, dataLength, output, &length) == NULL) {
        return 0;
    }
    if (outputLength != NULL) *outputLength = length;
    return 1;
}

static int og_tls_hkdf_extract(const OGCoreTLSCipherInfo *cipher,
                               const uint8_t *salt, size_t saltLength,
                               const uint8_t *input, size_t inputLength,
                               uint8_t *output)
{
    uint8_t scratch[48];
    size_t hashLength = og_tls_aead_hash_length(cipher);
    if (salt == NULL || saltLength == 0) {
        memset(scratch, 0, sizeof(scratch));
        salt = scratch;
        saltLength = hashLength;
    }
    if (!og_tls_hmac(og_tls_hash_md(cipher), salt, saltLength, input, inputLength,
                     output, NULL)) return 0;
    OPENSSL_cleanse(scratch, sizeof(scratch));
    return 1;
}

static int og_tls_hkdf_expand_label(const OGCoreTLSCipherInfo *cipher,
                                    const uint8_t *secret, const char *label,
                                    const uint8_t *context, size_t contextLength,
                                    uint8_t *output, size_t outputLength)
{
    uint8_t info[288];
    uint8_t block[48];
    uint8_t input[48 + sizeof(info) + 1];
    const EVP_MD *digest;
    size_t hashLength = og_tls_aead_hash_length(cipher);
    size_t labelLength = strlen(label);
    size_t infoLength = 0;
    size_t previousLength = 0;
    size_t written = 0;
    uint8_t counter = 1;
    int ok = 0;

    if (labelLength > 249 || contextLength > 255 || outputLength > 255 * hashLength) {
        return 0;
    }
    info[infoLength++] = (uint8_t)(outputLength >> 8);
    info[infoLength++] = (uint8_t)outputLength;
    info[infoLength++] = (uint8_t)(6 + labelLength);
    memcpy(info + infoLength, "tls13 ", 6);
    infoLength += 6;
    memcpy(info + infoLength, label, labelLength);
    infoLength += labelLength;
    info[infoLength++] = (uint8_t)contextLength;
    if (contextLength != 0) {
        memcpy(info + infoLength, context, contextLength);
        infoLength += contextLength;
    }
    digest = og_tls_hash_md(cipher);
    while (written < outputLength) {
        size_t chunk;
        if (previousLength != 0) memcpy(input, block, previousLength);
        memcpy(input + previousLength, info, infoLength);
        input[previousLength + infoLength] = counter++;
        if (!og_tls_hmac(digest, secret, hashLength, input,
                         previousLength + infoLength + 1, block, NULL)) goto done;
        chunk = outputLength - written < hashLength ? outputLength - written : hashLength;
        memcpy(output + written, block, chunk);
        written += chunk;
        previousLength = hashLength;
    }
    ok = 1;
done:
    OPENSSL_cleanse(info, sizeof(info));
    OPENSSL_cleanse(block, sizeof(block));
    OPENSSL_cleanse(input, sizeof(input));
    return ok;
}

static int og_tls_derive_secret(const OGCoreTLSCipherInfo *cipher,
                                const uint8_t *secret, const char *label,
                                const uint8_t *transcriptHash,
                                uint8_t *output)
{
    size_t hashLength = og_tls_aead_hash_length(cipher);
    return og_tls_hkdf_expand_label(cipher, secret, label, transcriptHash,
                                    hashLength, output, hashLength);
}

static int og_tls_hash(const OGCoreTLSCipherInfo *cipher, const uint8_t *data,
                       size_t dataLength, uint8_t *output)
{
    unsigned int length = 0;
    const EVP_MD *digest = og_tls_hash_md(cipher);
    if (EVP_Digest(data, dataLength, output, &length, digest, NULL) != 1) return 0;
    return length == og_tls_aead_hash_length(cipher);
}

static void og_tls_record_nonce(const uint8_t iv[12], uint64_t sequence,
                                uint8_t nonce[12])
{
    int i;
    memcpy(nonce, iv, 12);
    for (i = 0; i < 8; i++) {
        nonce[11 - i] ^= (uint8_t)(sequence >> (8 * i));
    }
}

static const EVP_CIPHER *og_tls_aes_cipher(const OGCoreTLSCipherInfo *cipher)
{
    return cipher->keyLength == 16 ? EVP_aes_128_gcm() : EVP_aes_256_gcm();
}

static int og_tls_crypto_install(OGTLSRecordCrypto *crypto,
                                 const OGCoreTLSCipherInfo *cipher,
                                 const uint8_t *secret)
{
    uint8_t key[32];
    uint8_t iv[12];
    size_t hashLength = og_tls_aead_hash_length(cipher);
    if (crypto->evp != NULL) {
        EVP_CIPHER_CTX_free(crypto->evp);
        crypto->evp = NULL;
    }
    memset(crypto, 0, sizeof(*crypto));
    if (!og_tls_hkdf_expand_label(cipher, secret, "key", NULL, 0, key,
                                  cipher->keyLength) ||
        !og_tls_hkdf_expand_label(cipher, secret, "iv", NULL, 0, iv,
                                  sizeof(iv))) {
        return 0;
    }
    memcpy(crypto->secret, secret, hashLength);
    memcpy(crypto->key, key, cipher->keyLength);
    memcpy(crypto->iv, iv, sizeof(iv));
    crypto->cipher = cipher;
    crypto->sequence = 0;
    crypto->tls12 = 0;
    if (cipher->mode == 1) {
        crypto->evp = EVP_CIPHER_CTX_new();
        if (crypto->evp == NULL) return 0;
    }
    crypto->active = 1;
    OPENSSL_cleanse(key, sizeof(key));
    OPENSSL_cleanse(iv, sizeof(iv));
    return 1;
}

static int og_tls_encrypt_record(OGTLSRecordCrypto *crypto, uint8_t recordType,
                                 const uint8_t *data, size_t length,
                                 uint8_t *output, size_t capacity,
                                 size_t *outputLength)
{
    uint8_t inner[OG_TLS_MAX_PLAINTEXT + 1];
    uint8_t header[5];
    uint8_t nonce[12];
    size_t innerLength = length + 1;
    size_t cipherLength = innerLength + 16;
    int length1 = 0;
    int length2 = 0;
    int ok = 0;

    if (!crypto->active || length > OG_TLS_MAX_PLAINTEXT || capacity < cipherLength + 5) {
        return 0;
    }
    memcpy(inner, data, length);
    inner[length] = recordType;
    header[0] = 23;
    header[1] = 3;
    header[2] = 3;
    header[3] = (uint8_t)(cipherLength >> 8);
    header[4] = (uint8_t)cipherLength;
    og_tls_record_nonce(crypto->iv, crypto->sequence, nonce);

    if (crypto->cipher->mode == 2) {
        crypto_aead_ctx aead;
        crypto_aead_init_ietf(&aead, crypto->key, nonce);
        crypto_aead_write(&aead, output + 5, output + 5 + innerLength,
                          header, 5, inner, innerLength);
        crypto_wipe(&aead, sizeof(aead));
        ok = 1;
    } else if (crypto->cipher->mode == 1) {
        EVP_CIPHER_CTX *context = crypto->evp;
        if (context == NULL) return 0;
        if (EVP_EncryptInit_ex(context, og_tls_aes_cipher(crypto->cipher), NULL,
                               NULL, NULL) != 1 ||
            EVP_CIPHER_CTX_ctrl(context, EVP_CTRL_GCM_SET_IVLEN, 12, NULL) != 1 ||
            EVP_EncryptInit_ex(context, NULL, NULL, crypto->key, nonce) != 1 ||
            EVP_EncryptUpdate(context, NULL, &length1, header, 5) != 1 ||
            EVP_EncryptUpdate(context, output + 5, &length1, inner,
                              (int)innerLength) != 1 ||
            EVP_EncryptFinal_ex(context, output + 5 + length1, &length2) != 1 ||
            EVP_CIPHER_CTX_ctrl(context, EVP_CTRL_GCM_GET_TAG, 16,
                                output + 5 + innerLength) != 1) {
            return 0;
        }
        ok = 1;
    }
    if (!ok) return 0;
    memcpy(output, header, 5);
    crypto->sequence++;
    *outputLength = cipherLength + 5;
    OPENSSL_cleanse(inner, sizeof(inner));
    return 1;
}

static int og_tls_decrypt_record(OGTLSRecordCrypto *crypto, uint8_t *header,
                                 const uint8_t *ciphertext, size_t cipherLength,
                                 uint8_t *output, size_t capacity,
                                 uint8_t *innerType, size_t *plainLength)
{
    uint8_t nonce[12];
    uint8_t scratch[OG_TLS_MAX_RECORD + 1];
    size_t length;
    size_t position;
    int length1 = 0;
    int length2 = 0;
    int ok = 0;

    if (!crypto->active || cipherLength < 17 || cipherLength > OG_TLS_MAX_RECORD ||
        capacity < cipherLength - 16) return 0;
    length = cipherLength - 16;
    og_tls_record_nonce(crypto->iv, crypto->sequence, nonce);
    if (crypto->cipher->mode == 2) {
        crypto_aead_ctx aead;
        crypto_aead_init_ietf(&aead, crypto->key, nonce);
        if (crypto_aead_read(&aead, scratch, ciphertext + length, header, 5,
                             ciphertext, length) != 0) {
            crypto_wipe(&aead, sizeof(aead));
            return 0;
        }
        crypto_wipe(&aead, sizeof(aead));
        ok = 1;
    } else if (crypto->cipher->mode == 1) {
        EVP_CIPHER_CTX *context = crypto->evp;
        if (context == NULL) return 0;
        if (EVP_DecryptInit_ex(context, og_tls_aes_cipher(crypto->cipher), NULL,
                               NULL, NULL) != 1 ||
            EVP_CIPHER_CTX_ctrl(context, EVP_CTRL_GCM_SET_IVLEN, 12, NULL) != 1 ||
            EVP_DecryptInit_ex(context, NULL, NULL, crypto->key, nonce) != 1 ||
            EVP_DecryptUpdate(context, NULL, &length1, header, 5) != 1 ||
            EVP_DecryptUpdate(context, scratch, &length1, ciphertext, (int)length) != 1) {
            return 0;
        }
        length1 = (int)length;
        if (EVP_CIPHER_CTX_ctrl(context, EVP_CTRL_GCM_SET_TAG, 16,
                                (void *)(ciphertext + length)) != 1 ||
            EVP_DecryptFinal_ex(context, scratch + length1, &length2) != 1) {
            return 0;
        }
        length = (size_t)length1 + (size_t)length2;
        ok = 1;
    }
    if (!ok) return 0;
    position = length;
    while (position > 0 && scratch[position - 1] == 0) position--;
    if (position == 0) return 0;
    *innerType = scratch[position - 1];
    position--;
    if (position > capacity) return 0;
    memcpy(output, scratch, position);
    *plainLength = position;
    crypto->sequence++;
    OPENSSL_cleanse(scratch, sizeof(scratch));
    return 1;
}

static int og_tls12_crypto_install(OGTLSRecordCrypto *crypto,
                                   const OGCoreTLSCipherInfo *cipher,
                                   const uint8_t *key, size_t keyLength,
                                   const uint8_t *iv, size_t ivLength,
                                   const uint8_t *macKey, size_t macKeyLength)
{
    if (crypto->evp != NULL) {
        EVP_CIPHER_CTX_free(crypto->evp);
        crypto->evp = NULL;
    }
    memset(crypto, 0, sizeof(*crypto));
    if (keyLength > sizeof(crypto->key) || ivLength > sizeof(crypto->iv) ||
        macKeyLength > sizeof(crypto->macKey)) return 0;
    memcpy(crypto->key, key, keyLength);
    memcpy(crypto->iv, iv, ivLength);
    if (macKeyLength != 0) memcpy(crypto->macKey, macKey, macKeyLength);
    crypto->macKeyLength = macKeyLength;
    crypto->cipher = cipher;
    crypto->sequence = 0;
    crypto->tls12 = 1;
    if (cipher->mode == 1 || cipher->mode == 3) {
        crypto->evp = EVP_CIPHER_CTX_new();
        if (crypto->evp == NULL) return 0;
    }
    crypto->active = 1;
    return 1;
}

static const EVP_MD *og_tls12_hash_md(const OGCoreTLSCipherInfo *cipher)
{
    return cipher->sha384 ? EVP_sha384() : EVP_sha256();
}

static const EVP_MD *og_tls12_mac_md(const OGCoreTLSCipherInfo *cipher)
{
    if (cipher->hashLength == 20) return EVP_sha1();
    if (cipher->hashLength == 48) return EVP_sha384();
    return EVP_sha256();
}

static size_t og_tls12_hash_length(const OGCoreTLSCipherInfo *cipher)
{
    return cipher->sha384 ? 48 : 32;
}

static size_t og_tls12_iv_length(const OGCoreTLSCipherInfo *cipher)
{
    if (cipher->mode == 1) return 4;
    if (cipher->mode == 2) return 12;
    return 16;
}

static int og_tls12_prf(const OGCoreTLSCipherInfo *cipher,
                        const uint8_t *secret, size_t secretLength,
                        const char *label, const uint8_t *seed, size_t seedLength,
                        uint8_t *output, size_t outputLength)
{
    const EVP_MD *digest = og_tls12_hash_md(cipher);
    size_t hashLength = og_tls12_hash_length(cipher);
    size_t labelLength = strlen(label);
    uint8_t a[48];
    uint8_t block[48];
    uint8_t input[512];
    size_t written = 0;
    int ok = 0;

    if (labelLength + seedLength > sizeof(input)) return 0;
    memcpy(input, label, labelLength);
    memcpy(input + labelLength, seed, seedLength);
    if (!og_tls_hmac(digest, secret, secretLength, input,
                     labelLength + seedLength, a, NULL)) return 0;
    while (written < outputLength) {
        size_t chunk;
        memcpy(input, a, hashLength);
        memcpy(input + hashLength, label, labelLength);
        memcpy(input + hashLength + labelLength, seed, seedLength);
        if (!og_tls_hmac(digest, secret, secretLength, input,
                         hashLength + labelLength + seedLength, block, NULL)) goto done;
        chunk = outputLength - written < hashLength ? outputLength - written : hashLength;
        memcpy(output + written, block, chunk);
        written += chunk;
        if (!og_tls_hmac(digest, secret, secretLength, a, hashLength, a, NULL)) goto done;
    }
    ok = 1;
done:
    OPENSSL_cleanse(a, sizeof(a));
    OPENSSL_cleanse(block, sizeof(block));
    OPENSSL_cleanse(input, sizeof(input));
    return ok;
}

static int og_tls12_transcript_hash(const OGCoreTLSCipherInfo *cipher,
                                    const uint8_t *data, size_t length,
                                    uint8_t *output)
{
    unsigned int outputLength = 0;
    if (EVP_Digest(data, length, output, &outputLength,
                   og_tls12_hash_md(cipher), NULL) != 1) return 0;
    return outputLength == og_tls12_hash_length(cipher);
}

static void og_tls12_aad(uint8_t aad[13], uint64_t sequence, uint8_t type,
                         uint8_t versionMajor, uint8_t versionMinor,
                         size_t plaintextLength)
{
    int i;
    for (i = 0; i < 8; i++) aad[7 - i] = (uint8_t)(sequence >> (8 * i));
    aad[8] = type;
    aad[9] = versionMajor;
    aad[10] = versionMinor;
    aad[11] = (uint8_t)(plaintextLength >> 8);
    aad[12] = (uint8_t)plaintextLength;
}

static int og_tls12_encrypt_record(OGTLSRecordCrypto *crypto, uint8_t recordType,
                                   const uint8_t *data, size_t length,
                                   uint8_t *output, size_t capacity,
                                   size_t *outputLength)
{
    uint8_t nonce[12];
    uint8_t aad[13];
    uint8_t header[5];
    size_t ivLength = og_tls12_iv_length(crypto->cipher);
    size_t cipherLength;
    size_t total;
    int length1 = 0;
    int length2 = 0;

    if (!crypto->active || !crypto->tls12 || length > OG_TLS_MAX_PLAINTEXT) return 0;
    og_tls12_aad(aad, crypto->sequence, recordType, 3, 3, length);
    if (crypto->cipher->mode == 1) {
        uint8_t explicitNonce[8];
        size_t i;
        for (i = 0; i < 8; i++) explicitNonce[i] = (uint8_t)(crypto->sequence >> (8 * (7 - i)));
        memcpy(nonce, crypto->iv, 4);
        memcpy(nonce + 4, explicitNonce, 8);
        cipherLength = length + 16;
        total = 5 + 8 + cipherLength;
        if (capacity < total) return 0;
        header[0] = recordType;
        header[1] = 3;
        header[2] = 3;
        header[3] = (uint8_t)((cipherLength + 8) >> 8);
        header[4] = (uint8_t)(cipherLength + 8);
        memcpy(output, header, 5);
        memcpy(output + 5, explicitNonce, 8);
        if (EVP_EncryptInit_ex(crypto->evp, og_tls_aes_cipher(crypto->cipher), NULL,
                               NULL, NULL) != 1 ||
            EVP_CIPHER_CTX_ctrl(crypto->evp, EVP_CTRL_GCM_SET_IVLEN, 12, NULL) != 1 ||
            EVP_EncryptInit_ex(crypto->evp, NULL, NULL, crypto->key, nonce) != 1 ||
            EVP_EncryptUpdate(crypto->evp, NULL, &length1, aad, 13) != 1 ||
            EVP_EncryptUpdate(crypto->evp, output + 13, &length1, data,
                              (int)length) != 1 ||
            EVP_EncryptFinal_ex(crypto->evp, output + 13 + length1, &length2) != 1 ||
            EVP_CIPHER_CTX_ctrl(crypto->evp, EVP_CTRL_GCM_GET_TAG, 16,
                                output + 13 + length) != 1) {
            return 0;
        }
    } else if (crypto->cipher->mode == 2) {
        crypto_aead_ctx aead;
        og_tls_record_nonce(crypto->iv, crypto->sequence, nonce);
        cipherLength = length + 16;
        total = 5 + cipherLength;
        if (capacity < total) return 0;
        header[0] = recordType;
        header[1] = 3;
        header[2] = 3;
        header[3] = (uint8_t)(cipherLength >> 8);
        header[4] = (uint8_t)cipherLength;
        crypto_aead_init_ietf(&aead, crypto->key, nonce);
        crypto_aead_write(&aead, output + 5, output + 5 + length, aad, 13,
                          data, length);
        crypto_wipe(&aead, sizeof(aead));
        memcpy(output, header, 5);
    } else if (crypto->cipher->mode == 3) {
        uint8_t macInput[13 + OG_TLS_MAX_PLAINTEXT];
        uint8_t plaintext[OG_TLS_MAX_PLAINTEXT + 48 + 16];
        uint8_t mac[48];
        uint8_t explicitIV[16];
        size_t macLength = crypto->macKeyLength;
        size_t unpadded;
        size_t paddingLength;
        size_t plaintextLength;
        size_t ivLength = 16;
        int ivLength2 = 0;
        if (macLength == 0 || macLength > sizeof(mac) ||
            length + macLength + 16 > sizeof(plaintext)) return 0;
        memcpy(macInput, aad, 13);
        memcpy(macInput + 13, data, length);
        if (!og_tls_hmac(og_tls12_mac_md(crypto->cipher), crypto->macKey, macLength,
                         macInput, 13 + length, mac, NULL)) return 0;
        unpadded = length + macLength;
        paddingLength = 16 - (unpadded % 16);
        plaintextLength = unpadded + paddingLength;
        memcpy(plaintext, data, length);
        memcpy(plaintext + length, mac, macLength);
        memset(plaintext + unpadded, (uint8_t)(paddingLength - 1), paddingLength);
        if (RAND_bytes(explicitIV, 16) != 1) return 0;
        total = 5 + ivLength + plaintextLength;
        if (capacity < total) return 0;
        header[0] = recordType;
        header[1] = 3;
        header[2] = 3;
        header[3] = (uint8_t)((ivLength + plaintextLength) >> 8);
        header[4] = (uint8_t)(ivLength + plaintextLength);
        memcpy(output, header, 5);
        memcpy(output + 5, explicitIV, 16);
        {
            const EVP_CIPHER *evpCipher = crypto->cipher->keyLength == 16 ?
                EVP_aes_128_cbc() : EVP_aes_256_cbc();
            if (EVP_EncryptInit_ex(crypto->evp, evpCipher, NULL,
                                   crypto->key, explicitIV) != 1 ||
                EVP_CIPHER_CTX_set_padding(crypto->evp, 0) != 1 ||
                EVP_EncryptUpdate(crypto->evp, output + 5 + 16, &length1,
                                  plaintext, (int)plaintextLength) != 1 ||
                EVP_EncryptFinal_ex(crypto->evp, output + 5 + 16 + length1,
                                    &ivLength2) != 1) {
                return 0;
            }
        }
        OPENSSL_cleanse(macInput, sizeof(macInput));
        OPENSSL_cleanse(plaintext, sizeof(plaintext));
        OPENSSL_cleanse(mac, sizeof(mac));
    } else {
        return 0;
    }
    (void)ivLength;
    crypto->sequence++;
    *outputLength = total;
    return 1;
}

static int og_tls12_decrypt_record(OGTLSRecordCrypto *crypto, uint8_t recordType,
                                   const uint8_t *record, size_t recordLength,
                                   uint8_t *output, size_t capacity,
                                   size_t *plaintextLength)
{
    uint8_t nonce[12];
    uint8_t aad[13];
    uint8_t scratch[OG_TLS_MAX_RECORD + 1];
    size_t cipherLength;
    size_t length;
    int length1 = 0;
    int length2 = 0;

    if (!crypto->active || !crypto->tls12) return 0;
    if (crypto->cipher->mode == 1) {
        uint8_t explicitNonce[8];
        if (recordLength < 8 + 16) return 0;
        cipherLength = recordLength - 8;
        length = cipherLength - 16;
        if (length > capacity) return 0;
        memcpy(explicitNonce, record, 8);
        memcpy(nonce, crypto->iv, 4);
        memcpy(nonce + 4, explicitNonce, 8);
        og_tls12_aad(aad, crypto->sequence, recordType, 3, 3, length);
        if (EVP_DecryptInit_ex(crypto->evp, og_tls_aes_cipher(crypto->cipher), NULL,
                               NULL, NULL) != 1 ||
            EVP_CIPHER_CTX_ctrl(crypto->evp, EVP_CTRL_GCM_SET_IVLEN, 12, NULL) != 1 ||
            EVP_DecryptInit_ex(crypto->evp, NULL, NULL, crypto->key, nonce) != 1 ||
            EVP_DecryptUpdate(crypto->evp, NULL, &length1, aad, 13) != 1 ||
            EVP_DecryptUpdate(crypto->evp, output, &length1, record + 8,
                              (int)length) != 1) {
            return 0;
        }
        if (EVP_CIPHER_CTX_ctrl(crypto->evp, EVP_CTRL_GCM_SET_TAG, 16,
                                (void *)(record + 8 + length)) != 1 ||
            EVP_DecryptFinal_ex(crypto->evp, output + length, &length2) != 1) {
            return 0;
        }
        *plaintextLength = length;
    } else if (crypto->cipher->mode == 2) {
        crypto_aead_ctx aead;
        if (recordLength < 16) return 0;
        length = recordLength - 16;
        if (length > capacity) return 0;
        og_tls_record_nonce(crypto->iv, crypto->sequence, nonce);
        og_tls12_aad(aad, crypto->sequence, recordType, 3, 3, length);
        crypto_aead_init_ietf(&aead, crypto->key, nonce);
        if (crypto_aead_read(&aead, scratch, record + length, aad, 13,
                             record, length) != 0) {
            crypto_wipe(&aead, sizeof(aead));
            return 0;
        }
        crypto_wipe(&aead, sizeof(aead));
        memcpy(output, scratch, length);
        *plaintextLength = length;
    } else if (crypto->cipher->mode == 3) {
        uint8_t macInput[13 + OG_TLS_MAX_PLAINTEXT];
        uint8_t expectedMAC[48];
        size_t cipherLength;
        size_t paddingLength;
        size_t contentLength;
        size_t macLength = crypto->macKeyLength;
        int second = 0;
        if (macLength == 0 || macLength > sizeof(expectedMAC)) return 0;
        if (recordLength < 16 + 16) return 0;
        cipherLength = recordLength - 16;
        if (cipherLength % 16 != 0 || cipherLength > sizeof(scratch)) return 0;
        {
            const EVP_CIPHER *evpCipher = crypto->cipher->keyLength == 16 ?
                EVP_aes_128_cbc() : EVP_aes_256_cbc();
            if (EVP_DecryptInit_ex(crypto->evp, evpCipher, NULL,
                                   crypto->key, record) != 1 ||
                EVP_CIPHER_CTX_set_padding(crypto->evp, 0) != 1 ||
                EVP_DecryptUpdate(crypto->evp, scratch, &length1,
                                  record + 16, (int)cipherLength) != 1 ||
                EVP_DecryptFinal_ex(crypto->evp, scratch + length1, &second) != 1) {
                return 0;
            }
        }
        length = cipherLength;
        if (length == 0) return 0;
        paddingLength = (size_t)scratch[length - 1] + 1;
        if (paddingLength > length || paddingLength > 256) return 0;
        if (length < paddingLength + macLength) return 0;
        {
            size_t i;
            for (i = length - paddingLength; i < length; i++) {
                if (scratch[i] != (uint8_t)(paddingLength - 1)) return 0;
            }
        }
        contentLength = length - paddingLength - macLength;
        if (contentLength > capacity) return 0;
        og_tls12_aad(aad, crypto->sequence, recordType, 3, 3, contentLength);
        memcpy(macInput, aad, 13);
        memcpy(macInput + 13, scratch, contentLength);
        if (!og_tls_hmac(og_tls12_mac_md(crypto->cipher), crypto->macKey, macLength,
                         macInput, 13 + contentLength, expectedMAC, NULL)) return 0;
        if (CRYPTO_memcmp(expectedMAC, scratch + contentLength, macLength) != 0) {
            OPENSSL_cleanse(expectedMAC, sizeof(expectedMAC));
            OPENSSL_cleanse(macInput, sizeof(macInput));
            return 0;
        }
        memcpy(output, scratch, contentLength);
        *plaintextLength = contentLength;
        OPENSSL_cleanse(expectedMAC, sizeof(expectedMAC));
        OPENSSL_cleanse(macInput, sizeof(macInput));
    } else {
        return 0;
    }
    crypto->sequence++;
    return 1;
}

static int og_tls_poll_fd(int fd, short events, uint64_t deadline,
                          int *timedOut)
{
    struct pollfd descriptor;
    *timedOut = 0;
    descriptor.fd = fd;
    descriptor.events = events;
    descriptor.revents = 0;
    for (;;) {
        int timeout = -1;
        int result;
        if (deadline != 0) {
            uint64_t now;
            if (!og_tls_now_milliseconds(&now)) return -1;
            if (now >= deadline) {
                *timedOut = 1;
                return -2;
            }
            timeout = (int)(deadline - now);
            if (timeout <= 0) timeout = 1;
        }
        result = poll(&descriptor, 1, timeout);
        if (result < 0) {
            if (errno == EINTR) continue;
            return -1;
        }
        if (result == 0) {
            *timedOut = 1;
            return -2;
        }
        return 1;
    }
}

static int og_tls_raw_reserve(OGCoreTLS *tls, size_t extra)
{
    uint8_t *grown;
    size_t capacity;
    if (tls->rawOffset > 0 && tls->rawLength == tls->rawOffset) {
        tls->rawLength = 0;
        tls->rawOffset = 0;
    } else if (tls->rawOffset > 0 &&
               tls->rawCapacity - tls->rawLength < extra) {
        memmove(tls->raw, tls->raw + tls->rawOffset,
                tls->rawLength - tls->rawOffset);
        tls->rawLength -= tls->rawOffset;
        tls->rawOffset = 0;
    }
    if (tls->rawCapacity - tls->rawLength >= extra) return 1;
    capacity = tls->rawCapacity ? tls->rawCapacity : 4096U;
    while (capacity < tls->rawLength + extra) capacity *= 2U;
    grown = (uint8_t *)realloc(tls->raw, capacity);
    if (grown == NULL) return 0;
    tls->raw = grown;
    tls->rawCapacity = capacity;
    return 1;
}

static int og_tls_raw_fill(OGCoreTLS *tls, size_t needed, uint64_t deadline,
                           int allowBlocking, int *didRead)
{
    while (tls->rawLength - tls->rawOffset < needed) {
        ssize_t received;
        int timedOut = 0;
        int waitResult;
        size_t missing = needed - (tls->rawLength - tls->rawOffset);
        if (!allowBlocking && didRead != NULL && *didRead) return -2;
        if (!og_tls_raw_reserve(tls, missing)) return -1;
        if (allowBlocking) {
            waitResult = og_tls_poll_fd(tls->fd, POLLIN, deadline, &timedOut);
            if (waitResult == -2) return -2;
            if (waitResult < 0) return -1;
        }
        received = recv(tls->fd, tls->raw + tls->rawLength,
                        tls->rawCapacity - tls->rawLength, 0);
        if (received < 0) {
            if (errno == EINTR) continue;
            if (!allowBlocking && (errno == EAGAIN || errno == EWOULDBLOCK)) return -2;
            if (allowBlocking && (errno == EAGAIN || errno == EWOULDBLOCK)) continue;
            return -1;
        }
        if (received == 0) return 0;
        tls->rawLength += (size_t)received;
        if (!allowBlocking) {
            if (didRead != NULL) *didRead = 1;
            if (tls->rawLength - tls->rawOffset >= needed) return 1;
            return -2;
        }
    }
    return 1;
}

static int og_tls_send_all(OGCoreTLS *tls, const uint8_t *data, size_t length,
                           uint64_t deadline)
{
    size_t sent = 0;
    while (sent < length) {
        ssize_t result;
        int timedOut = 0;
        if (deadline != 0) {
            int waitResult = og_tls_poll_fd(tls->fd, POLLOUT, deadline, &timedOut);
            if (waitResult == -2) return -2;
            if (waitResult < 0) return -1;
        }
        result = OGCoreSocketSend(tls->fd, data + sent, length - sent);
        if (result < 0) {
            if (errno == EINTR) continue;
            if (deadline != 0 && (errno == EAGAIN || errno == EWOULDBLOCK)) continue;
            return -1;
        }
        if (result == 0) return -1;
        sent += (size_t)result;
    }
    return 1;
}

static int og_tls_send_record(OGCoreTLS *tls, uint8_t recordType, uint8_t versionMinor,
                              const uint8_t *data, size_t length, uint64_t deadline)
{
    uint8_t buffer[OG_TLS_MAX_RECORD + 5];
    size_t encodedLength = 0;
    size_t total;
    int result;

    if (length > OG_TLS_MAX_PLAINTEXT) return -1;
    if (tls->send.active) {
        if (tls->send.tls12) {
            if (!og_tls12_encrypt_record(&tls->send, recordType, data, length,
                                         buffer, sizeof(buffer), &encodedLength)) {
                return -1;
            }
        } else if (!og_tls_encrypt_record(&tls->send, recordType, data, length,
                                          buffer, sizeof(buffer), &encodedLength)) {
            return -1;
        }
        total = encodedLength;
    } else {
        if (length + 5 > sizeof(buffer)) return -1;
        buffer[0] = recordType;
        buffer[1] = 3;
        buffer[2] = versionMinor;
        buffer[3] = (uint8_t)(length >> 8);
        buffer[4] = (uint8_t)length;
        if (length != 0) memcpy(buffer + 5, data, length);
        total = length + 5;
    }
    result = og_tls_send_all(tls, buffer, total, deadline);
    if (result == -2) return -2;
    if (result != 1) return -1;
    return 1;
}

static int og_tls_send_handshake(OGCoreTLS *tls, const uint8_t *data, size_t length,
                                 uint64_t deadline, uint8_t versionMinor)
{
    while (length > 0) {
        size_t chunk = length > OG_TLS_MAX_PLAINTEXT ? OG_TLS_MAX_PLAINTEXT : length;
        {
            int sendResult = og_tls_send_record(tls, 22, versionMinor, data, chunk, deadline);
            if (sendResult != 1) return sendResult;
        }
        data += chunk;
        length -= chunk;
        versionMinor = 3;
    }
    return 1;
}

static int og_tls_take_record(OGCoreTLS *tls, uint64_t deadline, int allowBlocking,
                              uint8_t *recordType,
                              const uint8_t **payload, size_t *payloadLength)
{
    uint8_t *header;
    uint8_t remoteType;
    size_t length;
    int fillResult;
    int didRead = 0;

    fillResult = og_tls_raw_fill(tls, 5, deadline, allowBlocking, &didRead);
    if (fillResult <= 0) return fillResult;
    header = tls->raw + tls->rawOffset;
    remoteType = header[0];
    length = og_read_u16(header + 3);
    if (header[1] != 3 || length > OG_TLS_MAX_RECORD) return -1;
    fillResult = og_tls_raw_fill(tls, 5 + length, deadline, allowBlocking, &didRead);
    if (fillResult <= 0) return fillResult == 0 ? -1 : fillResult;
    header = tls->raw + tls->rawOffset;

    if (remoteType == 20) {
        *recordType = remoteType;
        *payload = header + 5;
        *payloadLength = length;
        tls->rawOffset += 5 + length;
        return 1;
    }
    if (tls->recv.active) {
        if (tls->recv.tls12) {
            size_t innerLength = 0;
            if (remoteType != 21 && remoteType != 22 && remoteType != 23) return -1;
            if (!og_tls12_decrypt_record(&tls->recv, remoteType, header + 5, length,
                                         tls->record, sizeof(tls->record),
                                         &innerLength)) {
                return -1;
            }
            tls->rawOffset += 5 + length;
            *recordType = remoteType;
            *payload = tls->record;
            *payloadLength = innerLength;
            return 1;
        }
        if (remoteType != 23) return -1;
        {
            uint8_t innerType = 0;
            size_t innerLength = 0;
            if (!og_tls_decrypt_record(&tls->recv, header, header + 5, length,
                                       tls->record, sizeof(tls->record),
                                       &innerType, &innerLength)) {
                return -1;
            }
            tls->rawOffset += 5 + length;
            *recordType = innerType;
            *payload = tls->record;
            *payloadLength = innerLength;
            return 1;
        }
    }
    if (remoteType == 22 || remoteType == 21 || remoteType == 23) {
        *recordType = remoteType;
        *payload = header + 5;
        *payloadLength = length;
        tls->rawOffset += 5 + length;
        return 1;
    }
    return -1;
}

static int og_tls_handshake_append(OGCoreTLS *tls, const uint8_t *data, size_t length)
{
    size_t available;
    if (tls->hsOffset > 0) {
        size_t remaining = tls->hsLength - tls->hsOffset;
        if (remaining != 0) memmove(tls->hs, tls->hs + tls->hsOffset, remaining);
        tls->hsLength = remaining;
        tls->hsOffset = 0;
    }
    available = tls->hsCapacity - tls->hsLength;
    if (available < length) {
        uint8_t *grown;
        size_t capacity = tls->hsCapacity ? tls->hsCapacity : 4096U;
        while (capacity < tls->hsLength + length) {
            if (capacity > 0x80000U) return 0;
            capacity *= 2U;
        }
        grown = (uint8_t *)realloc(tls->hs, capacity);
        if (grown == NULL) return 0;
        tls->hs = grown;
        tls->hsCapacity = capacity;
    }
    memcpy(tls->hs + tls->hsLength, data, length);
    tls->hsLength += length;
    return 1;
}

static int og_tls_handle_alert(OGCoreTLS *tls, const uint8_t *data, size_t length)
{
    if (length < 2) return -1;
    tls->alertSeen = 1;
    tls->peerAlert = data[1];
    if (data[1] == 0) {
        tls->eof = 1;
        return 0;
    }
    tls->failed = 1;
    return -1;
}

static int og_tls_read_handshake_message(OGCoreTLS *tls, uint64_t deadline,
                                         uint8_t *messageType,
                                         const uint8_t **message,
                                         size_t *messageLength)
{
    for (;;) {
        size_t available = tls->hsLength - tls->hsOffset;
        if (available >= 4) {
            size_t length = og_read_u24(tls->hs + tls->hsOffset + 1);
            if (length > OG_TLS_HANDSHAKE_LIMIT) return -1;
            if (available >= 4 + length) {
                *messageType = tls->hs[tls->hsOffset];
                *message = tls->hs + tls->hsOffset;
                *messageLength = length;
                return 1;
            }
        }
        {
            uint8_t recordType = 0;
            const uint8_t *payload = NULL;
            size_t payloadLength = 0;
            int result = og_tls_take_record(tls, deadline, 1, &recordType,
                                            &payload, &payloadLength);
            if (result <= 0) return result;
            if (recordType == 20) continue;
            if (recordType == 21) {
                return og_tls_handle_alert(tls, payload, payloadLength);
            }
            if (recordType != 22) return -1;
            if (!og_tls_handshake_append(tls, payload, payloadLength)) return -1;
        }
    }
}

static void og_tls_handshake_consume(OGCoreTLS *tls, size_t length)
{
    tls->hsOffset += length;
    if (tls->hsOffset == tls->hsLength) {
        tls->hsOffset = 0;
        tls->hsLength = 0;
    } else if (tls->hsOffset > 0x10000U &&
               tls->hsOffset > tls->hsLength / 2U) {
        memmove(tls->hs, tls->hs + tls->hsOffset,
                tls->hsLength - tls->hsOffset);
        tls->hsLength -= tls->hsOffset;
        tls->hsOffset = 0;
    }
}


typedef struct {
    OGCoreTLSHelloPlan plan;
    uint8_t x25519Private[32];
    uint8_t x25519Public[32];
    uint8_t *mlkemPrivate;
    uint8_t *mlkemPublic;
    EVP_PKEY *ecKey;
    uint16_t ecGroup;
    uint8_t ecPublic[133];
    size_t ecPublicLength;
    uint8_t authKey[32];
    int reality;
    uint8_t clientRandom[32];
    uint8_t serverRandom[32];
    uint8_t sentSessionId[32];
    size_t sentSessionIdLength;
    OGTLSBuf transcript;
    uint8_t handshakeSecret[48];
    uint8_t clientHandshakeSecret[48];
    uint8_t serverHandshakeSecret[48];
    uint8_t clientApplicationSecret[48];
    uint8_t serverApplicationSecret[48];
    uint8_t sharedSecret[66];
    size_t sharedSecretLength;
    uint16_t tls12Group;
    uint8_t clientRequestContext[256];
    size_t clientRequestContextLength;
    int clientCertificateRequested;
    int clientSchemeAccepted;
} OGHandshake;

static const uint8_t kOGCoreTLSHelloRetryRequestRandom[32] = {
    0xcf, 0x21, 0xad, 0x74, 0xe5, 0x9a, 0x61, 0x11,
    0xbe, 0x1d, 0x8c, 0x02, 0x1e, 0x65, 0xb8, 0x91,
    0xc2, 0xa2, 0x11, 0x16, 0x7a, 0xbb, 0x8c, 0x5e,
    0x07, 0x9e, 0x09, 0xe2, 0xc8, 0xa8, 0x33, 0x9c
};

static const uint8_t kOGCoreTLSDefaultRealityVersion[3] = { 0x1a, 0x09, 0x09 };

static int og_tls_nid_for_group(uint16_t group)
{
    switch (group) {
        case 23: return NID_X9_62_prime256v1;
        case 24: return NID_secp384r1;
        case 25: return NID_secp521r1;
        default: return 0;
    }
}

static int og_tls_generate_ec(OGHandshake *handshake, uint16_t group)
{
    int nid = og_tls_nid_for_group(group);
    EC_KEY *key;
    const EC_GROUP *ec_group;
    const EC_POINT *point;
    size_t encoded;

    if (nid == 0) return 0;
    if (handshake->ecKey != NULL && handshake->ecGroup == group) return 1;
    EVP_PKEY_free(handshake->ecKey);
    handshake->ecKey = NULL;
    handshake->ecGroup = 0;
    handshake->ecPublicLength = 0;

    key = EC_KEY_new_by_curve_name(nid);
    if (key == NULL) return 0;
    if (EC_KEY_generate_key(key) != 1) {
        EC_KEY_free(key);
        return 0;
    }
    ec_group = EC_KEY_get0_group(key);
    point = EC_KEY_get0_public_key(key);
    encoded = EC_POINT_point2oct(ec_group, point, POINT_CONVERSION_UNCOMPRESSED,
                                 handshake->ecPublic, sizeof(handshake->ecPublic), NULL);
    if (encoded == 0 || encoded > sizeof(handshake->ecPublic)) {
        EC_KEY_free(key);
        return 0;
    }
    {
        EVP_PKEY *pkey = EVP_PKEY_new();
        if (pkey == NULL || EVP_PKEY_assign_EC_KEY(pkey, key) != 1) {
            EVP_PKEY_free(pkey);
            EC_KEY_free(key);
            return 0;
        }
        handshake->ecKey = pkey;
    }
    handshake->ecGroup = group;
    handshake->ecPublicLength = encoded;
    return 1;
}

static int og_tls_generate_mlkem(OGHandshake *handshake)
{
    uint8_t *privateKey;
    uint8_t *publicKey;
    if (handshake->mlkemPrivate != NULL && handshake->mlkemPublic != NULL) return 1;
    privateKey = (uint8_t *)malloc(VL_MLKEM_PRIVATE_BYTES);
    publicKey = (uint8_t *)malloc(VL_MLKEM_PUBLIC_BYTES);
    if (privateKey == NULL || publicKey == NULL) {
        free(privateKey);
        free(publicKey);
        return 0;
    }
    if (!VLMLKEMKeyPair(publicKey, privateKey)) {
        free(privateKey);
        free(publicKey);
        return 0;
    }
    handshake->mlkemPrivate = privateKey;
    handshake->mlkemPublic = publicKey;
    return 1;
}

static void og_tls_handshake_clear(OGHandshake *handshake)
{
    EVP_PKEY_free(handshake->ecKey);
    handshake->ecKey = NULL;
    if (handshake->mlkemPrivate != NULL) {
        OPENSSL_cleanse(handshake->mlkemPrivate, VL_MLKEM_PRIVATE_BYTES);
        free(handshake->mlkemPrivate);
        handshake->mlkemPrivate = NULL;
    }
    free(handshake->mlkemPublic);
    handshake->mlkemPublic = NULL;
    og_buf_free(&handshake->transcript);
    OPENSSL_cleanse(handshake, sizeof(*handshake));
}

static int og_tls_handshake_prepare(OGHandshake *handshake,
                                    const OGCoreTLSConfig *config)
{
    uint8_t shared[32];
    uint8_t key[32];
    uint8_t zero[32];
    static const uint8_t realityLabel[8] = { 'R', 'E', 'A', 'L', 'I', 'T', 'Y', 1 };

    handshake->reality = config->realityPublicKey != NULL;
    memcpy(handshake->clientRandom, handshake->plan.random, 32);
    if (RAND_bytes(handshake->x25519Private, 32) != 1) return 0;
    handshake->x25519Private[0] &= 248;
    handshake->x25519Private[31] &= 127;
    handshake->x25519Private[31] |= 64;
    crypto_x25519_public_key(handshake->x25519Public, handshake->x25519Private);
    if (OGCoreTLSHelloPlanOffersShare(&handshake->plan, 0x11ec) &&
        !og_tls_generate_mlkem(handshake)) return 0;
    if (OGCoreTLSHelloPlanOffersShare(&handshake->plan, 0x0017) &&
        !og_tls_generate_ec(handshake, 0x0017)) return 0;
    if (handshake->reality) {
        memset(zero, 0, sizeof(zero));
        crypto_x25519(shared, handshake->x25519Private, config->realityPublicKey);
        if (crypto_verify32(shared, zero) == 0) {
            OPENSSL_cleanse(shared, sizeof(shared));
            return 0;
        }
        if (!og_tls_hmac(EVP_sha256(), handshake->clientRandom, 20, shared, 32, key, NULL)) {
            OPENSSL_cleanse(shared, sizeof(shared));
            OPENSSL_cleanse(key, sizeof(key));
            return 0;
        }
        if (!og_tls_hmac(EVP_sha256(), key, 32, realityLabel, sizeof(realityLabel),
                         handshake->authKey, NULL)) {
            OPENSSL_cleanse(shared, sizeof(shared));
            OPENSSL_cleanse(key, sizeof(key));
            return 0;
        }
        OPENSSL_cleanse(shared, sizeof(shared));
        OPENSSL_cleanse(key, sizeof(key));
    }
    return 1;
}

static unsigned char *og_tls_build_hello(OGHandshake *handshake,
                                         const OGCoreTLSConfig *config,
                                         uint16_t overrideGroup,
                                         const uint8_t *overrideKey,
                                         uint32_t overrideKeyLength,
                                         const uint8_t *cookie,
                                         uint32_t cookieLength,
                                         unsigned int *helloLength,
                                         int *sessionIdOffset)
{
    OGCoreTLSHelloBuildConfig build;
    unsigned char *hello;
    memset(&build, 0, sizeof(build));
    build.sni = config->sni;
    build.alpn = config->alpn;
    build.alpnCount = config->alpnCount;
    build.x25519PublicKey = handshake->x25519Public;
    build.mlkemPublicKey = handshake->mlkemPublic;
    build.ecPublicKey = handshake->ecPublicLength != 0 ? handshake->ecPublic : NULL;
    build.overrideGroup = overrideGroup;
    build.overridePublicKey = overrideKey;
    build.overridePublicKeyLength = overrideKeyLength;
    build.cookie = cookie;
    build.cookieLength = cookieLength;
    hello = OGCoreTLSHelloBuild(&handshake->plan, &build, helloLength, sessionIdOffset);
    if (hello == NULL) return NULL;
    if (handshake->reality) {
        uint8_t authBlock[16];
        uint8_t sealed[32];
        const uint8_t *version = config->xrayVersion != NULL ?
                                 config->xrayVersion : kOGCoreTLSDefaultRealityVersion;
        uint32_t now = (uint32_t)time(NULL);
        EVP_CIPHER_CTX *context;
        int length1 = 0;
        int length2 = 0;
        int length3 = 0;

        if ((size_t)*sessionIdOffset + 32 > *helloLength) {
            free(hello);
            return NULL;
        }
        memset(hello + *sessionIdOffset, 0, 32);
        memcpy(authBlock, version, 3);
        authBlock[3] = 0;
        authBlock[4] = (uint8_t)(now >> 24);
        authBlock[5] = (uint8_t)(now >> 16);
        authBlock[6] = (uint8_t)(now >> 8);
        authBlock[7] = (uint8_t)now;
        if (config->realityShortId != NULL) {
            memcpy(authBlock + 8, config->realityShortId, 8);
        } else {
            memset(authBlock + 8, 0, 8);
        }
        context = EVP_CIPHER_CTX_new();
        if (context == NULL) {
            free(hello);
            return NULL;
        }
        if (EVP_EncryptInit_ex(context, EVP_aes_256_gcm(), NULL, NULL, NULL) != 1 ||
            EVP_CIPHER_CTX_ctrl(context, EVP_CTRL_GCM_SET_IVLEN, 12, NULL) != 1 ||
            EVP_EncryptInit_ex(context, NULL, NULL, handshake->authKey,
                               handshake->clientRandom + 20) != 1 ||
            EVP_EncryptUpdate(context, NULL, &length1, hello, (int)*helloLength) != 1 ||
            EVP_EncryptUpdate(context, sealed, &length2, authBlock, 16) != 1 ||
            EVP_EncryptFinal_ex(context, sealed + length2, &length3) != 1 ||
            EVP_CIPHER_CTX_ctrl(context, EVP_CTRL_GCM_GET_TAG, 16, sealed + 16) != 1) {
            EVP_CIPHER_CTX_free(context);
            OPENSSL_cleanse(authBlock, sizeof(authBlock));
            OPENSSL_cleanse(sealed, sizeof(sealed));
            free(hello);
            return NULL;
        }
        EVP_CIPHER_CTX_free(context);
        memcpy(hello + *sessionIdOffset, sealed, 32);
        OPENSSL_cleanse(authBlock, sizeof(authBlock));
        OPENSSL_cleanse(sealed, sizeof(sealed));
    }
    if (handshake->plan.sessionIdLength <= sizeof(handshake->sentSessionId)) {
        memcpy(handshake->sentSessionId, hello + *sessionIdOffset,
               handshake->plan.sessionIdLength);
        handshake->sentSessionIdLength = handshake->plan.sessionIdLength;
    } else {
        free(hello);
        return NULL;
    }
    return hello;
}

static int og_tls_parse_server_hello(const uint8_t *message, size_t messageLength,
                                     uint16_t *cipherOut, int *isHelloRetry,
                                     uint16_t *hrrGroup, uint16_t *selectedGroup,
                                     const uint8_t **serverKey,
                                     size_t *serverKeyLength,
                                     const uint8_t **sessionId,
                                     size_t *sessionIdLength,
                                     const uint8_t **cookie,
                                     size_t *cookieLength,
                                     uint16_t *selectedVersion)
{
    const uint8_t *body = message + 4;
    size_t bodyLength = messageLength;
    size_t sidLength;
    const uint8_t *cursor;
    const uint8_t *end;
    uint16_t cipher;

    *isHelloRetry = 0;
    *hrrGroup = 0;
    *selectedGroup = 0;
    *serverKey = NULL;
    *serverKeyLength = 0;
    *sessionId = NULL;
    *sessionIdLength = 0;
    *cookie = NULL;
    *cookieLength = 0;
    *selectedVersion = 0;
    if (bodyLength < 38) return 0;
    if (body[0] != 3 || body[1] != 3) return 0;
    *isHelloRetry = memcmp(body + 2, kOGCoreTLSHelloRetryRequestRandom, 32) == 0 ? 1 : 0;
    sidLength = body[34];
    if (sidLength > 32 || 35 + sidLength + 5 > bodyLength) return 0;
    *sessionId = body + 35;
    *sessionIdLength = sidLength;
    cursor = body + 35 + sidLength;
    cipher = og_read_u16(cursor);
    *cipherOut = cipher;
    cursor += 2;
    if (*cursor++ != 0) return 0;
    {
        size_t extensionLength = og_read_u16(cursor);
        cursor += 2;
        if (cursor + extensionLength != body + bodyLength) return 0;
        end = cursor + extensionLength;
    }
    while (cursor + 4 <= end) {
        uint16_t type = og_read_u16(cursor);
        uint16_t length = og_read_u16(cursor + 2);
        const uint8_t *data;
        cursor += 4;
        if (cursor + length > end) return 0;
        data = cursor;
        switch (type) {
            case 43:
                if (length != 2) return 0;
                *selectedVersion = og_read_u16(data);
                break;
            case 51:
                if (*isHelloRetry) {
                    if (length != 2) return 0;
                    *hrrGroup = og_read_u16(data);
                } else {
                    uint16_t group;
                    uint16_t keyLength;
                    if (length < 4) return 0;
                    group = og_read_u16(data);
                    keyLength = og_read_u16(data + 2);
                    if ((size_t)keyLength + 4 != length) return 0;
                    *selectedGroup = group;
                    *serverKey = data + 4;
                    *serverKeyLength = keyLength;
                }
                break;
            case 44:
                if (length < 2) return 0;
                {
                    size_t lengthValue = og_read_u16(data);
                    if (lengthValue + 2 > length) return 0;
                    *cookie = data + 2;
                    *cookieLength = lengthValue;
                }
                break;
            case 41:
                return 0;
            default:
                break;
        }
        cursor += length;
    }
    if (cursor != end) return 0;
    if (*isHelloRetry && *hrrGroup == 0) return 0;
    return 1;
}

static int og_tls_session_id_matches(OGHandshake *handshake,
                                     const uint8_t *sessionId,
                                     size_t sessionIdLength)
{
    if (sessionIdLength != handshake->sentSessionIdLength) return 0;
    return memcmp(sessionId, handshake->sentSessionId, sessionIdLength) == 0;
}

static int og_tls_compute_shared_secret(OGHandshake *handshake, uint16_t group,
                                        const uint8_t *serverKey,
                                        size_t serverKeyLength,
                                        uint8_t *shared, size_t *sharedLength)
{
    uint8_t zero[32];
    memset(zero, 0, sizeof(zero));
    if (group == 0x001d) {
        if (serverKeyLength != 32) return 0;
        crypto_x25519(shared, handshake->x25519Private, serverKey);
        if (crypto_verify32(shared, zero) == 0) return 0;
        *sharedLength = 32;
        return 1;
    }
    if (group == 0x11ec) {
        if (serverKeyLength != VL_MLKEM_CIPHER_BYTES + 32) return 0;
        if (handshake->mlkemPrivate == NULL && !og_tls_generate_mlkem(handshake)) return 0;
        if (!VLMLKEMDecapsulate(shared, serverKey, handshake->mlkemPrivate)) return 0;
        crypto_x25519(shared + 32, handshake->x25519Private, serverKey + VL_MLKEM_CIPHER_BYTES);
        if (crypto_verify32(shared + 32, zero) == 0) return 0;
        *sharedLength = 64;
        return 1;
    }
    if (group == 0x0017 || group == 0x0018 || group == 0x0019) {
        EC_KEY *ecKey;
        const EC_GROUP *ecGroup;
        EC_POINT *point;
        int computed;
        if (handshake->ecKey == NULL && !og_tls_generate_ec(handshake, group)) return 0;
        if (handshake->ecGroup != group) {
            if (!og_tls_generate_ec(handshake, group)) return 0;
        }
        if (handshake->ecKey == NULL) return 0;
        ecKey = EVP_PKEY_get1_EC_KEY(handshake->ecKey);
        if (ecKey == NULL) return 0;
        ecGroup = EC_KEY_get0_group(ecKey);
        point = EC_POINT_new(ecGroup);
        if (point == NULL) {
            EC_KEY_free(ecKey);
            return 0;
        }
        if (EC_POINT_oct2point(ecGroup, point, serverKey, serverKeyLength, NULL) != 1) {
            EC_POINT_free(point);
            EC_KEY_free(ecKey);
            return 0;
        }
        computed = ECDH_compute_key(shared, 66, point, ecKey, NULL);
        EC_POINT_free(point);
        EC_KEY_free(ecKey);
        if (computed <= 0) return 0;
        *sharedLength = (size_t)computed;
        return 1;
    }
    return 0;
}

static int og_tls_derive_handshake_keys(OGHandshake *handshake,
                                        const OGCoreTLSCipherInfo *cipher,
                                        OGCoreTLS *tls)
{
    uint8_t zeros[48];
    uint8_t emptyHash[48];
    uint8_t earlySecret[48];
    uint8_t derived[48];
    uint8_t transcriptHash[48];
    size_t hashLength = og_tls_aead_hash_length(cipher);

    memset(zeros, 0, sizeof(zeros));
    if (!og_tls_hash(cipher, NULL, 0, emptyHash)) return 0;
    if (!og_tls_hkdf_extract(cipher, zeros, hashLength, zeros, hashLength, earlySecret)) return 0;
    if (!og_tls_hkdf_expand_label(cipher, earlySecret, "derived", emptyHash,
                                  hashLength, derived, hashLength)) return 0;
    if (!og_tls_hkdf_extract(cipher, derived, hashLength,
                             handshake->sharedSecret, handshake->sharedSecretLength,
                             handshake->handshakeSecret)) return 0;
    if (!og_tls_hash(cipher, handshake->transcript.data, handshake->transcript.len,
                     transcriptHash)) return 0;
    if (!og_tls_derive_secret(cipher, handshake->handshakeSecret, "c hs traffic",
                              transcriptHash, handshake->clientHandshakeSecret) ||
        !og_tls_derive_secret(cipher, handshake->handshakeSecret, "s hs traffic",
                              transcriptHash, handshake->serverHandshakeSecret)) {
        return 0;
    }
    if (!og_tls_crypto_install(&tls->recv, cipher, handshake->serverHandshakeSecret) ||
        !og_tls_crypto_install(&tls->send, cipher, handshake->clientHandshakeSecret)) {
        return 0;
    }
    OPENSSL_cleanse(zeros, sizeof(zeros));
    OPENSSL_cleanse(emptyHash, sizeof(emptyHash));
    OPENSSL_cleanse(earlySecret, sizeof(earlySecret));
    OPENSSL_cleanse(derived, sizeof(derived));
    OPENSSL_cleanse(transcriptHash, sizeof(transcriptHash));
    return 1;
}

static int og_tls_parse_alpn_extension(const OGCoreTLSConfig *config,
                                       OGCoreTLSResult *result,
                                       const uint8_t *data, size_t length)
{
    size_t listLength;
    const uint8_t *list;
    const uint8_t *listEnd;
    int selected = 0;
    if (length < 2) return 0;
    listLength = og_read_u16(data);
    if (listLength + 2 != length) return 0;
    list = data + 2;
    listEnd = list + listLength;
    while (list < listEnd) {
        uint8_t nameLength = *list++;
        uint32_t i;
        int offered = 0;
        if (nameLength == 0 || list + nameLength > listEnd) return 0;
        for (i = 0; i < config->alpnCount && i < 8; i++) {
            if (config->alpn != NULL && config->alpn[i] != NULL &&
                strlen(config->alpn[i]) == nameLength &&
                memcmp(config->alpn[i], list, nameLength) == 0) {
                offered = 1;
                break;
            }
        }
        if (!offered) return 0;
        if (!selected) {
            memcpy(result->alpn, list, nameLength);
            result->alpn[nameLength] = 0;
            selected = 1;
        }
        list += nameLength;
    }
    return selected;
}

static int og_tls_parse_encrypted_extensions(const OGCoreTLSConfig *config,
                                             OGCoreTLSResult *result,
                                             const uint8_t *message,
                                             size_t messageLength)
{
    const uint8_t *body = message + 4;
    size_t bodyLength = messageLength;
    const uint8_t *cursor;
    const uint8_t *end;
    uint16_t extensionsLength;

    if (bodyLength < 2) return 0;
    extensionsLength = og_read_u16(body);
    if ((size_t)extensionsLength + 2 != bodyLength) return 0;
    cursor = body + 2;
    end = cursor + extensionsLength;

    while (cursor + 4 <= end) {
        uint16_t type = og_read_u16(cursor);
        uint16_t length = og_read_u16(cursor + 2);
        const uint8_t *data = cursor + 4;
        if (data + length > end) return 0;
        if (type == 16) {
            if (!og_tls_parse_alpn_extension(config, result, data, length)) return 0;
        } else if (type == 41) {
            return 0;
        }
        cursor = data + length;
    }
    if (cursor != end) return 0;
    return 1;
}

static int og_tls_parse_certificate_request(OGHandshake *handshake,
                                            const OGCoreTLSConfig *config,
                                            const uint8_t *message,
                                            size_t messageLength)
{
    const uint8_t *body = message + 4;
    size_t bodyLength = messageLength;
    size_t contextLength;
    uint16_t extensionsLength;

    if (bodyLength < 1) return 0;
    contextLength = body[0];
    if (1 + contextLength + 2 > bodyLength) return 0;
    extensionsLength = og_read_u16(body + 1 + contextLength);
    if (1 + contextLength + 2 + extensionsLength != bodyLength) return 0;
    if (contextLength > sizeof(handshake->clientRequestContext)) return 0;
    memcpy(handshake->clientRequestContext, body + 1, contextLength);
    handshake->clientRequestContextLength = contextLength;
    handshake->clientCertificateRequested = 1;
    handshake->clientSchemeAccepted = 0;
    if (config->clientKey != NULL) {
        uint16_t scheme = OGCoreTLSIdentityScheme(config->clientKey);
        handshake->clientSchemeAccepted = OGCoreTLSIdentityAccepted(
            body + 1 + contextLength, (unsigned int)(2 + extensionsLength), scheme);
    }
    return 1;
}

static int og_tls_der_tlv(const uint8_t *data, size_t length, size_t *position,
                          uint8_t *tag, size_t *bodyLength, size_t *bodyPosition)
{
    uint8_t first;
    size_t lengthBytes;
    size_t value;
    size_t i;
    if (*position >= length) return 0;
    *tag = data[(*position)++];
    if (*position >= length) return 0;
    first = data[(*position)++];
    if ((first & 0x80U) == 0) {
        value = first;
    } else {
        lengthBytes = first & 0x7fU;
        if (lengthBytes < 1 || lengthBytes > 3 ||
            *position + lengthBytes > length) return 0;
        value = 0;
        for (i = 0; i < lengthBytes; i++) value = (value << 8) | data[(*position)++];
    }
    if (*position + value > length) return 0;
    *bodyPosition = *position;
    *bodyLength = value;
    *position += value;
    return 1;
}

static int og_tls_extract_ed25519_certificate(const uint8_t *der, size_t length,
                                              uint8_t publicKey[32],
                                              uint8_t signature[64])
{
    size_t position = 0;
    size_t bodyPosition = 0;
    size_t bodyLength = 0;
    size_t tbsPosition;
    size_t tbsLength;
    size_t tbsEnd;
    size_t algorithmPosition;
    size_t algorithmLength;
    size_t signaturePosition;
    size_t signatureLength;
    uint8_t tag;
    size_t cursor;

    if (!og_tls_der_tlv(der, length, &position, &tag, &bodyLength, &bodyPosition) ||
        tag != 0x30) return 0;
    position = bodyPosition;
    if (!og_tls_der_tlv(der, length, &position, &tag, &tbsLength, &tbsPosition) ||
        tag != 0x30) return 0;
    tbsEnd = position;
    if (!og_tls_der_tlv(der, length, &position, &tag, &algorithmLength,
                        &algorithmPosition) || tag != 0x30) return 0;
    if (!og_tls_der_tlv(der, length, &position, &tag, &signatureLength,
                        &signaturePosition) || tag != 0x03) return 0;
    if (signatureLength < 2 || signatureLength - 1 != 64) return 0;
    memcpy(signature, der + signaturePosition + 1, 64);

    cursor = tbsPosition;
    while (cursor < tbsEnd) {
        size_t fieldPosition;
        size_t fieldLength;
        if (!og_tls_der_tlv(der, tbsEnd, &cursor, &tag, &fieldLength, &fieldPosition)) return 0;
        if (tag == 0x30 && fieldLength >= 8 &&
            der[fieldPosition] == 0x30 && der[fieldPosition + 1] == 0x05 &&
            der[fieldPosition + 2] == 0x06 && der[fieldPosition + 3] == 0x03 &&
            der[fieldPosition + 4] == 0x2b && der[fieldPosition + 5] == 0x65 &&
            der[fieldPosition + 6] == 0x70) {
            size_t inner = fieldPosition + 7;
            size_t keyPosition;
            size_t keyLength;
            if (!og_tls_der_tlv(der, fieldPosition + fieldLength, &inner, &tag,
                                &keyLength, &keyPosition) || tag != 0x03) return 0;
            if (keyLength != 33) return 0;
            memcpy(publicKey, der + keyPosition + 1, 32);
            return 1;
        }
    }
    return 0;
}

static int og_tls_parse_x509(const uint8_t *data, size_t length, X509 **certificate)
{
    const unsigned char *cursor = data;
    X509 *value = d2i_X509(NULL, &cursor, (long)length);
    if (value == NULL || cursor != data + length) {
        X509_free(value);
        return 0;
    }
    *certificate = value;
    return 1;
}

static int og_tls_process_certificate(OGCoreTLS *tls, const OGCoreTLSConfig *config,
                                      OGCoreTLSResult *result,
                                      const uint8_t *message, size_t messageLength,
                                      int tls13,
                                      uint8_t **leafOut, size_t *leafLengthOut)
{
    const uint8_t *body = message + 4;
    size_t bodyLength = messageLength;
    size_t contextLength;
    size_t certificateListLength;
    const uint8_t *cursor;
    const uint8_t *certificateEnd;
    const uint8_t *certificatePointers[16];
    size_t certificateLengths[16];
    uint32_t certificateCount = 0;
    uint8_t *leaf = NULL;
    size_t leafLength = 0;
    int status = 0;
    unsigned int digestLength = 0;

    *leafOut = NULL;
    *leafLengthOut = 0;
    if (tls13) {
        if (bodyLength < 4) return OGCoreTLSStatusProtocol;
        contextLength = body[0];
        if (1 + contextLength + 3 > bodyLength) return OGCoreTLSStatusProtocol;
        certificateListLength = og_read_u24(body + 1 + contextLength);
        if (1 + contextLength + 3 + certificateListLength != bodyLength) {
            return OGCoreTLSStatusProtocol;
        }
        cursor = body + 1 + contextLength + 3;
    } else {
        if (bodyLength < 3) return OGCoreTLSStatusProtocol;
        certificateListLength = og_read_u24(body);
        if (3 + certificateListLength != bodyLength) return OGCoreTLSStatusProtocol;
        cursor = body + 3;
    }
    certificateEnd = cursor + certificateListLength;
    while (cursor < certificateEnd) {
        size_t length;
        size_t extensionLength = 0;
        if (cursor + 3 > certificateEnd) return OGCoreTLSStatusProtocol;
        length = og_read_u24(cursor);
        cursor += 3;
        if (cursor + length > certificateEnd) return OGCoreTLSStatusProtocol;
        if (certificateCount < 16) {
            certificatePointers[certificateCount] = cursor;
            certificateLengths[certificateCount] = length;
            certificateCount++;
        }
        cursor += length;
        if (tls13) {
            if (cursor + 2 > certificateEnd) return OGCoreTLSStatusProtocol;
            extensionLength = og_read_u16(cursor);
            cursor += 2;
            if (cursor + extensionLength > certificateEnd) return OGCoreTLSStatusProtocol;
            cursor += extensionLength;
        }
    }
    if (cursor != certificateEnd || certificateCount == 0) return OGCoreTLSStatusProtocol;
    leafLength = certificateLengths[0];
    leaf = (uint8_t *)malloc(leafLength != 0 ? leafLength : 1);
    if (leaf == NULL) return OGCoreTLSStatusInternal;
    memcpy(leaf, certificatePointers[0], leafLength);

    if (EVP_Digest(leaf, leafLength, result->certificateHash, &digestLength,
                   EVP_sha256(), NULL) != 1) {
        free(leaf);
        return OGCoreTLSStatusInternal;
    }
    result->hasCertificateHash = 1;

    if (config->pinnedPublicKey != NULL) {
        X509 *certificate = NULL;
        EVP_PKEY *publicKey;
        unsigned char *der = NULL;
        int derLength;
        int match = 0;
        if (!og_tls_parse_x509(leaf, leafLength, &certificate)) {
            free(leaf);
            return OGCoreTLSStatusCertificate;
        }
        publicKey = X509_get_pubkey(certificate);
        if (publicKey != NULL) {
            derLength = i2d_PUBKEY(publicKey, &der);
            if (derLength > 0) {
                match = OGCoreTLSIdentityMatches(config->pinnedPublicKey, der,
                                                 (unsigned int)derLength);
            }
        }
        EVP_PKEY_free(publicKey);
        OPENSSL_free(der);
        X509_free(certificate);
        result->verifyError = match ? 0 : 28;
        result->verified = match;
        if (!match) {
            result->status = OGCoreTLSStatusCertificate;
            free(leaf);
            return OGCoreTLSStatusCertificate;
        }
    } else if (config->realityPublicKey != NULL) {
        uint8_t publicKey[32];
        uint8_t signature[64];
        uint8_t expected[64];
        size_t expectedLength = 0;
        if (!og_tls_extract_ed25519_certificate(leaf, leafLength, publicKey, signature) ||
            !og_tls_hmac(EVP_sha512(), tls->authKey, 32, publicKey, 32,
                         expected, &expectedLength) ||
            expectedLength != 64 || CRYPTO_memcmp(expected, signature, 64) != 0) {
            result->status = OGCoreTLSStatusReality;
            free(leaf);
            return OGCoreTLSStatusReality;
        }
        result->verified = 1;
        result->verifyError = 0;
    } else {
        X509 *certificates[16];
        STACK_OF(X509) *chain = sk_X509_new_null();
        X509_STORE *temporaryStore = NULL;
        X509_STORE *store = NULL;
        X509_STORE_CTX *storeContext = NULL;
        uint32_t i;
        int verified = 0;
        int verifyError = 62;
        const char *host = config->sni != NULL ? config->sni : "";

        memset(certificates, 0, sizeof(certificates));
        if (chain == NULL) {
            free(leaf);
            return OGCoreTLSStatusInternal;
        }
        for (i = 0; i < certificateCount; i++) {
            if (!og_tls_parse_x509(certificatePointers[i], certificateLengths[i],
                                   &certificates[i])) {
                status = OGCoreTLSStatusProtocol;
                goto verify_done;
            }
        }
        if (config->trust != NULL) {
            store = *(X509_STORE **)config->trust;
        } else {
            temporaryStore = X509_STORE_new();
            store = temporaryStore;
        }
        if (store == NULL) { status = OGCoreTLSStatusInternal; goto verify_done; }
        for (i = 1; i < certificateCount; i++) {
            if (sk_X509_push(chain, certificates[i]) == 0) {
                status = OGCoreTLSStatusInternal;
                goto verify_done;
            }
            certificates[i] = NULL;
        }
        storeContext = X509_STORE_CTX_new();
        if (storeContext == NULL) { status = OGCoreTLSStatusInternal; goto verify_done; }
        if (X509_STORE_CTX_init(storeContext, store, certificates[0], chain) != 1) {
            status = OGCoreTLSStatusInternal;
            goto verify_done;
        }
        X509_STORE_CTX_set_default(storeContext, "ssl_server");
        {
            X509_VERIFY_PARAM *parameter = X509_STORE_CTX_get0_param(storeContext);
            int setResult = 0;
            X509_VERIFY_PARAM_set_hostflags(parameter, 4);
            if (*host != 0) {
                if (og_is_ip_address(host)) {
                    setResult = X509_VERIFY_PARAM_set1_ip_asc(parameter, host);
                } else {
                    setResult = X509_VERIFY_PARAM_set1_host(parameter, host, 0);
                }
            }
            if (*host != 0 && setResult == 1) {
                int verify = X509_verify_cert(storeContext);
                verified = verify == 1;
                verifyError = verified ? 0 : X509_STORE_CTX_get_error(storeContext);
            } else {
                verified = 0;
                verifyError = 62;
            }
        }
        result->verified = verified;
        result->verifyError = verifyError;
        if (!verified && !config->allowInsecure) {
            status = OGCoreTLSStatusCertificate;
        }

verify_done:
        X509_STORE_CTX_free(storeContext);
        X509_STORE_free(temporaryStore);
        sk_X509_pop_free(chain, X509_free);
        for (i = 0; i < 16; i++) X509_free(certificates[i]);
        if (status != 0) {
            free(leaf);
            return status;
        }
    }

    *leafOut = leaf;
    *leafLengthOut = leafLength;
    return OGCoreTLSStatusOK;
}

static int og_tls_verify_signature(EVP_PKEY *publicKey, uint16_t scheme,
                                   const uint8_t *signature, size_t signatureLength,
                                   const uint8_t *content, size_t contentLength)
{
    const EVP_MD *digest = NULL;
    int expectRsa = 0;
    int expectEc = 0;
    int rsaPss = 0;
    EVP_MD_CTX *context;
    EVP_PKEY_CTX *keyContext = NULL;
    int baseId;
    int result = 0;

    switch (scheme) {
        case 0x0401: digest = EVP_sha256(); expectRsa = 1; break;
        case 0x0501: digest = EVP_sha384(); expectRsa = 1; break;
        case 0x0601: digest = EVP_sha512(); expectRsa = 1; break;
        case 0x0804: digest = EVP_sha256(); expectRsa = 1; rsaPss = 1; break;
        case 0x0805: digest = EVP_sha384(); expectRsa = 1; rsaPss = 1; break;
        case 0x0806: digest = EVP_sha512(); expectRsa = 1; rsaPss = 1; break;
        case 0x0403: digest = EVP_sha256(); expectEc = 1; break;
        case 0x0503: digest = EVP_sha384(); expectEc = 1; break;
        case 0x0603: digest = EVP_sha512(); expectEc = 1; break;
        default: return 0;
    }
    baseId = EVP_PKEY_base_id(publicKey);
    if (expectRsa && baseId != EVP_PKEY_RSA) return 0;
    if (expectEc && baseId != EVP_PKEY_EC) return 0;
    context = EVP_MD_CTX_create();
    if (context == NULL) return 0;
    if (EVP_DigestVerifyInit(context, &keyContext, digest, NULL, publicKey) != 1) goto done;
    if (rsaPss) {
        if (EVP_PKEY_CTX_set_rsa_padding(keyContext, RSA_PKCS1_PSS_PADDING) != 1 ||
            EVP_PKEY_CTX_set_rsa_pss_saltlen(keyContext, -1) != 1 ||
            EVP_PKEY_CTX_set_rsa_mgf1_md(keyContext, digest) != 1) goto done;
    }
    if (EVP_DigestVerifyUpdate(context, content, contentLength) != 1) goto done;
    result = EVP_DigestVerifyFinal(context, signature, signatureLength) == 1;
done:
    EVP_MD_CTX_destroy(context);
    ERR_clear_error();
    return result;
}

static int og_tls_verify_certificate_verify(const uint8_t *leaf, size_t leafLength,
                                            const uint8_t *message, size_t messageLength,
                                            const uint8_t *transcriptHash,
                                            size_t hashLength)
{
    const uint8_t *body = message + 4;
    size_t bodyLength = messageLength;
    uint16_t scheme;
    size_t signatureLength;
    size_t contentLength;
    uint8_t *content;
    X509 *certificate = NULL;
    EVP_PKEY *publicKey = NULL;
    int result = 0;

    if (bodyLength < 4) return 0;
    scheme = og_read_u16(body);
    signatureLength = og_read_u16(body + 2);
    if (signatureLength + 4 != bodyLength) return 0;
    contentLength = 64 + 34 + hashLength;
    content = (uint8_t *)calloc(1, contentLength);
    if (content == NULL) return 0;
    memset(content, 0x20, 64);
    memcpy(content + 64, "TLS 1.3, server CertificateVerify", 34);
    memcpy(content + 98, transcriptHash, hashLength);
    if (og_tls_parse_x509(leaf, leafLength, &certificate)) {
        publicKey = X509_get_pubkey(certificate);
        if (publicKey != NULL) {
            result = og_tls_verify_signature(publicKey, scheme, body + 4,
                                             signatureLength, content, contentLength);
        }
    }
    EVP_PKEY_free(publicKey);
    X509_free(certificate);
    OPENSSL_cleanse(content, contentLength);
    free(content);
    return result;
}

static int og_tls_verify_server_finished(const OGCoreTLSCipherInfo *cipher,
                                         const uint8_t *secret,
                                         const uint8_t *message,
                                         size_t messageLength,
                                         const uint8_t *transcriptHash)
{
    uint8_t finishedKey[48];
    uint8_t expected[48];
    size_t hashLength = og_tls_aead_hash_length(cipher);
    int result = 0;
    if (messageLength != 4 + hashLength) return 0;
    if (!og_tls_hkdf_expand_label(cipher, secret, "finished", NULL, 0,
                                  finishedKey, hashLength)) return 0;
    if (!og_tls_hmac(og_tls_hash_md(cipher), finishedKey, hashLength,
                     transcriptHash, hashLength, expected, NULL)) goto done;
    result = CRYPTO_memcmp(expected, message + 4, hashLength) == 0;
done:
    OPENSSL_cleanse(finishedKey, sizeof(finishedKey));
    OPENSSL_cleanse(expected, sizeof(expected));
    return result;
}

static int og_tls12_parse_server_hello_extensions(const OGCoreTLSHelloPlan *plan,
                                                  const OGCoreTLSConfig *config,
                                                  OGCoreTLSResult *result,
                                                  const uint8_t *message,
                                                  size_t messageLength,
                                                  int *extendedMasterSecret)
{
    const uint8_t *body = message + 4;
    size_t bodyLength = messageLength;
    size_t sessionLength;
    const uint8_t *cursor;
    const uint8_t *end;
    uint16_t extensionsLength;

    *extendedMasterSecret = 0;
    if (bodyLength < 38) return 0;
    if (body[0] != 3 || body[1] != 3) return 0;
    sessionLength = body[34];
    if (35 + sessionLength + 5 > bodyLength) return 0;
    cursor = body + 35 + sessionLength + 3;
    extensionsLength = og_read_u16(cursor);
    cursor += 2;
    if (cursor + extensionsLength != body + bodyLength) return 0;
    end = cursor + extensionsLength;
    while (cursor + 4 <= end) {
        uint16_t type = og_read_u16(cursor);
        uint16_t length = og_read_u16(cursor + 2);
        const uint8_t *data = cursor + 4;
        if (data + length > end) return 0;
        if (type == 16) {
            if (!og_tls_parse_alpn_extension(config, result, data, length)) return 0;
        } else if (type == 23) {
            if (length != 0 || !OGCoreTLSHelloPlanOffersExtension(plan, 23)) return 0;
            *extendedMasterSecret = 1;
        } else if (type == 43) {
            if (length != 2) return 0;
        } else if (type == 22) {
            return 0;
        }
        cursor = data + length;
    }
    return cursor == end;
}

static int og_tls12_process_server_key_exchange(OGHandshake *handshake,
                                                const uint8_t *message,
                                                size_t messageLength,
                                                const uint8_t *leaf,
                                                size_t leafLength,
                                                const uint8_t clientRandom[32],
                                                const uint8_t serverRandom[32])
{
    const uint8_t *body = message + 4;
    size_t bodyLength = messageLength;
    uint16_t group;
    size_t publicKeyLength;
    size_t parametersLength;
    uint16_t scheme;
    size_t signatureLength;
    const uint8_t *signature;
    uint8_t *content;
    size_t contentLength;
    X509 *certificate = NULL;
    EVP_PKEY *publicKey = NULL;
    int verified = 0;

    if (bodyLength < 8) return 0;
    if (body[0] != 3) return 0;
    group = og_read_u16(body + 1);
    publicKeyLength = body[3];
    if (4 + publicKeyLength + 4 > bodyLength) return 0;
    parametersLength = 4 + publicKeyLength;
    scheme = og_read_u16(body + parametersLength);
    signatureLength = og_read_u16(body + parametersLength + 2);
    if (parametersLength + 4 + signatureLength != bodyLength) return 0;
    signature = body + parametersLength + 4;
    if (!OGCoreTLSHelloPlanOffersGroup(&handshake->plan, group) || group == 0x0a0a ||
        !og_tls_plan_offers_signature_algorithm(&handshake->plan, scheme)) {
        return 0;
    }
    contentLength = 64 + parametersLength;
    content = (uint8_t *)malloc(contentLength);
    if (content == NULL) return 0;
    memcpy(content, clientRandom, 32);
    memcpy(content + 32, serverRandom, 32);
    memcpy(content + 64, body, parametersLength);
    if (og_tls_parse_x509(leaf, leafLength, &certificate)) {
        publicKey = X509_get_pubkey(certificate);
        if (publicKey != NULL) {
            verified = og_tls_verify_signature(publicKey, scheme, signature,
                                               signatureLength, content, contentLength);
        } else {
        }
    } else {
    }
    EVP_PKEY_free(publicKey);
    X509_free(certificate);
    free(content);
    if (!verified) return 0;
    if ((group == 0x0017 || group == 0x0018 || group == 0x0019) &&
        !og_tls_generate_ec(handshake, group)) return 0;
    handshake->tls12Group = group;
    return og_tls_compute_shared_secret(handshake, group, body + 4, publicKeyLength,
                                        handshake->sharedSecret,
                                        &handshake->sharedSecretLength);
}

static int og_tls12_sign_certificate_verify(void *keyPointer, uint16_t scheme,
                                            const uint8_t *transcript,
                                            size_t transcriptLength,
                                            uint8_t *signature, size_t capacity,
                                            size_t *signatureLength)
{
    EVP_PKEY *key = (EVP_PKEY *)keyPointer;
    const EVP_MD *digest = NULL;
    int expectRsa = 0;
    int expectEc = 0;
    int rsaPss = 0;
    EVP_MD_CTX *context = NULL;
    EVP_PKEY_CTX *keyContext = NULL;
    size_t outputLength = capacity;
    int result = 0;

    if (key == NULL) return 0;
    switch (scheme) {
        case 0x0401: digest = EVP_sha256(); expectRsa = 1; break;
        case 0x0501: digest = EVP_sha384(); expectRsa = 1; break;
        case 0x0601: digest = EVP_sha512(); expectRsa = 1; break;
        case 0x0804: digest = EVP_sha256(); expectRsa = 1; rsaPss = 1; break;
        case 0x0805: digest = EVP_sha384(); expectRsa = 1; rsaPss = 1; break;
        case 0x0806: digest = EVP_sha512(); expectRsa = 1; rsaPss = 1; break;
        case 0x0403: digest = EVP_sha256(); expectEc = 1; break;
        case 0x0503: digest = EVP_sha384(); expectEc = 1; break;
        case 0x0603: digest = EVP_sha512(); expectEc = 1; break;
        default: return 0;
    }
    if (expectRsa && EVP_PKEY_base_id(key) != EVP_PKEY_RSA) return 0;
    if (expectEc && EVP_PKEY_base_id(key) != EVP_PKEY_EC) return 0;
    context = EVP_MD_CTX_create();
    if (context == NULL) return 0;
    if (EVP_DigestSignInit(context, &keyContext, digest, NULL, key) != 1) goto done;
    if (rsaPss) {
        if (EVP_PKEY_CTX_set_rsa_padding(keyContext, RSA_PKCS1_PSS_PADDING) != 1 ||
            EVP_PKEY_CTX_set_rsa_pss_saltlen(keyContext, -1) != 1 ||
            EVP_PKEY_CTX_set_rsa_mgf1_md(keyContext, digest) != 1) goto done;
    }
    if (EVP_DigestSignUpdate(context, transcript, transcriptLength) != 1) goto done;
    if (EVP_DigestSignFinal(context, signature, &outputLength) != 1) goto done;
    if (outputLength > capacity) goto done;
    *signatureLength = outputLength;
    result = 1;
done:
    EVP_MD_CTX_destroy(context);
    ERR_clear_error();
    return result;
}

static int og_tls12_process_certificate_request(const OGCoreTLSConfig *config,
                                                const uint8_t *message,
                                                size_t messageLength,
                                                uint16_t *schemeOut,
                                                int *acceptedOut)
{
    const uint8_t *body = message + 4;
    size_t bodyLength = messageLength;
    size_t certificatesLength;
    size_t algorithmsLength;
    size_t authoritiesLength;
    size_t cursor = 0;
    size_t i;
    *schemeOut = 0;
    *acceptedOut = 0;
    if (bodyLength < 1) return 0;
    certificatesLength = body[cursor++];
    if (cursor + certificatesLength > bodyLength) return 0;
    cursor += certificatesLength;
    if (cursor + 2 > bodyLength) return 0;
    algorithmsLength = og_read_u16(body + cursor);
    cursor += 2;
    if (cursor + algorithmsLength > bodyLength) return 0;
    if (config->clientKey != NULL) {
        uint16_t scheme = OGCoreTLSIdentityScheme(config->clientKey);
        *schemeOut = scheme;
        for (i = 0; i + 2 <= algorithmsLength; i += 2) {
            if (og_read_u16(body + cursor + i) == scheme) {
                *acceptedOut = 1;
                break;
            }
        }
    }
    cursor += algorithmsLength;
    if (cursor + 2 > bodyLength) return 0;
    authoritiesLength = og_read_u16(body + cursor);
    cursor += 2;
    if (cursor + authoritiesLength != bodyLength) return 0;
    return 1;
}

static int og_tls12_derive_master_secret(OGHandshake *handshake,
                                         const OGCoreTLSCipherInfo *cipher,
                                         int extendedMasterSecret,
                                         uint8_t master[48])
{
    if (extendedMasterSecret) {
        uint8_t transcriptHash[48];
        size_t hashLength = og_tls12_hash_length(cipher);
        if (!og_tls12_transcript_hash(cipher, handshake->transcript.data,
                                      handshake->transcript.len, transcriptHash)) return 0;
        if (!og_tls12_prf(cipher, handshake->sharedSecret,
                          handshake->sharedSecretLength, "extended master secret",
                          transcriptHash, hashLength, master, 48)) return 0;
    } else {
        uint8_t seed[64];
        memcpy(seed, handshake->clientRandom, 32);
        memcpy(seed + 32, handshake->serverRandom, 32);
        if (!og_tls12_prf(cipher, handshake->sharedSecret,
                          handshake->sharedSecretLength, "master secret", seed, 64,
                          master, 48)) return 0;
    }
    return 1;
}

static int og_tls12_derive_keys(const OGCoreTLSCipherInfo *cipher,
                                const uint8_t master[48],
                                const uint8_t clientRandom[32],
                                const uint8_t serverRandom[32],
                                uint8_t clientKey[32], uint8_t serverKey[32],
                                uint8_t clientIV[16], uint8_t serverIV[16],
                                uint8_t clientMAC[48], uint8_t serverMAC[48],
                                size_t *macKeyLength)
{
    uint8_t block[160];
    uint8_t seed[64];
    size_t keyLength = cipher->keyLength;
    size_t ivLength = og_tls12_iv_length(cipher);
    size_t macLength = cipher->mode == 3 ? cipher->hashLength : 0;
    size_t needed;
    size_t offset = 0;
    if (macLength > 48) return 0;
    needed = 2 * macLength + 2 * keyLength + 2 * ivLength;
    if (needed > sizeof(block)) return 0;
    memcpy(seed, serverRandom, 32);
    memcpy(seed + 32, clientRandom, 32);
    if (!og_tls12_prf(cipher, master, 48, "key expansion", seed, sizeof(seed),
                      block, needed)) return 0;
    if (macLength != 0) {
        memcpy(clientMAC, block + offset, macLength);
        offset += macLength;
        memcpy(serverMAC, block + offset, macLength);
        offset += macLength;
    }
    memcpy(clientKey, block + offset, keyLength);
    offset += keyLength;
    memcpy(serverKey, block + offset, keyLength);
    offset += keyLength;
    memcpy(clientIV, block + offset, ivLength);
    offset += ivLength;
    memcpy(serverIV, block + offset, ivLength);
    *macKeyLength = macLength;
    OPENSSL_cleanse(block, sizeof(block));
    OPENSSL_cleanse(seed, sizeof(seed));
    return 1;
}

static int og_tls12_handshake(OGHandshake *handshake, OGCoreTLS *tls,
                              const OGCoreTLSConfig *config, OGCoreTLSResult *result,
                              const OGCoreTLSCipherInfo *cipher,
                              const uint8_t *serverHelloMessage,
                              size_t serverHelloMessageLength,
                              uint64_t deadline)
{
    uint8_t *leaf = NULL;
    size_t leafLength = 0;
    uint8_t masterSecret[48];
    uint8_t clientKey[32], serverKey[32], clientIV[16], serverIV[16];
    uint8_t clientMAC[48], serverMAC[48];
    size_t macKeyLength = 0;
    uint8_t transcriptHash[48];
    size_t hashLength = og_tls12_hash_length(cipher);
    int extendedMasterSecret = 0;
    int certificateSeen = 0;
    int certificateRequested = 0;
    uint16_t clientScheme = 0;
    int clientSchemeAccepted = 0;
    int sendClientCertificate = 0;
    int serverHelloDone = 0;
    int serverKeyExchangeSeen = 0;
    int rsaKeyExchange = (cipher->flags & 0x100U) != 0;
    uint8_t premaster[48];
    uint8_t rsaEncryptedPremaster[512];
    size_t rsaEncryptedLength = 0;
    int status = OGCoreTLSStatusInternal;

    memcpy(handshake->serverRandom, serverHelloMessage + 6, 32);
    if (!og_tls12_parse_server_hello_extensions(&handshake->plan, config, result,
                                                serverHelloMessage,
                                                serverHelloMessageLength,
                                                &extendedMasterSecret)) {
        return OGCoreTLSStatusProtocol;
    }

    while (!serverHelloDone) {
        uint8_t messageType = 0;
        const uint8_t *message = NULL;
        size_t messageLength = 0;
        int readResult = og_tls_read_handshake_message(tls, deadline, &messageType,
                                                       &message, &messageLength);
        if (readResult <= 0) {
            if (tls->alertSeen) status = OGCoreTLSStatusAlert;
            else if (readResult == -2) status = OGCoreTLSStatusTimeout;
            else status = OGCoreTLSStatusClosed;
            goto done;
        }
        if (messageType == 11) {
            if (certificateSeen) { status = OGCoreTLSStatusProtocol; goto done; }
            status = og_tls_process_certificate(tls, config, result, message,
                                                messageLength, 0, &leaf, &leafLength);
            if (status != OGCoreTLSStatusOK) goto done;
            certificateSeen = 1;
        } else if (messageType == 12) {
            if (rsaKeyExchange || !certificateSeen ||
                !og_tls12_process_server_key_exchange(handshake, message, messageLength,
                                                      leaf, leafLength,
                                                      handshake->clientRandom,
                                                      handshake->serverRandom)) {
                status = OGCoreTLSStatusCertificate;
                goto done;
            }
            serverKeyExchangeSeen = 1;
        } else if (messageType == 13) {
            if (!og_tls12_process_certificate_request(config, message, messageLength,
                                                      &clientScheme,
                                                      &clientSchemeAccepted)) {
                status = OGCoreTLSStatusProtocol;
                goto done;
            }
            certificateRequested = 1;
        } else if (messageType == 14) {
            if (messageLength != 0) { status = OGCoreTLSStatusProtocol; goto done; }
            serverHelloDone = 1;
        } else if (messageType == 22) {
            /* CertificateStatus is included in the transcript */
        } else {
            status = OGCoreTLSStatusProtocol;
            goto done;
        }
        og_buf_bytes(&handshake->transcript, message, 4 + messageLength);
        og_tls_handshake_consume(tls, 4 + messageLength);
        if (handshake->transcript.failed) {
            status = OGCoreTLSStatusInternal;
            goto done;
        }
    }

    if (!certificateSeen) {
        status = OGCoreTLSStatusProtocol;
        goto done;
    }
    if (rsaKeyExchange) {
        X509 *certificate = NULL;
        EVP_PKEY *publicKey = NULL;
        EVP_PKEY_CTX *keyContext = NULL;
        size_t encryptedLength = sizeof(rsaEncryptedPremaster);
        premaster[0] = 3;
        premaster[1] = 3;
        if (RAND_bytes(premaster + 2, 46) != 1 ||
            !og_tls_parse_x509(leaf, leafLength, &certificate)) {
            status = OGCoreTLSStatusInternal;
            goto done;
        }
        publicKey = X509_get_pubkey(certificate);
        if (publicKey == NULL || EVP_PKEY_base_id(publicKey) != EVP_PKEY_RSA) {
            EVP_PKEY_free(publicKey);
            X509_free(certificate);
            status = OGCoreTLSStatusCertificate;
            goto done;
        }
        keyContext = EVP_PKEY_CTX_new(publicKey, NULL);
        if (keyContext == NULL ||
            EVP_PKEY_encrypt_init(keyContext) != 1 ||
            EVP_PKEY_CTX_set_rsa_padding(keyContext, RSA_PKCS1_PADDING) != 1 ||
            EVP_PKEY_encrypt(keyContext, rsaEncryptedPremaster, &encryptedLength,
                             premaster, 48) != 1) {
            EVP_PKEY_CTX_free(keyContext);
            EVP_PKEY_free(publicKey);
            X509_free(certificate);
            status = OGCoreTLSStatusCertificate;
            goto done;
        }
        rsaEncryptedLength = encryptedLength;
        EVP_PKEY_CTX_free(keyContext);
        EVP_PKEY_free(publicKey);
        X509_free(certificate);
        memcpy(handshake->sharedSecret, premaster, 48);
        handshake->sharedSecretLength = 48;
    } else if (!serverKeyExchangeSeen || handshake->sharedSecretLength == 0) {
        status = OGCoreTLSStatusProtocol;
        goto done;
    }

    if (certificateRequested) {
        uint8_t certificateMessage[4 + 3 + 3 + 16384];
        size_t certificateLength = 0;
        size_t messageLength;
        sendClientCertificate = clientSchemeAccepted && config->clientKey != NULL &&
                                config->clientCertificate != NULL &&
                                config->clientCertificateLength != 0;
        certificateMessage[0] = 11;
        if (sendClientCertificate) {
            certificateLength = 3 + config->clientCertificateLength;
            if (certificateLength > 0xffffffU ||
                4 + 3 + certificateLength > sizeof(certificateMessage)) {
                status = OGCoreTLSStatusInternal;
                goto done;
            }
            certificateMessage[1] = (uint8_t)((3 + certificateLength) >> 16);
            certificateMessage[2] = (uint8_t)((3 + certificateLength) >> 8);
            certificateMessage[3] = (uint8_t)(3 + certificateLength);
            certificateMessage[4] = (uint8_t)(certificateLength >> 16);
            certificateMessage[5] = (uint8_t)(certificateLength >> 8);
            certificateMessage[6] = (uint8_t)certificateLength;
            certificateMessage[7] = (uint8_t)(config->clientCertificateLength >> 16);
            certificateMessage[8] = (uint8_t)(config->clientCertificateLength >> 8);
            certificateMessage[9] = (uint8_t)config->clientCertificateLength;
            memcpy(certificateMessage + 10, config->clientCertificate,
                   config->clientCertificateLength);
            messageLength = 10 + config->clientCertificateLength;
        } else {
            certificateMessage[1] = 0;
            certificateMessage[2] = 0;
            certificateMessage[3] = 3;
            certificateMessage[4] = 0;
            certificateMessage[5] = 0;
            certificateMessage[6] = 0;
            messageLength = 7;
        }
        if (og_tls_send_handshake(tls, certificateMessage, messageLength,
                                  deadline, 3) != 1) {
            status = OGCoreTLSStatusTimeout;
            goto done;
        }
        og_buf_bytes(&handshake->transcript, certificateMessage, messageLength);
    }

    {
        uint8_t clientKeyExchange[4 + 2 + 512];
        size_t exchangeLength;
        if (rsaKeyExchange) {
            size_t bodyLength = 2 + rsaEncryptedLength;
            if (rsaEncryptedLength == 0 || bodyLength > 0xffffffU ||
                bodyLength + 4 > sizeof(clientKeyExchange)) {
                status = OGCoreTLSStatusInternal;
                goto done;
            }
            clientKeyExchange[0] = 16;
            clientKeyExchange[1] = (uint8_t)(bodyLength >> 16);
            clientKeyExchange[2] = (uint8_t)(bodyLength >> 8);
            clientKeyExchange[3] = (uint8_t)bodyLength;
            clientKeyExchange[4] = (uint8_t)(rsaEncryptedLength >> 8);
            clientKeyExchange[5] = (uint8_t)rsaEncryptedLength;
            memcpy(clientKeyExchange + 6, rsaEncryptedPremaster, rsaEncryptedLength);
            exchangeLength = 4 + bodyLength;
        } else {
            const uint8_t *clientPublic;
            size_t publicLength;
            size_t bodyLength;
            if (handshake->tls12Group == 0x001d) {
                clientPublic = handshake->x25519Public;
                publicLength = 32;
            } else {
                clientPublic = handshake->ecPublic;
                publicLength = handshake->ecPublicLength;
            }
            if (publicLength == 0 || publicLength > 255) {
                status = OGCoreTLSStatusInternal;
                goto done;
            }
            bodyLength = 1 + publicLength;
            clientKeyExchange[0] = 16;
            clientKeyExchange[1] = (uint8_t)(bodyLength >> 16);
            clientKeyExchange[2] = (uint8_t)(bodyLength >> 8);
            clientKeyExchange[3] = (uint8_t)bodyLength;
            clientKeyExchange[4] = (uint8_t)publicLength;
            memcpy(clientKeyExchange + 5, clientPublic, publicLength);
            exchangeLength = 4 + bodyLength;
        }
        if (og_tls_send_handshake(tls, clientKeyExchange, exchangeLength,
                                  deadline, 3) != 1) {
            status = OGCoreTLSStatusTimeout;
            goto done;
        }
        og_buf_bytes(&handshake->transcript, clientKeyExchange, exchangeLength);
        if (handshake->transcript.failed) {
            status = OGCoreTLSStatusInternal;
            goto done;
        }
    }

    if (!og_tls12_derive_master_secret(handshake, cipher, extendedMasterSecret,
                                       masterSecret) ||
        !og_tls12_derive_keys(cipher, masterSecret, handshake->clientRandom,
                              handshake->serverRandom, clientKey, serverKey,
                              clientIV, serverIV, clientMAC, serverMAC,
                              &macKeyLength)) {
        status = OGCoreTLSStatusInternal;
        goto done;
    }

    if (sendClientCertificate) {
        uint8_t signature[2048];
        uint8_t certificateVerify[4 + 4 + 2048];
        size_t signatureLength = 0;
        size_t messageLength;
        if (!og_tls12_sign_certificate_verify(config->clientKey, clientScheme,
                                              handshake->transcript.data,
                                              handshake->transcript.len,
                                              signature, sizeof(signature),
                                              &signatureLength)) {
            status = OGCoreTLSStatusCertificate;
            goto done;
        }
        certificateVerify[0] = 15;
        messageLength = 4 + signatureLength;
        certificateVerify[1] = (uint8_t)(messageLength >> 16);
        certificateVerify[2] = (uint8_t)(messageLength >> 8);
        certificateVerify[3] = (uint8_t)messageLength;
        certificateVerify[4] = (uint8_t)(clientScheme >> 8);
        certificateVerify[5] = (uint8_t)clientScheme;
        certificateVerify[6] = (uint8_t)(signatureLength >> 8);
        certificateVerify[7] = (uint8_t)signatureLength;
        memcpy(certificateVerify + 8, signature, signatureLength);
        if (og_tls_send_handshake(tls, certificateVerify, 4 + messageLength,
                                  deadline, 3) != 1) {
            status = OGCoreTLSStatusTimeout;
            goto done;
        }
        og_buf_bytes(&handshake->transcript, certificateVerify, 4 + messageLength);
    }

    {
        uint8_t verifyData[12];
        uint8_t finishedMessage[16];
        uint8_t changeCipherSpec = 1;
        if (!og_tls12_transcript_hash(cipher, handshake->transcript.data,
                                      handshake->transcript.len, transcriptHash) ||
            !og_tls12_prf(cipher, masterSecret, 48, "client finished",
                          transcriptHash, hashLength, verifyData, 12)) {
            status = OGCoreTLSStatusInternal;
            goto done;
        }
        if (og_tls_send_record(tls, 20, 3, &changeCipherSpec, 1, deadline) != 1) {
            status = OGCoreTLSStatusTimeout;
            goto done;
        }
        if (!og_tls12_crypto_install(&tls->send, cipher, clientKey,
                                     cipher->keyLength, clientIV,
                                     og_tls12_iv_length(cipher), clientMAC,
                                     macKeyLength)) {
            status = OGCoreTLSStatusInternal;
            goto done;
        }
        finishedMessage[0] = 20;
        finishedMessage[1] = 0;
        finishedMessage[2] = 0;
        finishedMessage[3] = 12;
        memcpy(finishedMessage + 4, verifyData, 12);
        if (og_tls_send_handshake(tls, finishedMessage, sizeof(finishedMessage),
                                  deadline, 3) != 1) {
            status = OGCoreTLSStatusTimeout;
            goto done;
        }
        og_buf_bytes(&handshake->transcript, finishedMessage, sizeof(finishedMessage));
        if (handshake->transcript.failed) {
            status = OGCoreTLSStatusInternal;
            goto done;
        }
    }

    for (;;) {
        uint8_t recordType = 0;
        const uint8_t *payload = NULL;
        size_t payloadLength = 0;
        int readResult = og_tls_take_record(tls, deadline, 1, &recordType,
                                            &payload, &payloadLength);
        if (readResult <= 0) {
            status = readResult == 0 ? OGCoreTLSStatusClosed : OGCoreTLSStatusTimeout;
            goto done;
        }
        if (recordType == 20) {
            if (!og_tls12_crypto_install(&tls->recv, cipher, serverKey,
                                         cipher->keyLength, serverIV,
                                         og_tls12_iv_length(cipher), serverMAC,
                                         macKeyLength)) {
                status = OGCoreTLSStatusInternal;
                goto done;
            }
            break;
        }
        if (recordType == 21) {
            og_tls_handle_alert(tls, payload, payloadLength);
            status = tls->alertSeen ? OGCoreTLSStatusAlert : OGCoreTLSStatusProtocol;
            goto done;
        }
        if (recordType == 22) {
            if (!og_tls_handshake_append(tls, payload, payloadLength)) {
                status = OGCoreTLSStatusInternal;
                goto done;
            }
            for (;;) {
                size_t available = tls->hsLength - tls->hsOffset;
                size_t ticketLength;
                if (available < 4) break;
                ticketLength = og_read_u24(tls->hs + tls->hsOffset + 1);
                if (ticketLength > OG_TLS_HANDSHAKE_LIMIT) {
                    status = OGCoreTLSStatusProtocol;
                    goto done;
                }
                if (available < 4 + ticketLength) break;
                if (tls->hs[tls->hsOffset] != 4) {
                    status = OGCoreTLSStatusProtocol;
                    goto done;
                }
                og_buf_bytes(&handshake->transcript,
                             tls->hs + tls->hsOffset, 4 + ticketLength);
                og_tls_handshake_consume(tls, 4 + ticketLength);
            }
            continue;
        }
        status = OGCoreTLSStatusProtocol;
        goto done;
    }

    {
        uint8_t messageType = 0;
        const uint8_t *message = NULL;
        size_t messageLength = 0;
        int readResult = og_tls_read_handshake_message(tls, deadline, &messageType,
                                                       &message, &messageLength);
        uint8_t verifyData[12];
        if (readResult <= 0) {
            if (tls->alertSeen) status = OGCoreTLSStatusAlert;
            else if (readResult == -2) status = OGCoreTLSStatusTimeout;
            else status = OGCoreTLSStatusClosed;
            goto done;
        }
        if (messageType != 20 || messageLength != 12 ||
            !og_tls12_transcript_hash(cipher, handshake->transcript.data,
                                      handshake->transcript.len, transcriptHash) ||
            !og_tls12_prf(cipher, masterSecret, 48, "server finished",
                          transcriptHash, hashLength, verifyData, 12) ||
            CRYPTO_memcmp(verifyData, message + 4, 12) != 0) {
            status = OGCoreTLSStatusProtocol;
            goto done;
        }
        og_buf_bytes(&handshake->transcript, message, 4 + messageLength);
        og_tls_handshake_consume(tls, 4 + messageLength);
    }

    tls->version = 0x0303;
    tls->cipher = cipher;
    result->version = 0x0303;
    result->cipher = cipher->id;
    result->status = OGCoreTLSStatusOK;
    tls->handshakeComplete = 1;
    tls->deadlineMs = 0;
    status = OGCoreTLSStatusOK;

done:
    OPENSSL_cleanse(masterSecret, sizeof(masterSecret));
    OPENSSL_cleanse(clientKey, sizeof(clientKey));
    OPENSSL_cleanse(serverKey, sizeof(serverKey));
    OPENSSL_cleanse(clientIV, sizeof(clientIV));
    OPENSSL_cleanse(serverIV, sizeof(serverIV));
    OPENSSL_cleanse(clientMAC, sizeof(clientMAC));
    OPENSSL_cleanse(serverMAC, sizeof(serverMAC));
    OPENSSL_cleanse(premaster, sizeof(premaster));
    OPENSSL_cleanse(rsaEncryptedPremaster, sizeof(rsaEncryptedPremaster));
    free(leaf);
    return status;
}

static int og_tls_decompress_certificate(const OGCoreTLSHelloPlan *plan,
                                         const uint8_t *body, size_t bodyLength,
                                         uint8_t **output, size_t *outputLength)
{
    uint16_t algorithm;
    uint32_t uncompressedLength;
    uint32_t compressedLength;
    uint32_t i;
    int offered = 0;
    uint8_t *buffer;

    *output = NULL;
    *outputLength = 0;
    if (bodyLength < 8) return 0;
    algorithm = og_read_u16(body);
    uncompressedLength = og_read_u24(body + 2);
    compressedLength = og_read_u24(body + 5);
    if ((size_t)compressedLength + 8 != bodyLength) return 0;
    if (uncompressedLength == 0 || uncompressedLength > 0x40000U) return 0;
    for (i = 0; i < plan->certificateCompressionCount && i < 4; i++) {
        if (plan->certificateCompressionAlgorithms[i] == algorithm) {
            offered = 1;
            break;
        }
    }
    if (!offered) return 0;
    if (algorithm != 1 && algorithm != 2) return 0;
    buffer = (uint8_t *)malloc(uncompressedLength);
    if (buffer == NULL) return 0;
    if (algorithm == 1) {
        uLongf destinationLength = (uLongf)uncompressedLength;
        if (uncompress(buffer, &destinationLength, body + 8,
                       (uLong)compressedLength) != Z_OK ||
            destinationLength != (uLongf)uncompressedLength) {
            free(buffer);
            return 0;
        }
    } else {
        if (!OGCoreBrotliDecode(body + 8, compressedLength, buffer,
                                uncompressedLength)) {
            free(buffer);
            return 0;
        }
    }
    *output = buffer;
    *outputLength = uncompressedLength;
    return 1;
}

static int og_tls_handshake(OGCoreTLS *tls, const OGCoreTLSConfig *config,
                            OGCoreTLSResult *result, int profile, uint64_t deadline)
{
    OGHandshake handshake;
    unsigned char *hello = NULL;
    unsigned int helloLength = 0;
    int sessionIdOffset = 0;
    const OGCoreTLSCipherInfo *cipher = NULL;
    uint16_t selectedGroup = 0;
    uint8_t *leaf = NULL;
    size_t leafLength = 0;
    int status = OGCoreTLSStatusInternal;
    int hrrCount = 0;
    int certificateSeen = 0;
    int stage = 0;
    int gotFinished = 0;

    memset(&handshake, 0, sizeof(handshake));
    if (!OGCoreTLSHelloPlanCreate(&handshake.plan, (unsigned int)profile)) {
        return OGCoreTLSStatusInternal;
    }
    if (!og_tls_handshake_prepare(&handshake, config)) {
        og_tls_handshake_clear(&handshake);
        return config->realityPublicKey != NULL ? OGCoreTLSStatusReality :
               OGCoreTLSStatusInternal;
    }
    if (handshake.reality) {
        memcpy(tls->authKey, handshake.authKey, 32);
        tls->reality = 1;
    }
    memcpy(tls->clientRandom, handshake.clientRandom, 32);

    hello = og_tls_build_hello(&handshake, config, 0, NULL, 0, NULL, 0,
                               &helloLength, &sessionIdOffset);
    if (hello == NULL) {
        status = OGCoreTLSStatusInternal;
        goto done;
    }
    if (og_tls_send_handshake(tls, hello, helloLength, deadline, 1) != 1) {
        uint64_t now = 0;
        if (deadline != 0 && og_tls_now_milliseconds(&now) && now >= deadline) {
            status = OGCoreTLSStatusTimeout;
        } else {
            status = OGCoreTLSStatusClosed;
        }
        free(hello);
        goto done;
    }
    if (!og_buf_reserve(&handshake.transcript, helloLength + 4)) {
        free(hello);
        status = OGCoreTLSStatusInternal;
        goto done;
    }
    og_buf_bytes(&handshake.transcript, hello, helloLength);
    free(hello);
    hello = NULL;

    for (;;) {
        uint8_t messageType = 0;
        const uint8_t *message = NULL;
        size_t messageLength = 0;
        int readResult = og_tls_read_handshake_message(tls, deadline, &messageType,
                                                       &message, &messageLength);
        uint16_t cipherId = 0;
        int isHelloRetry = 0;
        uint16_t hrrGroup = 0;
        const uint8_t *serverKey = NULL;
        size_t serverKeyLength = 0;
        const uint8_t *sessionId = NULL;
        size_t sessionIdLength = 0;
        const uint8_t *cookie = NULL;
        size_t cookieLength = 0;
        uint16_t selectedVersion = 0;

        if (readResult <= 0) {
            if (tls->alertSeen) status = OGCoreTLSStatusAlert;
            else if (readResult == -2 || tls->eof) status = OGCoreTLSStatusTimeout;
            else status = OGCoreTLSStatusClosed;
            goto done;
        }
        if (messageType != 2) {
            status = OGCoreTLSStatusProtocol;
            goto done;
        }
        if (!og_tls_parse_server_hello(message, messageLength, &cipherId,
                                       &isHelloRetry, &hrrGroup, &selectedGroup,
                                       &serverKey, &serverKeyLength, &sessionId,
                                       &sessionIdLength, &cookie, &cookieLength,
                                       &selectedVersion)) {
            status = OGCoreTLSStatusProtocol;
            goto done;
        }
        if (isHelloRetry) {
            if (selectedVersion != 0x0304) {
                status = OGCoreTLSStatusProtocol;
                goto done;
            }
            if (!og_tls_session_id_matches(&handshake, sessionId, sessionIdLength)) {
                status = OGCoreTLSStatusProtocol;
                goto done;
            }
            uint8_t overrideData[VL_MLKEM_PUBLIC_BYTES + 64];
            uint8_t cookieCopy[1024];
            const uint8_t *overrideKey = NULL;
            const OGCoreTLSCipherInfo *hrrCipher = og_tls_cipher_info(cipherId);
            uint8_t ch1Hash[48];
            size_t ch1HashLength;
            uint32_t overrideLength = 0;
            uint32_t cookieCopyLength = 0;
            if (++hrrCount > 1 || !OGCoreTLSHelloPlanOffersGroup(&handshake.plan, hrrGroup) ||
                hrrGroup == 0x0a0a || hrrCipher == NULL ||
                (hrrCipher->flags & 1U) == 0 ||
                !OGCoreTLSHelloPlanOffersCipher(&handshake.plan, cipherId)) {
                status = OGCoreTLSStatusProtocol;
                goto done;
            }
            ch1HashLength = og_tls_aead_hash_length(hrrCipher);
            if (!og_tls_hash(hrrCipher, handshake.transcript.data,
                             handshake.transcript.len, ch1Hash)) {
                status = OGCoreTLSStatusInternal;
                goto done;
            }
            og_buf_free(&handshake.transcript);
            og_buf_u8(&handshake.transcript, 254);
            og_buf_u24(&handshake.transcript, (uint32_t)ch1HashLength);
            og_buf_bytes(&handshake.transcript, ch1Hash, ch1HashLength);
            if (handshake.transcript.failed) {
                status = OGCoreTLSStatusInternal;
                goto done;
            }
            if (cookieLength > sizeof(cookieCopy)) {
                status = OGCoreTLSStatusProtocol;
                goto done;
            }
            if (cookieLength != 0) {
                memcpy(cookieCopy, cookie, cookieLength);
                cookieCopyLength = (uint32_t)cookieLength;
            }
            if (hrrGroup == 0x001d) {
                overrideKey = handshake.x25519Public;
                overrideLength = 32;
            } else if (hrrGroup == 0x11ec) {
                if (!og_tls_generate_mlkem(&handshake)) {
                    status = OGCoreTLSStatusInternal;
                    goto done;
                }
                memcpy(overrideData, handshake.mlkemPublic, VL_MLKEM_PUBLIC_BYTES);
                memcpy(overrideData + VL_MLKEM_PUBLIC_BYTES, handshake.x25519Public, 32);
                overrideKey = overrideData;
                overrideLength = VL_MLKEM_PUBLIC_BYTES + 32;
            } else if (hrrGroup == 0x0017 || hrrGroup == 0x0018 || hrrGroup == 0x0019) {
                if (!og_tls_generate_ec(&handshake, hrrGroup)) {
                    status = OGCoreTLSStatusInternal;
                    goto done;
                }
                overrideKey = handshake.ecPublic;
                overrideLength = (uint32_t)handshake.ecPublicLength;
            } else {
                status = OGCoreTLSStatusProtocol;
                goto done;
            }
            og_buf_bytes(&handshake.transcript, message, 4 + messageLength);
            og_tls_handshake_consume(tls, 4 + messageLength);
            hello = og_tls_build_hello(&handshake, config, hrrGroup, overrideKey,
                                       overrideLength, cookieCopyLength != 0 ? cookieCopy : NULL,
                                       cookieCopyLength, &helloLength, &sessionIdOffset);
            if (hello == NULL) {
                status = OGCoreTLSStatusInternal;
                goto done;
            }
            if (og_tls_send_handshake(tls, hello, helloLength, deadline, 3) != 1) {
                status = OGCoreTLSStatusTimeout;
                free(hello);
                goto done;
            }
            og_buf_bytes(&handshake.transcript, hello, helloLength);
            free(hello);
            hello = NULL;
            continue;
        }

        if (selectedVersion != 0x0304) {
            if (selectedVersion != 0 && selectedVersion != 0x0303) {
                status = OGCoreTLSStatusProtocol;
                goto done;
            }
            if (message[4] != 3 || message[5] != 3) {
                status = OGCoreTLSStatusProtocol;
                goto done;
            }
            cipher = og_tls_cipher_info(cipherId);
            if (cipher == NULL || (cipher->flags & 1U) != 0 ||
                !OGCoreTLSHelloPlanOffersCipher(&handshake.plan, cipherId)) {
                status = OGCoreTLSStatusProtocol;
                goto done;
            }
            og_buf_bytes(&handshake.transcript, message, 4 + messageLength);
            og_tls_handshake_consume(tls, 4 + messageLength);
            status = og_tls12_handshake(&handshake, tls, config, result, cipher,
                                        message, messageLength, deadline);
            goto done;
        }
        if (!og_tls_session_id_matches(&handshake, sessionId, sessionIdLength)) {
            status = OGCoreTLSStatusProtocol;
            goto done;
        }
        cipher = og_tls_cipher_info(cipherId);
        if (cipher == NULL || (cipher->flags & 1U) == 0 ||
            !OGCoreTLSHelloPlanOffersCipher(&handshake.plan, cipherId) ||
            selectedGroup == 0x0a0a ||
            !OGCoreTLSHelloPlanOffersGroup(&handshake.plan, selectedGroup)) {
            status = OGCoreTLSStatusProtocol;
            goto done;
        }
        if (!og_tls_compute_shared_secret(&handshake, selectedGroup, serverKey,
                                          serverKeyLength,
                                          handshake.sharedSecret,
                                          &handshake.sharedSecretLength)) {
            status = OGCoreTLSStatusProtocol;
            goto done;
        }
        og_buf_bytes(&handshake.transcript, message, 4 + messageLength);
        og_tls_handshake_consume(tls, 4 + messageLength);
        break;
    }

    if (cipher == NULL ||
        !og_tls_derive_handshake_keys(&handshake, cipher, tls)) {
        status = OGCoreTLSStatusInternal;
        goto done;
    }
    tls->version = 0x0304;
    tls->cipher = cipher;

    while (!gotFinished) {
        uint8_t messageType = 0;
        const uint8_t *message = NULL;
        size_t messageLength = 0;
        int readResult = og_tls_read_handshake_message(tls, deadline, &messageType,
                                                       &message, &messageLength);
        uint8_t transcriptHash[48];
        if (readResult <= 0) {
            if (tls->alertSeen) status = OGCoreTLSStatusAlert;
            else if (readResult == -2) status = OGCoreTLSStatusTimeout;
            else status = OGCoreTLSStatusClosed;
            goto done;
        }
        if (messageType == 8) {
            if (stage != 0 ||
                !og_tls_parse_encrypted_extensions(config, result, message, messageLength)) {
                status = OGCoreTLSStatusProtocol;
                goto done;
            }
            og_buf_bytes(&handshake.transcript, message, 4 + messageLength);
            og_tls_handshake_consume(tls, 4 + messageLength);
            stage = 1;
        } else if (messageType == 13) {
            if (stage > 1 ||
                !og_tls_parse_certificate_request(&handshake, config, message, messageLength)) {
                status = OGCoreTLSStatusProtocol;
                goto done;
            }
            og_buf_bytes(&handshake.transcript, message, 4 + messageLength);
            og_tls_handshake_consume(tls, 4 + messageLength);
            stage = 2;
        } else if (messageType == 11) {
            if (stage != 1 && stage != 2) {
                status = OGCoreTLSStatusProtocol;
                goto done;
            }
            status = og_tls_process_certificate(tls, config, result, message,
                                                messageLength, 1, &leaf, &leafLength);
            if (status != OGCoreTLSStatusOK) goto done;
            og_buf_bytes(&handshake.transcript, message, 4 + messageLength);
            og_tls_handshake_consume(tls, 4 + messageLength);
            certificateSeen = 1;
            stage = 3;
        } else if (messageType == 25) {
            uint8_t *certificateBody = NULL;
            size_t certificateBodyLength = 0;
            uint8_t *certificateMessage;
            if ((stage != 1 && stage != 2) ||
                !og_tls_decompress_certificate(&handshake.plan, message + 4,
                                               messageLength, &certificateBody,
                                               &certificateBodyLength)) {
                status = OGCoreTLSStatusProtocol;
                goto done;
            }
            certificateMessage = (uint8_t *)malloc(4 + certificateBodyLength);
            if (certificateMessage == NULL) {
                free(certificateBody);
                status = OGCoreTLSStatusInternal;
                goto done;
            }
            certificateMessage[0] = 11;
            certificateMessage[1] = (uint8_t)(certificateBodyLength >> 16);
            certificateMessage[2] = (uint8_t)(certificateBodyLength >> 8);
            certificateMessage[3] = (uint8_t)certificateBodyLength;
            memcpy(certificateMessage + 4, certificateBody, certificateBodyLength);
            status = og_tls_process_certificate(tls, config, result,
                                                certificateMessage,
                                                certificateBodyLength, 1,
                                                &leaf, &leafLength);
            free(certificateMessage);
            free(certificateBody);
            if (status != OGCoreTLSStatusOK) goto done;
            og_buf_bytes(&handshake.transcript, message, 4 + messageLength);
            og_tls_handshake_consume(tls, 4 + messageLength);
            certificateSeen = 1;
            stage = 3;
        } else if (messageType == 15) {
            if (!certificateSeen || stage != 3) {
                status = OGCoreTLSStatusProtocol;
                goto done;
            }
            if (!og_tls_hash(cipher, handshake.transcript.data,
                             handshake.transcript.len, transcriptHash)) {
                status = OGCoreTLSStatusInternal;
                goto done;
            }
            if (config->realityPublicKey == NULL &&
                (messageLength < 4 ||
                 !og_tls_plan_offers_signature_algorithm(&handshake.plan,
                                                         og_read_u16(message + 4)) ||
                 !og_tls_verify_certificate_verify(leaf, leafLength, message,
                                                   messageLength, transcriptHash,
                                                   og_tls_aead_hash_length(cipher)))) {
                status = OGCoreTLSStatusCertificate;
                goto done;
            }
            og_buf_bytes(&handshake.transcript, message, 4 + messageLength);
            og_tls_handshake_consume(tls, 4 + messageLength);
            stage = 4;
        } else if (messageType == 20) {
            if (!certificateSeen || stage != 4) {
                status = OGCoreTLSStatusProtocol;
                goto done;
            }
            if (!og_tls_hash(cipher, handshake.transcript.data,
                             handshake.transcript.len, transcriptHash) ||
                !og_tls_verify_server_finished(cipher, handshake.serverHandshakeSecret,
                                               message, 4 + messageLength,
                                               transcriptHash)) {
                status = OGCoreTLSStatusProtocol;
                goto done;
            }
            og_buf_bytes(&handshake.transcript, message, 4 + messageLength);
            og_tls_handshake_consume(tls, 4 + messageLength);
            gotFinished = 1;
        } else {
            status = OGCoreTLSStatusProtocol;
            goto done;
        }
    }

    {
        uint8_t zeros[48];
        uint8_t emptyHash[48];
        uint8_t derived[48];
        uint8_t transcriptHash[48];
        uint8_t masterSecret[48];
        size_t hashLength = og_tls_aead_hash_length(cipher);

        memset(zeros, 0, sizeof(zeros));
        if (!og_tls_hash(cipher, NULL, 0, emptyHash) ||
            !og_tls_hkdf_expand_label(cipher, handshake.handshakeSecret, "derived",
                                      emptyHash, hashLength, derived, hashLength) ||
            !og_tls_hkdf_extract(cipher, derived, hashLength, zeros, hashLength,
                                 masterSecret) ||
            !og_tls_hash(cipher, handshake.transcript.data,
                         handshake.transcript.len, transcriptHash) ||
            !og_tls_derive_secret(cipher, masterSecret, "c ap traffic",
                                  transcriptHash, handshake.clientApplicationSecret) ||
            !og_tls_derive_secret(cipher, masterSecret, "s ap traffic",
                                  transcriptHash, handshake.serverApplicationSecret)) {
            OPENSSL_cleanse(zeros, sizeof(zeros));
            OPENSSL_cleanse(emptyHash, sizeof(emptyHash));
            OPENSSL_cleanse(derived, sizeof(derived));
            OPENSSL_cleanse(transcriptHash, sizeof(transcriptHash));
            OPENSSL_cleanse(masterSecret, sizeof(masterSecret));
            status = OGCoreTLSStatusInternal;
            goto done;
        }
        OPENSSL_cleanse(zeros, sizeof(zeros));
        OPENSSL_cleanse(emptyHash, sizeof(emptyHash));
        OPENSSL_cleanse(derived, sizeof(derived));
        OPENSSL_cleanse(transcriptHash, sizeof(transcriptHash));
        OPENSSL_cleanse(masterSecret, sizeof(masterSecret));
        if (!og_tls_crypto_install(&tls->recv, cipher,
                                   handshake.serverApplicationSecret)) {
            status = OGCoreTLSStatusInternal;
            goto done;
        }
    }

    if (handshake.clientCertificateRequested) {
        OGTLSBuf certificateMessage = { NULL, 0, 0, 0 };
        OGTLSBuf certificateBody = { NULL, 0, 0, 0 };
        int sendClientCertificate = handshake.clientSchemeAccepted &&
                                    config->clientKey != NULL &&
                                    config->clientCertificate != NULL &&
                                    config->clientCertificateLength != 0;
        og_buf_u8(&certificateBody, (uint8_t)handshake.clientRequestContextLength);
        og_buf_bytes(&certificateBody, handshake.clientRequestContext,
                     handshake.clientRequestContextLength);
        if (sendClientCertificate) {
            og_buf_u24(&certificateBody, (uint32_t)(3 + config->clientCertificateLength + 2));
            og_buf_u24(&certificateBody, config->clientCertificateLength);
            og_buf_bytes(&certificateBody, config->clientCertificate,
                         config->clientCertificateLength);
            og_buf_u16(&certificateBody, 0);
        } else {
            og_buf_u24(&certificateBody, 0);
        }
        if (certificateBody.failed) {
            og_buf_free(&certificateBody);
            status = OGCoreTLSStatusInternal;
            goto done;
        }
        og_buf_u8(&certificateMessage, 11);
        og_buf_u24(&certificateMessage, (uint32_t)certificateBody.len);
        og_buf_bytes(&certificateMessage, certificateBody.data, certificateBody.len);
        og_buf_free(&certificateBody);
        if (certificateMessage.failed ||
            og_tls_send_handshake(tls, certificateMessage.data, certificateMessage.len,
                                  deadline, 3) != 1) {
            og_buf_free(&certificateMessage);
            status = OGCoreTLSStatusTimeout;
            goto done;
        }
        og_buf_bytes(&handshake.transcript, certificateMessage.data,
                     certificateMessage.len);
        og_buf_free(&certificateMessage);

        if (sendClientCertificate) {
            uint8_t transcriptHash[48];
            uint8_t signature[2048];
            int signatureLength = 0;
            uint16_t scheme = OGCoreTLSIdentityScheme(config->clientKey);
            OGTLSBuf certificateVerify = { NULL, 0, 0, 0 };
            size_t hashLength = og_tls_aead_hash_length(cipher);
            if (!og_tls_hash(cipher, handshake.transcript.data,
                             handshake.transcript.len, transcriptHash) ||
                !OGCoreTLSIdentitySign(config->clientKey, scheme, transcriptHash,
                                       (unsigned int)hashLength, signature,
                                       (int)sizeof(signature), &signatureLength)) {
                status = OGCoreTLSStatusCertificate;
                goto done;
            }
            og_buf_u8(&certificateVerify, 15);
            og_buf_u24(&certificateVerify, (uint32_t)(4 + signatureLength));
            og_buf_u16(&certificateVerify, scheme);
            og_buf_u16(&certificateVerify, (uint16_t)signatureLength);
            og_buf_bytes(&certificateVerify, signature, (size_t)signatureLength);
            if (certificateVerify.failed ||
                og_tls_send_handshake(tls, certificateVerify.data,
                                      certificateVerify.len, deadline, 3) != 1) {
                og_buf_free(&certificateVerify);
                status = OGCoreTLSStatusTimeout;
                goto done;
            }
            og_buf_bytes(&handshake.transcript, certificateVerify.data,
                         certificateVerify.len);
            og_buf_free(&certificateVerify);
        }
    }

    {
        uint8_t transcriptHash[48];
        uint8_t finishedKey[48];
        uint8_t verifyData[48];
        uint8_t message[4 + 48];
        size_t hashLength = og_tls_aead_hash_length(cipher);
        if (!og_tls_hash(cipher, handshake.transcript.data,
                         handshake.transcript.len, transcriptHash) ||
            !og_tls_hkdf_expand_label(cipher, handshake.clientHandshakeSecret,
                                      "finished", NULL, 0, finishedKey, hashLength) ||
            !og_tls_hmac(og_tls_hash_md(cipher), finishedKey, hashLength,
                         transcriptHash, hashLength, verifyData, NULL)) {
            status = OGCoreTLSStatusInternal;
            goto done;
        }
        message[0] = 20;
        message[1] = 0;
        message[2] = 0;
        message[3] = (uint8_t)hashLength;
        memcpy(message + 4, verifyData, hashLength);
        if (og_tls_send_handshake(tls, message, 4 + hashLength, deadline, 3) != 1) {
            status = OGCoreTLSStatusTimeout;
            goto done;
        }
        og_buf_bytes(&handshake.transcript, message, 4 + hashLength);
        if (!og_tls_crypto_install(&tls->send, cipher,
                                   handshake.clientApplicationSecret)) {
            status = OGCoreTLSStatusInternal;
            goto done;
        }
    }

    tls->handshakeComplete = 1;
    tls->version = 0x0304;
    tls->cipher = cipher;
    tls->deadlineMs = 0;
    result->version = 0x0304;
    result->cipher = cipher->id;
    result->status = OGCoreTLSStatusOK;
    status = OGCoreTLSStatusOK;

done:
    free(leaf);
    og_tls_handshake_clear(&handshake);
    return status;
}


static void og_tls_state_destroy(OGCoreTLS *tls)
{
    if (tls == NULL) return;
    og_tls_crypto_clear(&tls->recv);
    og_tls_crypto_clear(&tls->send);
    if (tls->raw != NULL) {
        OPENSSL_cleanse(tls->raw, tls->rawCapacity);
        free(tls->raw);
    }
    if (tls->plain != NULL) {
        OPENSSL_cleanse(tls->plain, tls->plainCapacity);
        free(tls->plain);
    }
    if (tls->hs != NULL) {
        OPENSSL_cleanse(tls->hs, tls->hsCapacity);
        free(tls->hs);
    }
    pthread_mutex_destroy(&tls->lock);
    OPENSSL_cleanse(tls, sizeof(*tls));
    free(tls);
}

static int og_tls_plain_reserve(OGCoreTLS *tls, size_t needed)
{
    uint8_t *grown;
    size_t capacity;
    if (needed <= tls->plainCapacity) return 1;
    capacity = tls->plainCapacity ? tls->plainCapacity : 4096U;
    while (capacity < needed) {
        if (capacity > 0x80000U) {
            capacity = needed;
            break;
        }
        capacity *= 2U;
    }
    grown = (uint8_t *)realloc(tls->plain, capacity);
    if (grown == NULL) return 0;
    tls->plain = grown;
    tls->plainCapacity = capacity;
    return 1;
}

static int og_tls_process_post_handshake(OGCoreTLS *tls, uint64_t deadline,
                                         int *didWork)
{
    *didWork = 0;
    for (;;) {
        size_t available = tls->hsLength - tls->hsOffset;
        size_t messageLength;
        uint8_t messageType;
        const uint8_t *message;
        if (available < 4) break;
        message = tls->hs + tls->hsOffset;
        messageLength = og_read_u24(message + 1);
        if (messageLength > OG_TLS_HANDSHAKE_LIMIT) return -1;
        if (available < 4 + messageLength) break;
        messageType = message[0];
        if (messageType == 24) {
            uint8_t newSecret[48];
            const OGCoreTLSCipherInfo *cipher;
            size_t hashLength;
            if (messageLength != 1 || message[4] > 1) return -1;
            cipher = tls->recv.cipher;
            if (cipher == NULL) return -1;
            hashLength = og_tls_aead_hash_length(cipher);
            if (!og_tls_hkdf_expand_label(cipher, tls->recv.secret, "traffic upd",
                                          NULL, 0, newSecret, hashLength)) {
                return -1;
            }
            if (!og_tls_crypto_install(&tls->recv, cipher, newSecret)) {
                OPENSSL_cleanse(newSecret, sizeof(newSecret));
                return -1;
            }
            OPENSSL_cleanse(newSecret, sizeof(newSecret));
            if (message[4] == 1) {
                static const uint8_t keyUpdateRequest[5] = { 24, 0, 0, 1, 0 };
                int sendResult;
                pthread_mutex_lock(&tls->lock);
                sendResult = og_tls_send_record(tls, 22, 3, keyUpdateRequest, 5,
                                                deadline);
                pthread_mutex_unlock(&tls->lock);
                if (sendResult != 1) return -1;
                cipher = tls->send.cipher;
                if (cipher == NULL) return -1;
                hashLength = og_tls_aead_hash_length(cipher);
                if (!og_tls_hkdf_expand_label(cipher, tls->send.secret, "traffic upd",
                                              NULL, 0, newSecret, hashLength)) {
                    return -1;
                }
                if (!og_tls_crypto_install(&tls->send, cipher, newSecret)) {
                    OPENSSL_cleanse(newSecret, sizeof(newSecret));
                    return -1;
                }
                OPENSSL_cleanse(newSecret, sizeof(newSecret));
            }
            og_tls_handshake_consume(tls, 4 + messageLength);
            *didWork = 1;
        } else if (messageType == 4) {
            og_tls_handshake_consume(tls, 4 + messageLength);
            *didWork = 1;
        } else {
            return -1;
        }
    }
    return 0;
}

OGCoreTLS *OGCoreTLSConnect(int fd, const OGCoreTLSConfig *config,
                            OGCoreTLSResult *result)
{
    OGCoreTLS *tls;
    int profile;
    int status;
    uint64_t deadline = 0;
    uint32_t timeout;

    if (result != NULL) {
        memset(result, 0, sizeof(*result));
        result->alert = -1;
        result->verifyError = 1;
    }
    if (config == NULL || result == NULL) {
        if (result != NULL) result->status = OGCoreTLSStatusInternal;
        return NULL;
    }
    if (config->alpnCount > 8) {
        result->status = OGCoreTLSStatusInternal;
        return NULL;
    }
    tls = (OGCoreTLS *)calloc(1, sizeof(*tls));
    if (tls == NULL) {
        result->status = OGCoreTLSStatusInternal;
        return NULL;
    }
    tls->fd = fd;
    if (pthread_mutex_init(&tls->lock, NULL) != 0) {
        free(tls);
        result->status = OGCoreTLSStatusInternal;
        return NULL;
    }
    timeout = config->timeoutMs > 0 ? config->timeoutMs : 10000U;
    if (og_tls_now_milliseconds(&deadline)) {
        deadline += timeout;
        tls->deadlineMs = deadline;
    } else {
        deadline = 0;
    }
    profile = config->profile;
    if (profile < 0 || profile > 8) profile = 0;
    if (config->realityPublicKey != NULL && !OGCoreTLSProfileModern(profile)) {
        profile = OGCoreTLSProfileChrome;
    }
    status = og_tls_handshake(tls, config, result, profile, deadline);
    if (status != OGCoreTLSStatusOK) {
        result->status = status;
        if (tls->alertSeen) result->alert = tls->peerAlert;
        og_tls_state_destroy(tls);
        return NULL;
    }
    return tls;
}

ssize_t OGCoreTLSRead(OGCoreTLS *tls, void *buffer, size_t capacity)
{
    uint8_t *output = (uint8_t *)buffer;
    if (tls == NULL || (buffer == NULL && capacity != 0)) return -1;
    if (capacity == 0) return -2;
    if (tls->plainLength > tls->plainOffset) {
        size_t count = tls->plainLength - tls->plainOffset;
        if (count > capacity) count = capacity;
        memcpy(output, tls->plain + tls->plainOffset, count);
        tls->plainOffset += count;
        return (ssize_t)count;
    }
    if (tls->failed) return -1;
    for (;;) {
        int didWork = 0;
        uint8_t recordType = 0;
        const uint8_t *payload = NULL;
        size_t payloadLength = 0;
        int result;
        if (og_tls_process_post_handshake(tls, 0, &didWork) < 0) {
            tls->failed = 1;
            return -1;
        }
        if (didWork) continue;
        result = og_tls_take_record(tls, 0, 0, &recordType, &payload, &payloadLength);
        if (result == 0) {
            tls->eof = 1;
            return 0;
        }
        if (result == -2) return -2;
        if (result < 0) {
            tls->failed = 1;
            return -1;
        }
        if (recordType == 20) continue;
        if (recordType == 21) {
            og_tls_handle_alert(tls, payload, payloadLength);
            if (tls->eof) return 0;
            return -1;
        }
        if (recordType == 22) {
            if (!og_tls_handshake_append(tls, payload, payloadLength)) {
                tls->failed = 1;
                return -1;
            }
            continue;
        }
        if (recordType == 23) {
            size_t count;
            if (payloadLength == 0) continue;
            if (!og_tls_plain_reserve(tls, payloadLength)) {
                tls->failed = 1;
                return -1;
            }
            memcpy(tls->plain, payload, payloadLength);
            tls->plainOffset = 0;
            tls->plainLength = payloadLength;
            count = payloadLength;
            if (count > capacity) count = capacity;
            memcpy(output, tls->plain, count);
            tls->plainOffset = count;
            return (ssize_t)count;
        }
        tls->failed = 1;
        return -1;
    }
}

ssize_t OGCoreTLSReadDetached(OGCoreTLS *tls, void *buffer, size_t capacity)
{
    uint8_t *output = (uint8_t *)buffer;
    if (tls == NULL || (buffer == NULL && capacity != 0)) return -1;
    if (capacity == 0) return 0;
    tls->detached = 1;
    if (tls->plainLength > tls->plainOffset) {
        size_t count = tls->plainLength - tls->plainOffset;
        if (count > capacity) count = capacity;
        memcpy(output, tls->plain + tls->plainOffset, count);
        tls->plainOffset += count;
        return (ssize_t)count;
    }
    if (tls->rawLength > tls->rawOffset) {
        size_t count = tls->rawLength - tls->rawOffset;
        if (count > capacity) count = capacity;
        memcpy(output, tls->raw + tls->rawOffset, count);
        tls->rawOffset += count;
        return (ssize_t)count;
    }
    for (;;) {
        ssize_t received = recv(tls->fd, output, capacity, 0);
        if (received < 0 && errno == EINTR) continue;
        return received;
    }
}

int OGCoreTLSWrite(OGCoreTLS *tls, const void *data, size_t length)
{
    const uint8_t *cursor = (const uint8_t *)data;
    size_t remaining = length;
    int result = 1;

    if (tls == NULL || (data == NULL && length != 0)) return 0;
    if (length == 0) return 1;
    pthread_mutex_lock(&tls->lock);
    if (tls->failed || !tls->send.active) {
        result = 0;
    } else {
        while (remaining > 0) {
            size_t chunk = remaining > OG_TLS_MAX_PLAINTEXT ? OG_TLS_MAX_PLAINTEXT : remaining;
            if (og_tls_send_record(tls, 23, 3, cursor, chunk, 0) != 1) {
                tls->failed = 1;
                result = 0;
                break;
            }
            cursor += chunk;
            remaining -= chunk;
        }
    }
    pthread_mutex_unlock(&tls->lock);
    return result;
}

int OGCoreTLSPending(OGCoreTLS *tls)
{
    if (tls == NULL) return 0;
    if (tls->plainLength > tls->plainOffset) return 1;
    if (tls->detached) return tls->rawLength > tls->rawOffset;
    if (tls->rawLength - tls->rawOffset >= 5) {
        size_t length = og_read_u16(tls->raw + tls->rawOffset + 3);
        return tls->rawLength - tls->rawOffset >= length + 5;
    }
    return 0;
}

int OGCoreTLSPeerAlert(OGCoreTLS *tls)
{
    if (tls == NULL) return 0;
    return tls->peerAlert;
}

int OGCoreTLSDetach(OGCoreTLS *tls)
{
    if (tls == NULL) return 0;
    tls->detached = 1;
    return 0;
}

void OGCoreTLSClose(OGCoreTLS *tls)
{
    if (tls == NULL) return;
#if defined(SO_NOSIGPIPE)
    {
        int one = 1;
        setsockopt(tls->fd, SOL_SOCKET, SO_NOSIGPIPE, &one, sizeof(one));
    }
#endif
    if (!tls->failed && !tls->eof) {
        uint8_t alert[2] = { 1, 0 };
        pthread_mutex_lock(&tls->lock);
        og_tls_send_record(tls, 21, 3, alert, 2, 0);
        pthread_mutex_unlock(&tls->lock);
    }
    og_tls_state_destroy(tls);
}



