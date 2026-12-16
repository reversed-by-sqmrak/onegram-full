#ifndef OGCORE_TLS_DATA_H
#define OGCORE_TLS_DATA_H

#include <stdint.h>

typedef struct {
    uint16_t id;
    uint16_t flags;
    uint8_t mode;
    uint8_t keyLength;
    uint8_t sha384;
    uint8_t hashLength;
    const char *name;
} OGCoreTLSCipherInfo;

static const OGCoreTLSCipherInfo kOGCoreTLSCiphers[] = {
    { 0x1301, 0x0001, 1, 16, 0, 0, "TLS_AES_128_GCM_SHA256" },
    { 0x1302, 0x0001, 1, 32, 1, 0, "TLS_AES_256_GCM_SHA384" },
    { 0x1303, 0x0001, 2, 32, 0, 0, "TLS_CHACHA20_POLY1305_SHA256" },
    { 0xc02b, 0x0000, 1, 16, 0, 0, "ECDHE-ECDSA-AES128-GCM-SHA256" },
    { 0xc02f, 0x0000, 1, 16, 0, 0, "ECDHE-RSA-AES128-GCM-SHA256" },
    { 0xc02c, 0x0000, 1, 32, 1, 0, "ECDHE-ECDSA-AES256-GCM-SHA384" },
    { 0xc030, 0x0000, 1, 32, 1, 0, "ECDHE-RSA-AES256-GCM-SHA384" },
    { 0xcca9, 0x0000, 2, 32, 0, 0, "ECDHE-ECDSA-CHACHA20-POLY1305" },
    { 0xcca8, 0x0000, 2, 32, 0, 0, "ECDHE-RSA-CHACHA20-POLY1305" },
    { 0xc009, 0x0000, 3, 16, 0, 20, "ECDHE-ECDSA-AES128-SHA" },
    { 0xc00a, 0x0000, 3, 32, 0, 20, "ECDHE-ECDSA-AES256-SHA" },
    { 0xc013, 0x0000, 3, 16, 0, 20, "ECDHE-RSA-AES128-SHA" },
    { 0xc014, 0x0000, 3, 32, 0, 20, "ECDHE-RSA-AES256-SHA" },
    { 0xc023, 0x0000, 3, 16, 0, 32, "ECDHE-ECDSA-AES128-SHA256" },
    { 0xc027, 0x0000, 3, 16, 0, 32, "ECDHE-RSA-AES128-SHA256" },
    { 0x009c, 0x0100, 1, 16, 0, 0, "AES128-GCM-SHA256" },
    { 0x009d, 0x0100, 1, 32, 1, 0, "AES256-GCM-SHA384" },
    { 0x002f, 0x0100, 3, 16, 0, 20, "AES128-SHA" },
    { 0x0035, 0x0100, 3, 32, 0, 20, "AES256-SHA" },
    { 0x003c, 0x0100, 3, 16, 0, 32, "AES128-SHA256" },
    { 0x003d, 0x0100, 3, 32, 0, 32, "AES256-SHA256" },
};

