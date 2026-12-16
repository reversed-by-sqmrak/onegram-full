#ifndef OG_CORE_QUIC_TLS_H
#define OG_CORE_QUIC_TLS_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#include "OGCoreQUIC.h"

#ifdef __cplusplus
extern "C" {
#endif

typedef struct OGQUICTLSConfig {
    const char *server_name;
    const char *alpn;
    uint32_t skip_certificate_verification;
    const uint8_t *certificate_sha256;
    const uint8_t *certificate_sha256_last;
    const char *ca_pem;
    const uint8_t *transport_parameters;
    uint32_t transport_parameters_length;
    void *identity_key;
    const void *client_certificate;
    uint32_t client_certificate_length;
    const void *server_public_key;
    uint32_t server_public_key_length;
    uint32_t use_p256;
} OGQUICTLSConfig;

OGQUICTLS *OGQUICTLSCreate(const OGQUICTLSConfig *config);
void OGQUICTLSDestroy(OGQUICTLS *tls);
int OGQUICTLSStart(OGQUICTLS *tls);
int OGQUICTLSReceive(OGQUICTLS *tls, uint32_t level, const void *bytes, size_t length);
OGQUICBuffer *OGQUICTLSOutput(OGQUICTLS *tls, uint32_t level);
int OGQUICTLSSecrets(OGQUICTLS *tls, int level, void *client_secret, void *server_secret);
int OGQUICTLSCipher(OGQUICTLS *tls);
bool OGQUICTLSComplete(OGQUICTLS *tls);
const void *OGQUICTLSPeerTransportParameters(OGQUICTLS *tls, uint32_t *length);
bool OGQUICTLSPeerCertificateHash(OGQUICTLS *tls, uint8_t hash[32]);
bool OGQUICTLSCertificateChanged(OGQUICTLS *tls);
const char *OGQUICTLSError(OGQUICTLS *tls);

#ifdef __cplusplus
}
#endif

#endif
