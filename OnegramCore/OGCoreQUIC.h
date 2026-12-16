#ifndef OG_CORE_QUIC_H
#define OG_CORE_QUIC_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct OGQUICConnection OGQUICConnection;
typedef struct OGQUICTLS OGQUICTLS;

typedef struct OGQUICBuffer {
    uint8_t *data;
    uint32_t length;
    uint32_t capacity;
} OGQUICBuffer;

typedef struct OGQUICConfig {
    const char *server_name;
    const char *alpn;
    uint32_t skip_certificate_verification;
    const uint8_t *certificate_sha256;
    const uint8_t *certificate_sha256_last;
    const char *ca_pem;
    uint64_t idle_timeout_ms;
    uint64_t handshake_timeout_ms;
    uint32_t enable_datagrams;
    void *identity_key;
    const void *client_certificate;
    uint32_t client_certificate_length;
    const void *server_public_key;
    uint32_t server_public_key_length;
    uint32_t use_p256;
    uint32_t connection_id_length;
} OGQUICConfig;

OGQUICConnection *OGQUICConnectionCreate(const OGQUICConfig *config, uint64_t now);
void OGQUICConnectionDestroy(OGQUICConnection *connection);
bool OGQUICConnectionReceive(OGQUICConnection *connection, const void *bytes, size_t length, uint64_t now);
int OGQUICConnectionSend(OGQUICConnection *connection, void *out, uint32_t capacity, uint64_t now);
const char *OGQUICConnectionError(OGQUICConnection *connection);
int OGQUICConnectionState(OGQUICConnection *connection);
int OGQUICConnectionTimeout(OGQUICConnection *connection);
const char *OGQUICConnectionHandleTimeout(OGQUICConnection *connection, uint64_t now);
int OGQUICConnectionPeerCloseError(OGQUICConnection *connection, uint64_t *error_code);
bool OGQUICConnectionPeerCertificateHash(OGQUICConnection *connection, uint8_t hash[32]);
bool OGQUICConnectionCertificateChanged(OGQUICConnection *connection);
const char *OGQUICConnectionClose(OGQUICConnection *connection, uint32_t error_code, uint32_t frame_type, const char *reason);

uint64_t OGQUICStreamOpen(OGQUICConnection *connection, int bidirectional);
int64_t OGQUICStreamAccept(OGQUICConnection *connection);
int OGQUICStreamWrite(OGQUICConnection *connection, uint64_t stream, const void *bytes, uint32_t length, int fin);
size_t OGQUICStreamRead(OGQUICConnection *connection, uint64_t stream, void *bytes, size_t capacity, int *closed);
int OGQUICStreamReset(OGQUICConnection *connection, uint64_t stream, uint32_t error_code, uint32_t final_size);
bool OGQUICStreamExists(OGQUICConnection *connection, uint64_t stream);

uint32_t OGQUICDatagramMaximum(OGQUICConnection *connection);
int OGQUICDatagramSend(OGQUICConnection *connection, const void *bytes, size_t length);
size_t OGQUICDatagramReceive(OGQUICConnection *connection, void *bytes, size_t capacity);

int OGQUICBufferAppend(OGQUICBuffer *buffer, const void *bytes, size_t length);
uint32_t OGQUICBufferConsume(OGQUICBuffer *buffer, uint32_t length);
int OGQUICBufferFree(OGQUICBuffer *buffer);

uint8_t *OGQUICHKDFExtract(const void *salt, int salt_length, const uint8_t *secret, size_t secret_length, uint8_t out[32]);
int OGQUICHKDFExpandLabel(const void *secret, const char *label, const void *context, size_t context_length, uint8_t *out, uint32_t out_length);

#ifdef __cplusplus
}
#endif

#endif