static const uint16_t kOGCoreTLSProfile0Ciphers[] = { 0x0a0a, 0x1301, 0x1302, 0x1303, 0xc02b, 0xc02f, 0xc02c, 0xc030, 0xcca9, 0xcca8, 0xc013, 0xc014, 0x009c, 0x009d, 0x002f, 0x0035 };
static const uint16_t kOGCoreTLSProfile0CipherCount = 16;
static const uint8_t kOGCoreTLSProfile0Extensions[] = { 0x01, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08, 0x09, 0x0a, 0x0b, 0x0c, 0x0d, 0x0e, 0x0f, 0x10, 0x11, 0x12, 0x13, 0x02 };
static const uint32_t kOGCoreTLSProfile0ExtensionCount = 19;
static const uint16_t kOGCoreTLSProfile0Groups[] = { 0x0a0a, 0x11ec, 0x001d, 0x0017, 0x0018 };
static const uint32_t kOGCoreTLSProfile0GroupCount = 5;
static const uint16_t kOGCoreTLSProfile0SignatureAlgorithms[] = { 0x0a0a, 0x0904, 0x0905, 0x0906, 0x0403, 0x0804, 0x0401, 0x0503, 0x0805, 0x0501, 0x0806, 0x0601 };
static const uint32_t kOGCoreTLSProfile0SignatureAlgorithmCount = 12;
static const uint16_t kOGCoreTLSProfile0Shares[] = { 0x0a0a, 0x11ec, 0x001d };
static const uint32_t kOGCoreTLSProfile0ShareCount = 3;
static const uint16_t kOGCoreTLSProfile0Versions[] = { 0x0a0a, 0x0304, 0x0303 };
static const uint32_t kOGCoreTLSProfile0VersionCount = 3;
static const uint16_t kOGCoreTLSProfile0Compressions[] = { 0x0002 };
static const uint32_t kOGCoreTLSProfile0CompressionCount = 1;
static const uint16_t kOGCoreTLSProfile0GreaseExtension = 0x44cd;
static const uint8_t kOGCoreTLSProfile0EchConfigIds[] = { 0x01 };
static const uint32_t kOGCoreTLSProfile0EchConfigCount = 1;
static const uint16_t kOGCoreTLSProfile0EchPayloadLengths[] = { 0x0090, 0x00b0, 0x00d0, 0x00f0 };
static const uint32_t kOGCoreTLSProfile0EchPayloadCount = 4;

static const uint16_t kOGCoreTLSProfile1Ciphers[] = { 0x1301, 0x1303, 0x1302, 0xc02b, 0xc02f, 0xcca9, 0xcca8, 0xc02c, 0xc030, 0xc00a, 0xc009, 0xc013, 0xc014, 0x009c, 0x009d, 0x002f, 0x0035 };
static const uint16_t kOGCoreTLSProfile1CipherCount = 17;
static const uint8_t kOGCoreTLSProfile1Extensions[] = { 0x03, 0x04, 0x05, 0x06, 0x07, 0x09, 0x0a, 0x15, 0x0c, 0x0d, 0x0f, 0x0b, 0x16, 0x10, 0x13 };
static const uint32_t kOGCoreTLSProfile1ExtensionCount = 15;
static const uint16_t kOGCoreTLSProfile1Groups[] = { 0x11ec, 0x001d, 0x0017, 0x0018, 0x0019, 0x0100, 0x0101 };
static const uint32_t kOGCoreTLSProfile1GroupCount = 7;
static const uint16_t kOGCoreTLSProfile1SignatureAlgorithms[] = { 0x0403, 0x0503, 0x0603, 0x0804, 0x0805, 0x0806, 0x0401, 0x0501, 0x0601, 0x0203, 0x0201 };
static const uint32_t kOGCoreTLSProfile1SignatureAlgorithmCount = 11;
static const uint16_t kOGCoreTLSProfile1Shares[] = { 0x11ec, 0x001d, 0x0017 };
static const uint32_t kOGCoreTLSProfile1ShareCount = 3;
static const uint16_t kOGCoreTLSProfile1Versions[] = { 0x0304, 0x0303 };
static const uint32_t kOGCoreTLSProfile1VersionCount = 2;
static const uint16_t kOGCoreTLSProfile1Compressions[] = { 0x0001, 0x0002 };
static const uint32_t kOGCoreTLSProfile1CompressionCount = 2;
static const uint16_t kOGCoreTLSProfile1GreaseExtension = 0x0000;
static const uint8_t kOGCoreTLSProfile1EchConfigIds[] = { 0x01, 0x00 };
static const uint32_t kOGCoreTLSProfile1EchConfigCount = 2;
static const uint16_t kOGCoreTLSProfile1EchPayloadLengths[] = { 0x00ef };
static const uint32_t kOGCoreTLSProfile1EchPayloadCount = 1;

