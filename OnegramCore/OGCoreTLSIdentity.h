#ifndef OGCORE_TLS_IDENTITY_H
#define OGCORE_TLS_IDENTITY_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* key handles are EVP_PKEY pointers */
void *OGCoreTLSIdentityGenerateKey(void);
void *OGCoreTLSIdentityLoadKey(const void *bytes, int length);
int OGCoreTLSIdentityRetainKey(void *key);
void OGCoreTLSIdentityReleaseKey(void *key);

void *OGCoreTLSIdentityExportKey(void *key, unsigned int *length);
void *OGCoreTLSIdentityExportPublicKey(void *key, unsigned int *length);
void *OGCoreTLSIdentityDecodePublicKey(const void *pem, unsigned int *length);
void *OGCoreTLSIdentityCreateCertificate(void *key, long validity, unsigned int *length);

uint16_t OGCoreTLSIdentityScheme(void *key);
int OGCoreTLSIdentityAccepted(const void *data, unsigned int length, uint16_t scheme);
int OGCoreTLSIdentitySign(void *key, unsigned int scheme, const void *data,
                          unsigned int dataLength, void *signature, int capacity,
                          int *signatureLength);
int OGCoreTLSIdentityMatches(void *key, const void *bytes, unsigned int length);

#ifdef __cplusplus
}
#endif

#endif
