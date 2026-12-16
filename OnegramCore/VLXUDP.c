#include "VLXUDP.h"

#include <string.h>

const char VLXUDPHost[] = "v1.mux.cool";
const uint16_t VLXUDPPort = 666;

int VLXUDPReadFrame(const uint8_t *frame, uint32_t length, uint32_t *consumed,
                    VLXUDPAddress *address, int *hasAddress,
                    const uint8_t **payload, int *payloadLength)
{
    uint32_t total;
    uint32_t end;
    uint8_t addressLength;
    uint8_t valid;

    if (frame == NULL || consumed == NULL || address == NULL || hasAddress == NULL ||
        payload == NULL || payloadLength == NULL)
        return -1;
    *consumed = 0;
    *hasAddress = 0;
    *payload = NULL;
    *payloadLength = 0;
    if (length < 2)
        return -5;
    total = ((uint32_t)frame[0] << 8) | frame[1];
    if (total < 4)
        return -7;
    end = total + 2;
    if (end > length)
        return -5;
    addressLength = frame[4];
    if (addressLength != 2 && addressLength != 4)
        return -7;
    if (addressLength == 2 && total >= 5 && frame[6] == 2) {
        uint8_t type;

        if (total - 5 < 3)
            return -4;
        memset(address, 0, sizeof(*address));
        address->port = (uint16_t)(((uint16_t)frame[7] << 8) | frame[8]);
        type = frame[9];
        address->type = type;
        valid = 1;
        switch (type) {
            case 1:
                if (total - 8 < 4)
                    return -4;
                memcpy(address->address, frame + 10, 4);
                break;
            case 2: {
                uint32_t nameLength;

                if (total == 8)
                    return -4;
                nameLength = frame[10];
                if (nameLength == 0 || total - 8 < nameLength + 1)
                    return -4;
                if (memchr(frame + 11, 0, nameLength) != NULL)
                    return -4;
                memcpy(address->domain, frame + 11, nameLength);
                break;
            }
            case 3:
                if (total - 8 < 16)
                    return -4;
                memcpy(address->address, frame + 10, 16);
                break;
            default:
                valid = 0;
                break;
        }
        if (valid == 0)
            return -4;
        *hasAddress = 1;
    }
    if ((frame[5] & 1) == 0) {
        *consumed = end;
        return 0;
    }
    {
        uint32_t payloadStart = total + 4;
        uint32_t payloadSize;
        uint32_t payloadEnd;

        if (payloadStart > length)
            return -5;
        payloadSize = ((uint32_t)frame[total + 2] << 8) | frame[total + 3];
        payloadEnd = payloadStart + payloadSize;
        if (payloadEnd > length)
            return -5;
        if (payloadSize != 0 && addressLength == 2) {
            *payload = frame + payloadStart;
            *payloadLength = (int)payloadSize;
        }
        *consumed = payloadEnd;
        return 0;
    }
}

size_t VLXUDPWriteFrame(VLXUDPAddress *address, const int *session,
                        const void *payload, size_t payloadLength,
                        uint8_t *frame, unsigned int capacity)
{
    uint32_t addressLength = 4;
    uint32_t lengthField;
    uint32_t position;
    size_t headerSize;
    const uint8_t *payloadBytes = (const uint8_t *)payload;

    if (address == NULL || frame == NULL)
        return 0;
    if (address->port == 0 || payloadLength == 0 || payload == NULL)
        return 0;
    if (payloadLength > 0x1D66)
        return 0;
    switch (address->type) {
        case 1:
            addressLength = 4;
            break;
        case 2: {
            const uint8_t *terminator = memchr(address->domain, 0, 256);
            uint32_t nameLength;

            if (terminator == NULL || terminator == address->domain)
                return 0;
            nameLength = (uint32_t)(terminator - address->domain);
            if (nameLength > 0xFF)
                return 0;
            addressLength = nameLength + 1;
            if ((int)addressLength < 0)
                return 0;
            break;
        }
        case 3:
            addressLength = 16;
            break;
        default:
            return 0;
    }
    lengthField = (session != NULL ? 16u : 8u) + addressLength;
    if (payloadLength + lengthField + 4 > capacity)
        return 0;
    frame[0] = (uint8_t)(lengthField >> 8);
    frame[1] = (uint8_t)lengthField;
    frame[2] = 0;
    frame[3] = 0;
    frame[4] = session != NULL ? 1 : 2;
    frame[5] = 1;
    frame[6] = 2;
    frame[7] = (uint8_t)(address->port >> 8);
    frame[8] = (uint8_t)address->port;
    frame[9] = (uint8_t)address->type;
    position = 10;
    if (address->type == 3) {
        memcpy(frame + position, address->address, 16);
    } else if (address->type == 2) {
        uint32_t nameLength = addressLength - 1;
        frame[position] = (uint8_t)nameLength;
        memcpy(frame + position + 1, address->domain, nameLength);
    } else {
        memcpy(frame + position, address->address, 4);
    }
    position += addressLength;
    if (session != NULL) {
        memcpy(frame + position, session, 8);
        position += 8;
    }
    frame[position] = (uint8_t)(payloadLength >> 8);
    frame[position + 1] = (uint8_t)payloadLength;
    position += 2;
    memcpy(frame + position, payloadBytes, payloadLength);
    position += (uint32_t)payloadLength;
    headerSize = (size_t)position;
    return headerSize;
}