static const uint16_t kOGCoreTLSProfile2Ciphers[] = { 0x0a0a, 0x1302, 0x1303, 0x1301, 0xc02c, 0xc02b, 0xcca9, 0xc030, 0xc02f, 0xcca8, 0xc00a, 0xc009, 0xc014, 0xc013, 0x009d, 0x009c, 0x0035, 0x002f, 0xc008, 0xc012, 0x000a };
static const uint16_t kOGCoreTLSProfile2CipherCount = 21;
static const uint8_t kOGCoreTLSProfile2Extensions[] = { 0x01, 0x03, 0x04, 0x05, 0x06, 0x07, 0x09, 0x0a, 0x0b, 0x0c, 0x0d, 0x0e, 0x0f, 0x10, 0x02 };
static const uint32_t kOGCoreTLSProfile2ExtensionCount = 15;
static const uint16_t kOGCoreTLSProfile2Groups[] = { 0x0a0a, 0x11ec, 0x001d, 0x0017, 0x0018, 0x0019 };
static const uint32_t kOGCoreTLSProfile2GroupCount = 6;
static const uint16_t kOGCoreTLSProfile2SignatureAlgorithms[] = { 0x0403, 0x0804, 0x0401, 0x0503, 0x0805, 0x0805, 0x0501, 0x0806, 0x0601, 0x0201 };
static const uint32_t kOGCoreTLSProfile2SignatureAlgorithmCount = 10;
static const uint16_t kOGCoreTLSProfile2Shares[] = { 0x0a0a, 0x11ec, 0x001d };
static const uint32_t kOGCoreTLSProfile2ShareCount = 3;
static const uint16_t kOGCoreTLSProfile2Versions[] = { 0x0a0a, 0x0304, 0x0303 };
static const uint32_t kOGCoreTLSProfile2VersionCount = 3;
static const uint16_t kOGCoreTLSProfile2Compressions[] = { 0x0001 };
static const uint32_t kOGCoreTLSProfile2CompressionCount = 1;
static const uint16_t kOGCoreTLSProfile2GreaseExtension = 0x0000;
static const uint8_t kOGCoreTLSProfile2EchConfigIds[] = { 0 };
static const uint32_t kOGCoreTLSProfile2EchConfigCount = 0;
static const uint16_t kOGCoreTLSProfile2EchPayloadLengths[] = { 0 };
static const uint32_t kOGCoreTLSProfile2EchPayloadCount = 0;

static const uint16_t kOGCoreTLSProfile3Ciphers[] = { 0x0a0a, 0x1301, 0x1302, 0x1303, 0xc02c, 0xc02b, 0xcca9, 0xc030, 0xc02f, 0xcca8, 0xc024, 0xc023, 0xc00a, 0xc009, 0xc028, 0xc027, 0xc014, 0xc013, 0x009d, 0x009c, 0x003d, 0x003c, 0x0035, 0x002f, 0xc008, 0xc012, 0x000a };
static const uint16_t kOGCoreTLSProfile3CipherCount = 27;
static const uint8_t kOGCoreTLSProfile3Extensions[] = { 0x01, 0x03, 0x04, 0x05, 0x06, 0x07, 0x09, 0x0a, 0x0b, 0x0c, 0x0d, 0x0e, 0x0f, 0x02, 0x14 };
static const uint32_t kOGCoreTLSProfile3ExtensionCount = 15;
static const uint16_t kOGCoreTLSProfile3Groups[] = { 0x0a0a, 0x001d, 0x0017, 0x0018, 0x0019 };
static const uint32_t kOGCoreTLSProfile3GroupCount = 5;
static const uint16_t kOGCoreTLSProfile3SignatureAlgorithms[] = { 0x0403, 0x0804, 0x0401, 0x0503, 0x0203, 0x0805, 0x0805, 0x0501, 0x0806, 0x0601, 0x0201 };
static const uint32_t kOGCoreTLSProfile3SignatureAlgorithmCount = 11;
static const uint16_t kOGCoreTLSProfile3Shares[] = { 0x0a0a, 0x001d };
static const uint32_t kOGCoreTLSProfile3ShareCount = 2;
static const uint16_t kOGCoreTLSProfile3Versions[] = { 0x0a0a, 0x0304, 0x0303, 0x0302, 0x0301 };
static const uint32_t kOGCoreTLSProfile3VersionCount = 5;
static const uint16_t kOGCoreTLSProfile3Compressions[] = { 0 };
static const uint32_t kOGCoreTLSProfile3CompressionCount = 0;
static const uint16_t kOGCoreTLSProfile3GreaseExtension = 0x0000;
static const uint8_t kOGCoreTLSProfile3EchConfigIds[] = { 0 };
static const uint32_t kOGCoreTLSProfile3EchConfigCount = 0;
static const uint16_t kOGCoreTLSProfile3EchPayloadLengths[] = { 0 };
static const uint32_t kOGCoreTLSProfile3EchPayloadCount = 0;

