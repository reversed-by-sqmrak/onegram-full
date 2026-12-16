#include "VLESSMLKEM.h"
#include "monocypher.h"
#include <openssl/rand.h>
#include <stddef.h>
#define MLK_CONFIG_FILE "VLESSMLKEMConfig.h"
#include "mlkem_native.c"

int VLMLKEMKeyPair(uint8_t publicKey[VL_MLKEM_PUBLIC_BYTES], uint8_t privateKey[VL_MLKEM_PRIVATE_BYTES]) {
    uint8_t seed[64];
    if (RAND_bytes(seed, sizeof(seed)) != 1) { crypto_wipe(seed, sizeof(seed)); return 0; }
    int result = VLMLKEM768_keypair_derand(publicKey, privateKey, seed);
    crypto_wipe(seed, sizeof(seed));
    return result == 0;
}

int VLMLKEMDecapsulate(uint8_t shared[32], const uint8_t ciphertext[VL_MLKEM_CIPHER_BYTES], const uint8_t privateKey[VL_MLKEM_PRIVATE_BYTES]) {
    return VLMLKEM768_dec(shared, ciphertext, privateKey) == 0;
}

int VLMLKEMCheckPublicKey(const uint8_t publicKey[VL_MLKEM_PUBLIC_BYTES]) {
    mlk_polyvec polynomialVector;
    uint8_t roundTrip[VL_MLKEM_PUBLIC_BYTES - 32];
    VLMLKEM768_polyvec_frombytes(&polynomialVector, publicKey);
    VLMLKEM768_polyvec_reduce(&polynomialVector);
    VLMLKEM768_polyvec_tobytes(roundTrip, &polynomialVector);
    uint8_t difference = 0;
    for (size_t i = 0; i < sizeof(roundTrip); i++) difference |= (uint8_t)(publicKey[i] ^ roundTrip[i]);
    crypto_wipe(roundTrip, sizeof(roundTrip));
    crypto_wipe(&polynomialVector, sizeof(polynomialVector));
    return difference == 0;
}

int VLMLKEMEncapsulate(uint8_t ciphertext[VL_MLKEM_CIPHER_BYTES], uint8_t shared[32], const uint8_t publicKey[VL_MLKEM_PUBLIC_BYTES]) {
    uint8_t seed[32];
    if (RAND_bytes(seed, sizeof(seed)) != 1) {
        crypto_wipe(seed, sizeof(seed));
        return 0;
    }
    int result = VLMLKEM768_enc_derand(ciphertext, shared, publicKey, seed);
    crypto_wipe(seed, sizeof(seed));
    return result == 0;
}
