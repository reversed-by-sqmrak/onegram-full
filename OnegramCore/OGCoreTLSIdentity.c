#include "OGCoreTLSIdentity.h"

#include <stdlib.h>
#include <string.h>

#include <openssl/asn1.h>
#include <openssl/bio.h>
#include <openssl/crypto.h>
#include <openssl/ec.h>
#include <openssl/err.h>
#include <openssl/rand.h>
#include <openssl/evp.h>
#include <openssl/obj_mac.h>
#include <openssl/pem.h>
#include <openssl/x509.h>

#define OG_TLS_NID_ED25519 1087
#define OG_TLS_SCHEME_RSA_PSS_SHA256 2052
#define OG_TLS_SCHEME_ED25519 2055
#define OG_TLS_SCHEME_ECDSA_SHA256 1027
#define OG_TLS_SCHEME_ECDSA_SHA384 1283
#define OG_TLS_SCHEME_ECDSA_SHA512 1539

static EVP_PKEY *og_tls_generate_ec_key(int nid)
{
    EC_KEY *ec = EC_KEY_new_by_curve_name(nid);
    EVP_PKEY *key;
    if (ec == NULL) return NULL;
    if (EC_KEY_generate_key(ec) != 1) {
        EC_KEY_free(ec);
        return NULL;
    }
    key = EVP_PKEY_new();
    if (key == NULL || EVP_PKEY_assign_EC_KEY(key, ec) != 1) {
        EVP_PKEY_free(key);
        EC_KEY_free(ec);
        return NULL;
    }
    return key;
}

void *OGCoreTLSIdentityGenerateKey(void)
{
    EVP_PKEY *key = og_tls_generate_ec_key(NID_X9_62_prime256v1);
    ERR_clear_error();
    return key;
}

void *OGCoreTLSIdentityLoadKey(const void *bytes, int length)
{
    const unsigned char *cursor = (const unsigned char *)bytes;
    EVP_PKEY *key = NULL;
    if (bytes == NULL || length <= 0) return NULL;
    key = d2i_AutoPrivateKey(NULL, &cursor, length);
    ERR_clear_error();
    return key;
}

int OGCoreTLSIdentityRetainKey(void *key_pointer)
{
    EVP_PKEY *key = (EVP_PKEY *)key_pointer;
    if (key == NULL) return 0;
#if OPENSSL_VERSION_NUMBER >= 0x10100000L
    return EVP_PKEY_up_ref(key) == 1;
#else
    if (key->references <= 0) return 0;
    CRYPTO_add(&key->references, 1, CRYPTO_LOCK_EVP_PKEY);
    return 1;
#endif
}

void OGCoreTLSIdentityReleaseKey(void *key)
{
    EVP_PKEY_free((EVP_PKEY *)key);
}

void *OGCoreTLSIdentityExportKey(void *key_pointer, unsigned int *length)
{
    EVP_PKEY *key = (EVP_PKEY *)key_pointer;
    unsigned char *der = NULL;
    unsigned char *copy = NULL;
    int encoded;
    if (key == NULL) return NULL;
    encoded = i2d_PrivateKey(key, &der);
    if (encoded > 0) {
        copy = malloc((size_t)encoded);
        if (copy != NULL) {
            memcpy(copy, der, (size_t)encoded);
            if (length != NULL) *length = (unsigned int)encoded;
        }
    }
    if (der != NULL) OPENSSL_cleanse(der, (size_t)(encoded > 0 ? encoded : 0)), OPENSSL_free(der);
    ERR_clear_error();
    return copy;
}

void *OGCoreTLSIdentityExportPublicKey(void *key_pointer, unsigned int *length)
{
    EVP_PKEY *key = (EVP_PKEY *)key_pointer;
    unsigned char *der = NULL;
    unsigned char *copy = NULL;
    int encoded;
    if (key == NULL) return NULL;
    encoded = i2d_PUBKEY(key, &der);
    if (encoded > 0) {
        copy = malloc((size_t)encoded);
        if (copy != NULL) {
            memcpy(copy, der, (size_t)encoded);
            if (length != NULL) *length = (unsigned int)encoded;
        }
    }
    OPENSSL_free(der);
    ERR_clear_error();
    return copy;
}