static const uint16_t kOGCoreTLSProfile4Ciphers[] = { 0xc02b, 0xc02c, 0xcca9, 0xc02f, 0xc030, 0xcca8, 0xc013, 0xc014, 0x009c, 0x009d, 0x002f, 0x0035 };
static const uint16_t kOGCoreTLSProfile4CipherCount = 12;
static const uint8_t kOGCoreTLSProfile4Extensions[] = { 0x03, 0x04, 0x05, 0x06, 0x07, 0x0a, 0x0b };
static const uint32_t kOGCoreTLSProfile4ExtensionCount = 7;
static const uint16_t kOGCoreTLSProfile4Groups[] = { 0x001d, 0x0017, 0x0018 };
static const uint32_t kOGCoreTLSProfile4GroupCount = 3;
static const uint16_t kOGCoreTLSProfile4SignatureAlgorithms[] = { 0x0403, 0x0804, 0x0401, 0x0503, 0x0805, 0x0501, 0x0806, 0x0601, 0x0201 };
static const uint32_t kOGCoreTLSProfile4SignatureAlgorithmCount = 9;
static const uint16_t kOGCoreTLSProfile4Shares[] = { 0 };
static const uint32_t kOGCoreTLSProfile4ShareCount = 0;
static const uint16_t kOGCoreTLSProfile4Versions[] = { 0 };
static const uint32_t kOGCoreTLSProfile4VersionCount = 0;
static const uint16_t kOGCoreTLSProfile4Compressions[] = { 0 };
static const uint32_t kOGCoreTLSProfile4CompressionCount = 0;
static const uint16_t kOGCoreTLSProfile4GreaseExtension = 0x0000;
static const uint8_t kOGCoreTLSProfile4EchConfigIds[] = { 0 };
static const uint32_t kOGCoreTLSProfile4EchConfigCount = 0;
static const uint16_t kOGCoreTLSProfile4EchPayloadLengths[] = { 0 };
static const uint32_t kOGCoreTLSProfile4EchPayloadCount = 0;

static const uint16_t kOGCoreTLSProfile5Ciphers[] = { 0x0a0a, 0x1301, 0x1302, 0x1303, 0xc02b, 0xc02f, 0xc02c, 0xc030, 0xcca9, 0xcca8, 0xc013, 0xc014, 0x009c, 0x009d, 0x002f, 0x0035 };
static const uint16_t kOGCoreTLSProfile5CipherCount = 16;
static const uint8_t kOGCoreTLSProfile5Extensions[] = { 0x01, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08, 0x09, 0x0a, 0x0b, 0x0c, 0x0d, 0x0e, 0x0f, 0x10, 0x02, 0x14 };
static const uint32_t kOGCoreTLSProfile5ExtensionCount = 17;
static const uint16_t kOGCoreTLSProfile5Groups[] = { 0x0a0a, 0x001d, 0x0017, 0x0018 };
static const uint32_t kOGCoreTLSProfile5GroupCount = 4;
static const uint16_t kOGCoreTLSProfile5SignatureAlgorithms[] = { 0x0403, 0x0804, 0x0401, 0x0503, 0x0805, 0x0501, 0x0806, 0x0601 };
static const uint32_t kOGCoreTLSProfile5SignatureAlgorithmCount = 8;
static const uint16_t kOGCoreTLSProfile5Shares[] = { 0x0a0a, 0x001d };
static const uint32_t kOGCoreTLSProfile5ShareCount = 2;
static const uint16_t kOGCoreTLSProfile5Versions[] = { 0x0a0a, 0x0304, 0x0303, 0x0302, 0x0301 };
static const uint32_t kOGCoreTLSProfile5VersionCount = 5;
static const uint16_t kOGCoreTLSProfile5Compressions[] = { 0x0002 };
static const uint32_t kOGCoreTLSProfile5CompressionCount = 1;
static const uint16_t kOGCoreTLSProfile5GreaseExtension = 0x0000;
static const uint8_t kOGCoreTLSProfile5EchConfigIds[] = { 0 };
static const uint32_t kOGCoreTLSProfile5EchConfigCount = 0;
static const uint16_t kOGCoreTLSProfile5EchPayloadLengths[] = { 0 };
static const uint32_t kOGCoreTLSProfile5EchPayloadCount = 0;

