#ifndef VLESS_ENCRYPTION_H
#define VLESS_ENCRYPTION_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct VLEncryptionClient VLEncryptionClient;
typedef struct VLEncryption VLEncryption;

typedef struct {
    void *context;
    int (*read)(void *context, void *buffer, unsigned int capacity);
    int (*write)(void *context, const void *buffer, unsigned int length);
    void *reserved0;
    void *reserved1;
    void (*close)(void *context);
} VLEncryptionIO;

int VLEncryptionIsPlain(const char *encryption);
int VLEncryptionValidate(const char *encryption);
int VLEncryptionHardwareAES(void);

VLEncryptionClient *VLEncryptionClientShared(const char *identity,
                                             const char *encryption,
                                             int hardwareAES);
void VLEncryptionClientRelease(VLEncryptionClient *client);

VLEncryption *VLEncryptionOpen(VLEncryptionClient *client,
                               const VLEncryptionIO *io,
                               int *status);
void VLEncryptionClose(VLEncryption *encryption);

int VLEncryptionWrite(VLEncryption *encryption, const void *bytes,
                      unsigned int length);
int VLEncryptionRead(VLEncryption *encryption, void *bytes,
                     unsigned int capacity);
int VLEncryptionPending(VLEncryption *encryption);
int VLEncryptionStale(VLEncryption *encryption);
VLEncryption *VLEncryptionPassThrough(VLEncryption *encryption);

#ifdef __cplusplus
}
#endif

#endif