void *OGCoreTLSIdentityDecodePublicKey(const void *pem, unsigned int *length)
{
    BIO *bio;
    EVP_PKEY *key = NULL;
    void *result = NULL;
    const char *text = (const char *)pem;
    if (text == NULL || *text == 0) return NULL;
    bio = BIO_new_mem_buf((void *)text, -1);
    if (bio != NULL) {
        key = PEM_read_bio_PUBKEY(bio, NULL, NULL, NULL);
        if (key != NULL) result = OGCoreTLSIdentityExportPublicKey(key, length);
    }
    EVP_PKEY_free(key);
    BIO_free(bio);
    ERR_clear_error();
    return result;
}

void *OGCoreTLSIdentityCreateCertificate(void *key_pointer, long validity,
                                         unsigned int *length)
{
    EVP_PKEY *key = (EVP_PKEY *)key_pointer;
    X509 *certificate = NULL;
    X509_NAME *name = NULL;
    unsigned char *der = NULL;
    unsigned char *copy = NULL;
    unsigned char random_bytes[4];
    int encoded;
    long serial;
    const EVP_MD *digest;

    if (key == NULL) return NULL;
    certificate = X509_new();
    name = X509_NAME_new();
    if (certificate == NULL || name == NULL) goto done;
    if (RAND_bytes(random_bytes, (int)sizeof(random_bytes)) != 1) goto done;
    serial = (long)(((unsigned int)random_bytes[0] << 24) |
                    ((unsigned int)random_bytes[1] << 16) |
                    ((unsigned int)random_bytes[2] << 8) |
                    (unsigned int)random_bytes[3]);
    serial &= 0x7fffffffL;
    if (serial == 0) serial = 1;
    if (X509_set_version(certificate, 2) != 1) goto done;
    if (ASN1_INTEGER_set(X509_get_serialNumber(certificate), serial) != 1) goto done;
    if (X509_gmtime_adj(X509_get_notBefore(certificate), 0) == NULL) goto done;
    if (X509_gmtime_adj(X509_get_notAfter(certificate), validity) == NULL) goto done;
    if (X509_set_subject_name(certificate, name) != 1) goto done;
    if (X509_set_issuer_name(certificate, name) != 1) goto done;
    if (X509_set_pubkey(certificate, key) != 1) goto done;

    digest = EVP_PKEY_base_id(key) == OG_TLS_NID_ED25519 ? NULL : EVP_sha256();
    if (X509_sign(certificate, key, digest) < 1) goto done;
    encoded = i2d_X509(certificate, &der);
    if (encoded > 0) {
        copy = malloc((size_t)encoded);
        if (copy != NULL) {
            memcpy(copy, der, (size_t)encoded);
            if (length != NULL) *length = (unsigned int)encoded;
        }
    }

done:
    OPENSSL_free(der);
    X509_NAME_free(name);
    X509_free(certificate);
    ERR_clear_error();
    return copy;
}

uint16_t OGCoreTLSIdentityScheme(void *key_pointer)
{
    EVP_PKEY *key = (EVP_PKEY *)key_pointer;
    int base_id;
    int bits;
    if (key == NULL) return 0;
    base_id = EVP_PKEY_base_id(key);
    if (base_id == EVP_PKEY_RSA) return OG_TLS_SCHEME_RSA_PSS_SHA256;
    if (base_id == OG_TLS_NID_ED25519) return OG_TLS_SCHEME_ED25519;
    if (base_id != EVP_PKEY_EC) return 0;
    bits = EVP_PKEY_bits(key);
    if (bits == 256) return OG_TLS_SCHEME_ECDSA_SHA256;
    if (bits == 384) return OG_TLS_SCHEME_ECDSA_SHA384;
    if (bits == 521) return OG_TLS_SCHEME_ECDSA_SHA512;
    return 0;
}