static const uint16_t kOGCoreTLSProfile6Ciphers[] = { 0xc00a, 0xc014, 0x0039, 0x006b, 0x0035, 0x003d, 0xc007, 0xc009, 0xc023, 0xc011, 0xc013, 0xc027, 0x0033, 0x0067, 0x0032, 0x0005, 0x0004, 0x002f, 0x003c, 0x000a };
static const uint16_t kOGCoreTLSProfile6CipherCount = 20;
static const uint8_t kOGCoreTLSProfile6Extensions[] = { 0x03, 0x05, 0x06, 0x07, 0x08, 0x17, 0x09, 0x18, 0x0a, 0x0b };
static const uint32_t kOGCoreTLSProfile6ExtensionCount = 10;
static const uint16_t kOGCoreTLSProfile6Groups[] = { 0x0017, 0x0018, 0x0019 };
static const uint32_t kOGCoreTLSProfile6GroupCount = 3;
static const uint16_t kOGCoreTLSProfile6SignatureAlgorithms[] = { 0x0401, 0x0501, 0x0201, 0x0403, 0x0503, 0x0203, 0x0402, 0x0202 };
static const uint32_t kOGCoreTLSProfile6SignatureAlgorithmCount = 8;
static const uint16_t kOGCoreTLSProfile6Shares[] = { 0 };
static const uint32_t kOGCoreTLSProfile6ShareCount = 0;
static const uint16_t kOGCoreTLSProfile6Versions[] = { 0 };
static const uint32_t kOGCoreTLSProfile6VersionCount = 0;
static const uint16_t kOGCoreTLSProfile6Compressions[] = { 0 };
static const uint32_t kOGCoreTLSProfile6CompressionCount = 0;
static const uint16_t kOGCoreTLSProfile6GreaseExtension = 0x0000;
static const uint8_t kOGCoreTLSProfile6EchConfigIds[] = { 0 };
static const uint32_t kOGCoreTLSProfile6EchConfigCount = 0;
static const uint16_t kOGCoreTLSProfile6EchPayloadLengths[] = { 0 };
static const uint32_t kOGCoreTLSProfile6EchPayloadCount = 0;

static const uint16_t kOGCoreTLSProfile7Ciphers[] = { 0x0a0a, 0x1301, 0x1302, 0x1303, 0xc02b, 0xc02f, 0xc02c, 0xc030, 0xcca9, 0xcca8, 0xc013, 0xc014, 0x009c, 0x009d, 0x002f, 0x0035 };
static const uint16_t kOGCoreTLSProfile7CipherCount = 16;
static const uint8_t kOGCoreTLSProfile7Extensions[] = { 0x01, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08, 0x09, 0x0a, 0x0b, 0x0c, 0x0d, 0x0e, 0x0f, 0x10, 0x11, 0x02, 0x14 };
static const uint32_t kOGCoreTLSProfile7ExtensionCount = 18;
static const uint16_t kOGCoreTLSProfile7Groups[] = { 0x0a0a, 0x001d, 0x0017, 0x0018 };
static const uint32_t kOGCoreTLSProfile7GroupCount = 4;
static const uint16_t kOGCoreTLSProfile7SignatureAlgorithms[] = { 0x0403, 0x0804, 0x0401, 0x0503, 0x0805, 0x0501, 0x0806, 0x0601 };
static const uint32_t kOGCoreTLSProfile7SignatureAlgorithmCount = 8;
static const uint16_t kOGCoreTLSProfile7Shares[] = { 0x0a0a, 0x001d };
static const uint32_t kOGCoreTLSProfile7ShareCount = 2;
static const uint16_t kOGCoreTLSProfile7Versions[] = { 0x0a0a, 0x0304, 0x0303, 0x0302, 0x0301 };
static const uint32_t kOGCoreTLSProfile7VersionCount = 5;
static const uint16_t kOGCoreTLSProfile7Compressions[] = { 0x0002 };
static const uint32_t kOGCoreTLSProfile7CompressionCount = 1;
static const uint16_t kOGCoreTLSProfile7GreaseExtension = 0x4469;
static const uint8_t kOGCoreTLSProfile7EchConfigIds[] = { 0 };
static const uint32_t kOGCoreTLSProfile7EchConfigCount = 0;
static const uint16_t kOGCoreTLSProfile7EchPayloadLengths[] = { 0 };
static const uint32_t kOGCoreTLSProfile7EchPayloadCount = 0;

