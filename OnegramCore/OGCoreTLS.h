#ifndef OGCORE_TLS_H
#define OGCORE_TLS_H

#include <stddef.h>
#include <stdint.h>
#include <sys/types.h>

#include "OGCoreTLSIdentity.h"

#ifdef __cplusplus
extern "C" {
#endif

typedef struct OGCoreTLS OGCoreTLS;

enum {
    OGCoreTLSStatusOK = 0,
    OGCoreTLSStatusClosed = 1,
    OGCoreTLSStatusTimeout = 2,
    OGCoreTLSStatusProtocol = 3,
    OGCoreTLSStatusAlert = 4,
    OGCoreTLSStatusCertificate = 5,
    OGCoreTLSStatusReality = 6,
    OGCoreTLSStatusInternal = 7
};

enum {
    OGCoreTLSProfileChrome = 0,
    OGCoreTLSProfileFirefox = 1,
    OGCoreTLSProfileSafari = 2,
    OGCoreTLSProfileIOS = 3,
    OGCoreTLSProfileAndroid = 4,
    OGCoreTLSProfileEdge = 5,
    OGCoreTLSProfile360 = 6,
    OGCoreTLSProfileQQ = 7,
    OGCoreTLSProfileRandomized = 8
};

typedef struct {
    int status;
    int alert;                 /* peer alert description, -1 when none */
    int verifyError;           /* X509_STORE_CTX error, or 28 for a pin mismatch */
    int verified;              /* chain, pin, or reality authentication succeeded */
    int hasCertificateHash;
    uint8_t certificateHash[32];
    uint16_t version;          /* 771 for TLS 1.2, 772 for TLS 1.3 */
    uint16_t cipher;
    char alpn[256];
} OGCoreTLSResult;

typedef struct {
    const char *sni;
    const char *const *alpn;
    uint32_t alpnCount;
    int profile;
    int allowInsecure;
    void *trust;               /* handle returned by OGCoreTLSTrustCreate */
    uint32_t timeoutMs;
    const uint8_t *realityPublicKey;
    const uint8_t *realityShortId;
    const uint8_t *xrayVersion;
    void *clientKey;           /* EVP_PKEY from OGCoreTLSIdentity* */
    const uint8_t *clientCertificate;
    uint32_t clientCertificateLength;
    void *pinnedPublicKey;     /* EVP_PKEY whose SPKI must match the leaf */
} OGCoreTLSConfig;

typedef struct {
    int profile;
    uint16_t ciphers[40];
    uint32_t cipherCount;
    uint8_t extensions[40];
    uint32_t extensionCount;
    uint16_t groups[40];
    uint32_t groupCount;
    uint16_t signatureAlgorithms[40];
    uint32_t signatureAlgorithmCount;
    uint16_t shares[4];
    uint32_t shareCount;
    uint16_t supportedVersions[6];
    uint32_t supportedVersionCount;
    uint16_t certificateCompressionAlgorithms[4];
    uint32_t certificateCompressionCount;
    uint16_t greaseExtension;
    uint16_t reserved342;
    uint32_t alpnOffered;
    uint16_t greaseCipher;
    uint16_t greaseGroup;
    uint16_t greaseExtension1;
    uint16_t greaseExtension2;
    uint16_t greaseVersion;
    uint16_t greaseSignatureAlgorithm;
    uint8_t random[32];
    uint8_t sessionId[32];
    uint32_t sessionIdLength;
    uint8_t echConfigId;
    uint8_t echOuter;
    uint8_t echPublicName[32];
    uint8_t echPayload[258];
    uint32_t echPayloadLength;
} OGCoreTLSHelloPlan;

typedef struct {
    const char *sni;
    const char *const *alpn;
    uint32_t alpnCount;
    const uint8_t *x25519PublicKey;
    const uint8_t *mlkemPublicKey;
    const uint8_t *ecPublicKey;
    uint16_t overrideGroup;
    uint16_t reserved26;
    const uint8_t *overridePublicKey;
    uint32_t overridePublicKeyLength;
    const uint8_t *clientCertificate;
    uint32_t clientCertificateLength;
    const uint8_t *cookie;
    uint32_t cookieLength;
} OGCoreTLSHelloBuildConfig;

typedef char OGCoreTLSHelloPlanSizeCheck[(sizeof(OGCoreTLSHelloPlan) == 724) ? 1 : -1];
typedef char OGCoreTLSResultSizeCheck[(sizeof(OGCoreTLSResult) == 312) ? 1 : -1];

const char *OGCoreTLSCipherName(int cipher);
const char *OGCoreTLSVersionName(int version);
void *OGCoreTLSTrustCreate(const char *const *certificates, int count);

OGCoreTLS *OGCoreTLSConnect(int fd, const OGCoreTLSConfig *config,
                            OGCoreTLSResult *result);
ssize_t OGCoreTLSRead(OGCoreTLS *tls, void *buffer, size_t capacity);
ssize_t OGCoreTLSReadDetached(OGCoreTLS *tls, void *buffer, size_t capacity);
int OGCoreTLSWrite(OGCoreTLS *tls, const void *data, size_t length);
int OGCoreTLSPending(OGCoreTLS *tls);
int OGCoreTLSPeerAlert(OGCoreTLS *tls);
void OGCoreTLSClose(OGCoreTLS *tls);
int OGCoreTLSDetach(OGCoreTLS *tls);

int OGCoreTLSProfileNamed(const char *name);
int OGCoreTLSProfileModern(int profile);
int OGCoreTLSHelloPlanCreate(OGCoreTLSHelloPlan *plan, unsigned int profile);
int OGCoreTLSHelloPlanOffersCipher(const OGCoreTLSHelloPlan *plan,
                                   unsigned int cipher);
int OGCoreTLSHelloPlanOffersGroup(const OGCoreTLSHelloPlan *plan,
                                  unsigned int group);
int OGCoreTLSHelloPlanOffersShare(const OGCoreTLSHelloPlan *plan,
                                  unsigned int group);
int OGCoreTLSHelloPlanOffersModern(const OGCoreTLSHelloPlan *plan);
int OGCoreTLSHelloPlanOffersExtension(const OGCoreTLSHelloPlan *plan,
                                      unsigned int extension);
unsigned char *OGCoreTLSHelloBuild(const OGCoreTLSHelloPlan *plan,
                                   const OGCoreTLSHelloBuildConfig *config,
                                   unsigned int *length,
                                   int *sessionIdOffset);

#ifdef __cplusplus
}
#endif

#endif