int OGCoreTLSIdentityAccepted(const void *data_pointer, unsigned int length,
                              uint16_t scheme)
{
    const unsigned char *data = (const unsigned char *)data_pointer;
    unsigned int total;
    unsigned int position;
    unsigned int list_base;
    unsigned int extension_end;
    unsigned int vector_length;

    if (data == NULL || length < 2) return 0;
    total = (((unsigned int)data[0] << 8) | data[1]) + 2U;
    if (total > length) return 0;
    if (total < 6) return 1;

    position = 2;
    list_base = 6;
    while (list_base <= total) {
        const unsigned char *extension = data + position;
        unsigned int extension_length = ((unsigned int)extension[2] << 8) | extension[3];
        unsigned int type = ((unsigned int)extension[0] << 8) | extension[1];
        if (extension_length + list_base > total) break;
        if (type == 0x000D) {
            unsigned int i;
            if (extension_length < 2) return 0;
            vector_length = ((unsigned int)data[list_base] << 8) | data[list_base + 1];
            if (vector_length + 2 > extension_length ||
                (data[list_base + 1] & 1) != 0) return 0;
            for (i = 0; i + 2 <= vector_length; i += 2) {
                unsigned int offered =
                    ((unsigned int)data[list_base + 2 + i] << 8) |
                    data[list_base + 3 + i];
                if (offered == scheme) return 1;
            }
            return 0;
        }
        extension_end = position + extension_length;
        list_base = extension_end + 8;
        position = extension_end + 4;
        if (list_base > total) return 1;
    }
    return 1;
}

int OGCoreTLSIdentitySign(void *key_pointer, unsigned int scheme,
                          const void *data, unsigned int dataLength,
                          void *signature, int capacity, int *signatureLength)
{
    EVP_PKEY *key = (EVP_PKEY *)key_pointer;
    const EVP_MD *digest = NULL;
    EVP_MD_CTX *context = NULL;
    EVP_PKEY_CTX *key_context = NULL;
    unsigned char *content = NULL;
    size_t content_length;
    size_t output_length;
    int rsa_pss = 0;
    int ok = 0;

    if (key == NULL || dataLength > 0x40U || signature == NULL ||
        capacity <= 0 || signatureLength == NULL) return 0;
    switch (scheme) {
        case OG_TLS_SCHEME_ECDSA_SHA256:
            digest = EVP_sha256();
            break;
        case OG_TLS_SCHEME_ECDSA_SHA384:
            digest = EVP_sha384();
            break;
        case OG_TLS_SCHEME_ECDSA_SHA512:
            digest = EVP_sha512();
            break;
        case OG_TLS_SCHEME_RSA_PSS_SHA256:
            digest = EVP_sha256();
            rsa_pss = 1;
            break;
        case OG_TLS_SCHEME_ED25519:
            return 0;
        default:
            return 0;
    }
    if (OGCoreTLSIdentityScheme(key) != (uint16_t)scheme) return 0;

    content_length = 64 + 34 + dataLength;
    content = calloc(1, content_length);
    if (content == NULL) return 0;
    memset(content, 0x20, 64);
    memcpy(content + 64, "TLS 1.3, client CertificateVerify", 34);
    memcpy(content + 98, data, dataLength);

    context = EVP_MD_CTX_create();
    if (context == NULL) goto done;
    if (EVP_DigestSignInit(context, &key_context, digest, NULL, key) != 1) goto done;
    if (rsa_pss) {
        if (EVP_PKEY_CTX_set_rsa_padding(key_context, RSA_PKCS1_PSS_PADDING) != 1) goto done;
        if (EVP_PKEY_CTX_set_rsa_pss_saltlen(key_context, -1) != 1) goto done;
        if (EVP_PKEY_CTX_set_rsa_mgf1_md(key_context, digest) != 1) goto done;
    }
    if (EVP_DigestSignUpdate(context, content, content_length) != 1) goto done;
    output_length = (size_t)capacity;
    if (EVP_DigestSignFinal(context, (unsigned char *)signature, &output_length) != 1) goto done;
    if (output_length > (size_t)capacity) goto done;
    *signatureLength = (int)output_length;
    ok = 1;

done:
    EVP_MD_CTX_destroy(context);
    OPENSSL_cleanse(content, content_length);
    free(content);
    ERR_clear_error();
    return ok;
}

int OGCoreTLSIdentityMatches(void *key_pointer, const void *bytes,
                             unsigned int length)
{
    EVP_PKEY *key = (EVP_PKEY *)key_pointer;
    unsigned char *der = NULL;
    int encoded;
    int match = 0;
    if (key == NULL || bytes == NULL) return 0;
    encoded = i2d_PUBKEY(key, &der);
    if (encoded > 0 && (unsigned int)encoded == length &&
        CRYPTO_memcmp(der, bytes, length) == 0) {
        match = 1;
    }
    OPENSSL_free(der);
    ERR_clear_error();
    return match;
}