typedef struct {
    const uint16_t *ciphers;
    uint32_t cipherCount;
    const uint8_t *extensions;
    uint32_t extensionCount;
    const uint16_t *groups;
    uint32_t groupCount;
    const uint16_t *signatureAlgorithms;
    uint32_t signatureAlgorithmCount;
    const uint16_t *shares;
    uint32_t shareCount;
    const uint16_t *versions;
    uint32_t versionCount;
    const uint16_t *compressions;
    uint32_t compressionCount;
    uint16_t greaseExtension;
    const uint8_t *echConfigIds;
    uint32_t echConfigCount;
    const uint16_t *echPayloadLengths;
    uint32_t echPayloadCount;
} OGTLSProfile;

static const OGTLSProfile kOGCoreTLSProfiles[8] = {
    { kOGCoreTLSProfile0Ciphers, kOGCoreTLSProfile0CipherCount, kOGCoreTLSProfile0Extensions, kOGCoreTLSProfile0ExtensionCount, kOGCoreTLSProfile0Groups, kOGCoreTLSProfile0GroupCount, kOGCoreTLSProfile0SignatureAlgorithms, kOGCoreTLSProfile0SignatureAlgorithmCount, kOGCoreTLSProfile0Shares, kOGCoreTLSProfile0ShareCount, kOGCoreTLSProfile0Versions, kOGCoreTLSProfile0VersionCount, kOGCoreTLSProfile0Compressions, kOGCoreTLSProfile0CompressionCount, kOGCoreTLSProfile0GreaseExtension, kOGCoreTLSProfile0EchConfigIds, kOGCoreTLSProfile0EchConfigCount, kOGCoreTLSProfile0EchPayloadLengths, kOGCoreTLSProfile0EchPayloadCount },
    { kOGCoreTLSProfile1Ciphers, kOGCoreTLSProfile1CipherCount, kOGCoreTLSProfile1Extensions, kOGCoreTLSProfile1ExtensionCount, kOGCoreTLSProfile1Groups, kOGCoreTLSProfile1GroupCount, kOGCoreTLSProfile1SignatureAlgorithms, kOGCoreTLSProfile1SignatureAlgorithmCount, kOGCoreTLSProfile1Shares, kOGCoreTLSProfile1ShareCount, kOGCoreTLSProfile1Versions, kOGCoreTLSProfile1VersionCount, kOGCoreTLSProfile1Compressions, kOGCoreTLSProfile1CompressionCount, kOGCoreTLSProfile1GreaseExtension, kOGCoreTLSProfile1EchConfigIds, kOGCoreTLSProfile1EchConfigCount, kOGCoreTLSProfile1EchPayloadLengths, kOGCoreTLSProfile1EchPayloadCount },
    { kOGCoreTLSProfile2Ciphers, kOGCoreTLSProfile2CipherCount, kOGCoreTLSProfile2Extensions, kOGCoreTLSProfile2ExtensionCount, kOGCoreTLSProfile2Groups, kOGCoreTLSProfile2GroupCount, kOGCoreTLSProfile2SignatureAlgorithms, kOGCoreTLSProfile2SignatureAlgorithmCount, kOGCoreTLSProfile2Shares, kOGCoreTLSProfile2ShareCount, kOGCoreTLSProfile2Versions, kOGCoreTLSProfile2VersionCount, kOGCoreTLSProfile2Compressions, kOGCoreTLSProfile2CompressionCount, kOGCoreTLSProfile2GreaseExtension, kOGCoreTLSProfile2EchConfigIds, kOGCoreTLSProfile2EchConfigCount, kOGCoreTLSProfile2EchPayloadLengths, kOGCoreTLSProfile2EchPayloadCount },
    { kOGCoreTLSProfile3Ciphers, kOGCoreTLSProfile3CipherCount, kOGCoreTLSProfile3Extensions, kOGCoreTLSProfile3ExtensionCount, kOGCoreTLSProfile3Groups, kOGCoreTLSProfile3GroupCount, kOGCoreTLSProfile3SignatureAlgorithms, kOGCoreTLSProfile3SignatureAlgorithmCount, kOGCoreTLSProfile3Shares, kOGCoreTLSProfile3ShareCount, kOGCoreTLSProfile3Versions, kOGCoreTLSProfile3VersionCount, kOGCoreTLSProfile3Compressions, kOGCoreTLSProfile3CompressionCount, kOGCoreTLSProfile3GreaseExtension, kOGCoreTLSProfile3EchConfigIds, kOGCoreTLSProfile3EchConfigCount, kOGCoreTLSProfile3EchPayloadLengths, kOGCoreTLSProfile3EchPayloadCount },
    { kOGCoreTLSProfile4Ciphers, kOGCoreTLSProfile4CipherCount, kOGCoreTLSProfile4Extensions, kOGCoreTLSProfile4ExtensionCount, kOGCoreTLSProfile4Groups, kOGCoreTLSProfile4GroupCount, kOGCoreTLSProfile4SignatureAlgorithms, kOGCoreTLSProfile4SignatureAlgorithmCount, kOGCoreTLSProfile4Shares, kOGCoreTLSProfile4ShareCount, kOGCoreTLSProfile4Versions, kOGCoreTLSProfile4VersionCount, kOGCoreTLSProfile4Compressions, kOGCoreTLSProfile4CompressionCount, kOGCoreTLSProfile4GreaseExtension, kOGCoreTLSProfile4EchConfigIds, kOGCoreTLSProfile4EchConfigCount, kOGCoreTLSProfile4EchPayloadLengths, kOGCoreTLSProfile4EchPayloadCount },
    { kOGCoreTLSProfile5Ciphers, kOGCoreTLSProfile5CipherCount, kOGCoreTLSProfile5Extensions, kOGCoreTLSProfile5ExtensionCount, kOGCoreTLSProfile5Groups, kOGCoreTLSProfile5GroupCount, kOGCoreTLSProfile5SignatureAlgorithms, kOGCoreTLSProfile5SignatureAlgorithmCount, kOGCoreTLSProfile5Shares, kOGCoreTLSProfile5ShareCount, kOGCoreTLSProfile5Versions, kOGCoreTLSProfile5VersionCount, kOGCoreTLSProfile5Compressions, kOGCoreTLSProfile5CompressionCount, kOGCoreTLSProfile5GreaseExtension, kOGCoreTLSProfile5EchConfigIds, kOGCoreTLSProfile5EchConfigCount, kOGCoreTLSProfile5EchPayloadLengths, kOGCoreTLSProfile5EchPayloadCount },
    { kOGCoreTLSProfile6Ciphers, kOGCoreTLSProfile6CipherCount, kOGCoreTLSProfile6Extensions, kOGCoreTLSProfile6ExtensionCount, kOGCoreTLSProfile6Groups, kOGCoreTLSProfile6GroupCount, kOGCoreTLSProfile6SignatureAlgorithms, kOGCoreTLSProfile6SignatureAlgorithmCount, kOGCoreTLSProfile6Shares, kOGCoreTLSProfile6ShareCount, kOGCoreTLSProfile6Versions, kOGCoreTLSProfile6VersionCount, kOGCoreTLSProfile6Compressions, kOGCoreTLSProfile6CompressionCount, kOGCoreTLSProfile6GreaseExtension, kOGCoreTLSProfile6EchConfigIds, kOGCoreTLSProfile6EchConfigCount, kOGCoreTLSProfile6EchPayloadLengths, kOGCoreTLSProfile6EchPayloadCount },
    { kOGCoreTLSProfile7Ciphers, kOGCoreTLSProfile7CipherCount, kOGCoreTLSProfile7Extensions, kOGCoreTLSProfile7ExtensionCount, kOGCoreTLSProfile7Groups, kOGCoreTLSProfile7GroupCount, kOGCoreTLSProfile7SignatureAlgorithms, kOGCoreTLSProfile7SignatureAlgorithmCount, kOGCoreTLSProfile7Shares, kOGCoreTLSProfile7ShareCount, kOGCoreTLSProfile7Versions, kOGCoreTLSProfile7VersionCount, kOGCoreTLSProfile7Compressions, kOGCoreTLSProfile7CompressionCount, kOGCoreTLSProfile7GreaseExtension, kOGCoreTLSProfile7EchConfigIds, kOGCoreTLSProfile7EchConfigCount, kOGCoreTLSProfile7EchPayloadLengths, kOGCoreTLSProfile7EchPayloadCount },
};

