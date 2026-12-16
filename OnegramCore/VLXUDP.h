#ifndef OG_VL_XUDP_H
#define OG_VL_XUDP_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

extern const char VLXUDPHost[];
extern const uint16_t VLXUDPPort;

typedef struct {
    uint32_t type;
    uint8_t address[16];
    uint8_t domain[256];
    uint16_t port;
    uint8_t reserved[2];
} VLXUDPAddress;

int VLXUDPReadFrame(const uint8_t *frame, uint32_t length, uint32_t *consumed,
                    VLXUDPAddress *address, int *hasAddress,
                    const uint8_t **payload, int *payloadLength);
size_t VLXUDPWriteFrame(VLXUDPAddress *address, const int *session,
                        const void *payload, size_t payloadLength,
                        uint8_t *frame, unsigned int capacity);

#ifdef __cplusplus
}
#endif

#endif