static const uint8_t kOGCoreTLSDelegatedCredentialExtension[184] = {
    0x05, 0x82, 0xdf, 0x13, 0x02, 0x01, 0x05, 0x82, 0xdf, 0x13, 0x02, 0x06, 0x05, 0x82, 0xdf, 0x13,
    0x02, 0x0d, 0x05, 0x82, 0xdf, 0x13, 0x02, 0x0e, 0x05, 0x82, 0xdf, 0x13, 0x02, 0x0f, 0x05, 0x82,
    0xdf, 0x13, 0x02, 0x12, 0x05, 0x82, 0xdf, 0x13, 0x02, 0x13, 0x05, 0x82, 0xdf, 0x13, 0x02, 0x14,
    0x08, 0x83, 0x9a, 0x64, 0x8c, 0x9b, 0x2d, 0x01, 0x07, 0x08, 0x83, 0x9a, 0x64, 0x8c, 0x9b, 0x2d,
    0x01, 0x08, 0x08, 0x83, 0x9a, 0x64, 0x8c, 0x9b, 0x2d, 0x01, 0x09, 0x08, 0x83, 0x9a, 0x64, 0x8c,
    0x9b, 0x2d, 0x01, 0x0a, 0x08, 0x83, 0x9a, 0x64, 0x8c, 0x9b, 0x2d, 0x01, 0x0b, 0x08, 0x83, 0x9a,
    0x64, 0x8c, 0x9b, 0x2d, 0x01, 0x0c, 0x08, 0x83, 0x9a, 0x64, 0x8c, 0x9b, 0x2d, 0x01, 0x0d, 0x08,
    0x83, 0x9a, 0x64, 0x8c, 0x9b, 0x2d, 0x01, 0x12, 0x08, 0x83, 0x9a, 0x64, 0x8c, 0x9b, 0x2d, 0x01,
    0x13, 0x04, 0xd6, 0x79, 0x09, 0x01, 0x04, 0xd6, 0x79, 0x09, 0x04, 0x04, 0xd6, 0x79, 0x09, 0x05,
    0x04, 0xd6, 0x79, 0x09, 0x06, 0x04, 0xd6, 0x79, 0x09, 0x07, 0x04, 0xd6, 0x79, 0x09, 0x08, 0x04,
    0xd6, 0x79, 0x09, 0x0a, 0x04, 0xd6, 0x79, 0x09, 0x0b, 0x04, 0xd6, 0x79, 0x09, 0x0c, 0x04, 0xd6,
    0x79, 0x09, 0x0d, 0x04, 0xd6, 0x79, 0x09, 0x0f,
};

static const uint16_t kOGCoreTLSRandomBaseCiphers[3] = { 0x1301, 0x1302, 0x1303 };
static const uint16_t kOGCoreTLSRandomCiphers[12] = { 0xc02c, 0xc030, 0xcca9, 0xcca8, 0xc013, 0xc014, 0xc009, 0xc00a, 0x009c, 0x009d, 0x002f, 0x0035 };
static const uint16_t kOGCoreTLSRandomGroups[3] = { 0x0017, 0x0018, 0x0019 };
static const uint16_t kOGCoreTLSRandomSignatureAlgorithms[10] = { 0x0403, 0x0804, 0x0401, 0x0503, 0x0805, 0x0501, 0x0806, 0x0601, 0x0603, 0x0807 };
static const uint8_t kOGCoreTLSRandomExtensions[9] = { 0x03, 0x04, 0x05, 0x06, 0x0b, 0x0d, 0x0f, 0x0e, 0x09 };
static const uint32_t kOGCoreTLSRandomProfileChoices[6] = { 0, 1, 2, 3, 5, 7 };

#endif
