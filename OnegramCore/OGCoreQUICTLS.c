// Reconstructed QUIC TLS 1.3 wrapper. Exported symbols match the binary.
#include "OGCoreQUICPrivate.h"

static int ogquic_p256_public_key(EVP_PKEY *key, unsigned char **out)
{
    EC_KEY *ec = EVP_PKEY_get1_EC_KEY(key);
    unsigned char *buffer;
    unsigned char *cursor;
    int length;
    if (ec == NULL) return 0;
    length = i2o_ECPublicKey(ec, NULL);
    if (length <= 0) {
        EC_KEY_free(ec);
        return 0;
    }
    buffer = CRYPTO_malloc(length, __FILE__, __LINE__);
    if (buffer == NULL) {
        EC_KEY_free(ec);
        return 0;
    }
    cursor = buffer;
    if (i2o_ECPublicKey(ec, &cursor) != length) {
        CRYPTO_free(buffer);
        EC_KEY_free(ec);
        return 0;
    }
    EC_KEY_free(ec);
    *out = buffer;
    return length;
}

static int ogquic_p256_set_peer_public_key(EVP_PKEY *key, const unsigned char *point, size_t length)
{
    EC_KEY *ec;
    const unsigned char *cursor;
    int result;
    if (key == NULL || point == NULL) return 0;
    ec = EVP_PKEY_get1_EC_KEY(key);
    if (ec == NULL) return 0;
    cursor = point;
    if (o2i_ECPublicKey(&ec, &cursor, (long)length) == NULL) {
        if (ec != NULL) EC_KEY_free(ec);
        return 0;
    }
    result = EVP_PKEY_set1_EC_KEY(key, ec);
    EC_KEY_free(ec);
    return result == 1;
}

OGQUICTLS *OGQUICTLSCreate(const OGQUICTLSConfig *a1) {
  size_t v1; // r11
  _DWORD *v3; // r4
  void *result; // r0
  const char *v5; // r0
  int v6; // r1
  int v7; // r2
  int v8; // r3
  int v9; // r6
  int v10; // r0
  int v11; // r1
  int v12; // r2
  int v13; // r3
  int v14; // r6
  int v15; // r0
  void *v16; // r0
  const char *v17; // r10
  size_t v18; // r5
  void *v19; // r6
  void *v20; // r0
  const void *v21; // r10
  size_t v22; // r5
  void *v23; // r6
  void *v24; // r0
  const void *v25; // r10
  size_t v26; // r5
  void *v27; // r6
  const void *v28; // r1
  const void *v29; // r1
  size_t v30; // r6
  void *v31; // r0
  void *v32; // r5
  bool v33; // zf
  const void *v34; // r10
  void *v35; // r0
  void *v36; // r6
  size_t v37; // r5
  size_t v38; // r0
  const void *v39; // r11
  void *v40; // r0
  void *v41; // r6
  int v42; // r1
  bool v43; // zf

  v3 = calloc(1u, 0x43Cu);
  result = NULL;
  if ( v3 != NULL )
  {
    v5 = *(const char **)a1;
    v6 = *((_DWORD *)a1 + 1);
    v7 = *((_DWORD *)a1 + 2);
    v8 = *((_DWORD *)a1 + 3);
    v9 = *((_DWORD *)a1 + 4);
    v3[5] = *((_DWORD *)a1 + 5);
    *v3 = v5;
    v3[1] = v6;
    v3[2] = v7;
    v3[3] = v8;
    v3[4] = v9;
    v10 = *((_DWORD *)a1 + 6);
    v11 = *((_DWORD *)a1 + 7);
    v12 = *((_DWORD *)a1 + 8);
    v13 = *((_DWORD *)a1 + 9);
    v14 = *((_DWORD *)a1 + 10);
    v3[11] = *((_DWORD *)a1 + 11);
    v3[6] = v10;
    v3[7] = v11;
    v3[8] = v12;
    v3[9] = v13;
    v3[10] = v14;
    v15 = *((_DWORD *)a1 + 12);
    v3[13] = *((_DWORD *)a1 + 13);
    v3[12] = v15;
    v16 = NULL;
    v17 = *(const char **)a1;
    if ( *(_DWORD *)a1 != 0 )
    {
      v18 = strlen(*(const char **)a1) + 1;
      v19 = malloc(v18);
      v16 = NULL;
      if ( v19 != NULL )
      {
        memcpy(v19, v17, v18);
        v16 = v19;
      }
    }
    v3[14] = v16;
    v20 = NULL;
    v21 = *((const void **)a1 + 1);
    if ( v21 != NULL )
    {
      v22 = strlen(*((const char **)a1 + 1)) + 1;
      v23 = malloc(v22);
      v20 = NULL;
      if ( v23 != NULL )
      {
        memcpy(v23, v21, v22);
        v20 = v23;
      }
    }
    v3[15] = v20;
    v24 = NULL;
    v25 = *((const void **)a1 + 5);
    if ( v25 != NULL )
    {
      v26 = strlen(*((const char **)a1 + 5)) + 1;
      v27 = malloc(v26);
      v24 = NULL;
      if ( v27 != NULL )
      {
        memcpy(v27, v25, v26);
        v24 = v27;
      }
    }
    v3[16] = v24;
    v28 = *((const void **)a1 + 3);
    if ( v28 != NULL )
    {
      memcpy(v3 + 17, v28, 0x20u);
      v3[25] = 1;
    }
    v29 = *((const void **)a1 + 4);
    if ( v29 != NULL )
    {
      memcpy(v3 + 26, v29, 0x20u);
      v3[34] = 1;
    }
    v30 = *((_DWORD *)a1 + 7);
    if ( v30 != 0 )
    {
      v31 = malloc(*((_DWORD *)a1 + 7));
      v3[45] = v31;
      if ( v31 != NULL )
      {
        memcpy(v31, *((const void **)a1 + 6), v30);
        v3[46] = *((_DWORD *)a1 + 7);
      }
    }
    v32 = *((void **)a1 + 8);
    v33 = v32 == NULL;
    if ( v32 != NULL )
    {
      v1 = *((_DWORD *)a1 + 10);
      v33 = v1 == 0;
    }
    if ( !v33 )
    {
      v34 = *((const void **)a1 + 9);
      v35 = NULL;
      if ( v34 != NULL )
      {
        v36 = malloc(v1);
        v35 = NULL;
        if ( v36 != NULL )
        {
          memcpy(v36, v34, v1);
          v35 = v36;
        }
      }
      v3[199] = v32;
      v3[200] = v35;
      v3[201] = v1;
      OGCoreTLSIdentityRetainKey(v32);
    }
    v37 = *((_DWORD *)a1 + 12);
    v38 = 0;
    if ( v37 != 0 )
    {
      v39 = *((const void **)a1 + 11);
      v40 = NULL;
      if ( v39 != NULL )
      {
        v41 = malloc(*((_DWORD *)a1 + 12));
        v40 = NULL;
        if ( v41 != NULL )
        {
          memcpy(v41, v39, v37);
          v40 = v41;
        }
      }
      v3[202] = v40;
      v38 = v37;
      v3[203] = v37;
    }
    *((_QWORD *)v3 + 4) = 0;
    v3[11] = 0;
    v42 = v3[14];
    v43 = v42 == 0;
    if ( v42 != 0 )
      v43 = v3[15] == 0;
    if ( v43 || *((_DWORD *)a1 + 7) != 0 && v3[45] == 0 || v3[199] != 0 && v3[200] == 0 || v38 != 0 && v3[202] == 0 )
    {
      OGQUICTLSDestroy(v3);
      return NULL;
    }
    else
    {
      SHA256_Init(v3 + 55);
      return v3;
    }
  }
  return result;
}



void OGQUICTLSDestroy(OGQUICTLS *a1) {
  unsigned int v2; // r6

  if ( a1 != NULL )
  {
    free(*((void **)a1 + 85));
    *((_DWORD *)a1 + 87) = 0;
    *((_DWORD *)a1 + 86) = 0;
    *((_DWORD *)a1 + 85) = 0;
    free(*((void **)a1 + 94));
    *((_DWORD *)a1 + 96) = 0;
    *((_DWORD *)a1 + 95) = 0;
    *((_DWORD *)a1 + 94) = 0;
    free(*((void **)a1 + 88));
    *((_DWORD *)a1 + 90) = 0;
    *((_DWORD *)a1 + 89) = 0;
    *((_DWORD *)a1 + 88) = 0;
    free(*((void **)a1 + 97));
    *((_DWORD *)a1 + 99) = 0;
    *((_DWORD *)a1 + 98) = 0;
    *((_DWORD *)a1 + 97) = 0;
    free(*((void **)a1 + 91));
    *((_DWORD *)a1 + 93) = 0;
    *((_DWORD *)a1 + 92) = 0;
    *((_DWORD *)a1 + 91) = 0;
    free(*((void **)a1 + 100));
    *((_DWORD *)a1 + 102) = 0;
    *((_DWORD *)a1 + 101) = 0;
    *((_DWORD *)a1 + 100) = 0;
    if ( *((_DWORD *)a1 + 180) != 0 )
    {
      v2 = 0;
      do
        free(*((void **)a1 + v2++ + 164));
      while ( v2 < *((_DWORD *)a1 + 180) );
    }
    free(*((void **)a1 + 14));
    free(*((void **)a1 + 15));
    free(*((void **)a1 + 16));
    free(*((void **)a1 + 45));
    free(*((void **)a1 + 162));
    free(*((void **)a1 + 200));
    free(*((void **)a1 + 202));
    EVP_PKEY_free(*((EVP_PKEY **)a1 + 181));
    OGCoreTLSIdentityReleaseKey(*((void **)a1 + 199));
    crypto_wipe(a1, 1084);
    free(a1);
  }
}



int OGQUICTLSStart(OGQUICTLS *a1) {
  int v2; // r5
  size_t v3; // r11
  size_t v4; // r0
  size_t v5; // r8
  bool v6; // cc
  int v7; // r0
  EVP_PKEY **v8; // r6
  void *v9; // r4
  char *v10; // r2
  unsigned int v11; // r1
  size_t v12; // r4
  bool v13; // cf
  void *v14; // r0
  char *v15; // r0
  char *v16; // r6
  unsigned int v17; // r5
  char *v18; // r0
  size_t v19; // r4
  void *v20; // r0
  _BYTE *v21; // r1
  size_t v22; // r4
  void *v23; // r0
  char *v24; // r0
  char *v25; // r1
  unsigned int v26; // r2
  char *v27; // r0
  size_t v28; // r4
  void *v29; // r0
  char *v30; // r3
  unsigned int v31; // r1
  size_t v32; // r4
  void *v33; // r0
  char *v34; // r1
  char *v35; // r2
  unsigned int v36; // r1
  size_t v37; // r4
  void *v38; // r0
  char *v39; // r0
  char *v40; // r1
  char *v41; // r0
  unsigned int v42; // r2
  size_t v43; // r4
  void *v44; // r0
  char *v45; // r0
  char *v46; // r1
  char *v47; // r0
  unsigned int v48; // r2
  size_t v49; // r4
  void *v50; // r0
  char *v51; // r0
  char *v52; // r1
  unsigned int v53; // r2
  char *v54; // r0
  size_t v55; // r4
  void *v56; // r0
  char *v57; // r0
  char *v58; // r1
  char *v59; // r0
  unsigned int v60; // r2
  size_t v61; // r4
  void *v62; // r0
  char *v63; // r1
  const void *v64; // r4
  unsigned int v65; // r2
  size_t v66; // r5
  void *v67; // r0
  char *v68; // r2
  unsigned int v69; // r1
  size_t v70; // r4
  void *v71; // r0
  unsigned int v72; // r1
  size_t v73; // r4
  void *v74; // r0
  char *v75; // r6
  unsigned int v76; // r5
  size_t v77; // r4
  void *v78; // r0
  char *v79; // r2
  size_t v80; // r4
  void *v81; // r0
  char *v82; // r0
  char *v83; // r1
  char *v84; // r0
  unsigned int v85; // r2
  size_t v86; // r4
  void *v87; // r0
  char *v88; // r0
  char *v89; // r1
  char v90; // r2
  char *v91; // r0
  unsigned int v92; // r2
  size_t v93; // r4
  void *v94; // r0
  char *v95; // r0
  char *v96; // r1
  char v97; // r2
  char *v98; // r0
  unsigned int v99; // r2
  size_t v100; // r4
  void *v101; // r0
  char *v102; // r0
  char *v103; // r1
  char *v104; // r0
  unsigned int v105; // r2
  size_t v106; // r4
  void *v107; // r0
  char *v108; // r0
  char *v109; // r1
  char *v110; // r0
  unsigned int v111; // r2
  size_t v112; // r4
  void *v113; // r0
  char *v114; // r0
  char *v115; // r4
  unsigned int v116; // r1
  char *v117; // r0
  size_t v118; // r4
  void *v119; // r0
  char *v120; // r1
  char *v121; // r0
  unsigned int v122; // r2
  size_t v123; // r4
  void *v124; // r0
  char *v125; // r0
  char *v126; // r1
  char *v127; // r0
  unsigned int v128; // r2
  size_t v129; // r4
  void *v130; // r0
  char *v131; // r0
  char *v132; // r5
  unsigned int v133; // r1
  char *v134; // r0
  size_t v135; // r5
  void *v136; // r0
  unsigned int v137; // r2
  size_t v138; // r4
  void *v139; // r0
  char *v140; // r0
  char *v141; // r1
  char *v142; // r0
  unsigned int v143; // r2
  size_t v144; // r4
  void *v145; // r0
  char *v146; // r0
  char *v147; // r1
  char *v148; // r0
  unsigned int v149; // r2
  size_t v150; // r4
  void *v151; // r0
  char *v152; // r0
  char *v153; // r1
  char *v154; // r0
  unsigned int v155; // r2
  size_t v156; // r4
  void *v157; // r0
  char *v158; // r1
  const void *v159; // r4
  unsigned int v160; // r2
  size_t v161; // r5
  void *v162; // r0
  char *v163; // r2
  unsigned int v164; // r1
  size_t v165; // r4
  void *v166; // r0
  char *v167; // r0
  char *v168; // r1
  int v169; // r2
  char *v170; // r0
  unsigned int v171; // r2
  size_t v172; // r4
  void *v173; // r0
  char *v174; // r1
  size_t v175; // r5
  const void *v176; // r4
  unsigned int v177; // r2
  size_t v178; // r6
  void *v179; // r0
  int16_t v181; // r0
  int16_t v182; // r0
  size_t v183; // r6
  int v184; // r2
  const void *v185; // r8
  unsigned int v186; // r1
  size_t v187; // r4
  char *v188; // r0
  void *v189; // [sp+0h] [bp-DCh]
  char *v190; // [sp+4h] [bp-D8h]
  EVP_PKEY *v191; // [sp+8h] [bp-D4h]
  _DWORD v192[8]; // [sp+10h] [bp-CCh] BYREF
  void *__ptr[2]; // [sp+30h] [bp-ACh]
  unsigned int v194; // [sp+38h] [bp-A4h]
  void *__src; // [sp+3Ch] [bp-A0h] BYREF
  uint32_t v196; // [sp+40h] [bp-9Ch]
  int16_t v197; // [sp+44h] [bp-98h]
  int16_t v198; // [sp+48h] [bp-94h]
  int16_t v199; // [sp+4Ch] [bp-90h]
  int16_t v200; // [sp+50h] [bp-8Ch]
  int16_t v201; // [sp+54h] [bp-88h]
  int16_t v202; // [sp+58h] [bp-84h]
  int16_t v203; // [sp+5Ch] [bp-80h]
  int16_t v204; // [sp+60h] [bp-7Ch]
  int16_t v205; // [sp+64h] [bp-78h]
  int16_t v206; // [sp+68h] [bp-74h]
  int16_t v207; // [sp+6Ch] [bp-70h]
  int16_t v208; // [sp+70h] [bp-6Ch]
  int16_t v209; // [sp+74h] [bp-68h]
  int16_t v210; // [sp+78h] [bp-64h]
  int16_t v211; // [sp+7Ch] [bp-60h]
  int16_t v212; // [sp+80h] [bp-5Ch]
  int16_t v213; // [sp+84h] [bp-58h]
  _BYTE v214[16]; // [sp+88h] [bp-54h] BYREF
  _BYTE v215[32]; // [sp+98h] [bp-44h] BYREF

  v2 = 0;
  v194 = 0;
  *(_QWORD *)__ptr = 0;
  v3 = strlen(*((const char **)a1 + 14));
  v4 = strlen(*((const char **)a1 + 15));
  v5 = v4;
  if ( v4 != 0 )
  {
    v6 = v4 > 0xFF;
    if ( v4 <= 0xFF )
      v6 = v3 > 0xFF;
    if ( !v6 )
    {
      if ( *((_DWORD *)a1 + 13) == 0 )
      {
        v8 = (EVP_PKEY **)((char *)a1 + 724);
LABEL_10:
        v191 = *v8;
        v192[0] = arc4random();
        v192[1] = arc4random();
        v192[2] = arc4random();
        v192[3] = arc4random();
        v192[4] = arc4random();
        v192[5] = arc4random();
        v192[6] = arc4random();
        v192[7] = arc4random();
        v196 = arc4random();
        *((_DWORD *)a1 + 47) = v196;
        v196 = arc4random();
        *((_DWORD *)a1 + 48) = v196;
        v196 = arc4random();
        *((_DWORD *)a1 + 49) = v196;
        v196 = arc4random();
        *((_DWORD *)a1 + 50) = v196;
        v196 = arc4random();
        *((_DWORD *)a1 + 51) = v196;
        v196 = arc4random();
        *((_DWORD *)a1 + 52) = v196;
        v196 = arc4random();
        *((_DWORD *)a1 + 53) = v196;
        v196 = arc4random();
        *((_DWORD *)a1 + 54) = v196;
        crypto_x25519_public_key(v215, (char *)a1 + 188);
        v10 = (char *)__ptr[1];
        v11 = v194;
        if ( (char *)__ptr[1] + 6 <= (void *)v194 )
        {
          v14 = __ptr[0];
        }
        else
        {
          if ( v194 == 0 )
            v11 = 1024;
          do
          {
            v12 = v11;
            v13 = (void *)v11 >= (char *)__ptr[1] + 6;
            v11 *= 2;
          }
          while ( !v13 );
          v14 = realloc(__ptr[0], v12);
          if ( v14 == NULL )
            goto LABEL_281;
          __ptr[0] = v14;
          v194 = v12;
          v10 = (char *)__ptr[1];
        }
        memcpy(&v10[(_DWORD)v14], ogquic_client_hello_prefix, 6u);
        v15 = (char *)__ptr[1];
        v16 = (char *)__ptr[1] + 6;
        __ptr[1] = (char *)__ptr[1] + 6;
        v17 = v194;
        v18 = v15 + 38;
        if ( (unsigned int)v18 <= v194 )
        {
          v20 = __ptr[0];
        }
        else
        {
          if ( v194 == 0 )
            v17 = 1024;
          do
          {
            v19 = v17;
            v13 = v17 >= (unsigned int)v18;
            v17 *= 2;
          }
          while ( !v13 );
          v20 = realloc(__ptr[0], v19);
          if ( v20 == NULL )
            goto LABEL_281;
          __ptr[0] = v20;
          v17 = v19;
          v194 = v19;
          v16 = (char *)__ptr[1];
        }
        memcpy(&v16[(_DWORD)v20], v192, 0x20u);
        v21 = v16 + 32;
        __ptr[1] = v16 + 32;
        if ( (unsigned int)(v16 + 33) <= v17 )
        {
          v23 = __ptr[0];
        }
        else
        {
          if ( v17 == 0 )
            v17 = 1024;
          do
          {
            v22 = v17;
            v13 = v17 >= (unsigned int)(v16 + 33);
            v17 *= 2;
          }
          while ( !v13 );
          v23 = realloc(__ptr[0], v22);
          if ( v23 == NULL )
            goto LABEL_281;
          __ptr[0] = v23;
          v194 = v22;
          v21 = __ptr[1];
        }
        v21[(_DWORD)v23] = 0;
        v24 = (char *)__ptr[1];
        v25 = (char *)++__ptr[1];
        v26 = v194;
        v27 = v24 + 9;
        if ( (unsigned int)v27 <= v194 )
        {
          v29 = __ptr[0];
        }
        else
        {
          if ( v194 == 0 )
            v26 = 1024;
          do
          {
            v28 = v26;
            v13 = v26 >= (unsigned int)v27;
            v26 *= 2;
          }
          while ( !v13 );
          v29 = realloc(__ptr[0], v28);
          if ( v29 == NULL )
            goto LABEL_281;
          __ptr[0] = v29;
          v194 = v28;
          v25 = (char *)__ptr[1];
        }
        *(_DWORD *)&v25[(_DWORD)v29] = 18023424;
        *(_DWORD *)&v25[(_DWORD)v29 + 4] = 66323;
        v189 = __ptr[1];
        v30 = (char *)__ptr[1] + 8;
        __ptr[1] = (char *)__ptr[1] + 8;
        v197 = 0;
        v31 = v194;
        if ( (unsigned int)v189 + 10 <= v194 )
        {
          v190 = v30;
          v34 = v30;
          v33 = __ptr[0];
        }
        else
        {
          v190 = v30;
          if ( v194 == 0 )
            v31 = 1024;
          do
          {
            v32 = v31;
            v13 = v31 >= (unsigned int)v189 + 10;
            v31 *= 2;
          }
          while ( !v13 );
          v33 = realloc(__ptr[0], v32);
          if ( v33 == NULL )
            goto LABEL_281;
          __ptr[0] = v33;
          v194 = v32;
          v34 = (char *)__ptr[1];
        }
        *(_WORD *)&v34[(_DWORD)v33] = v197;
        __ptr[1] = (char *)__ptr[1] + 2;
        if ( v3 != 0
          && inet_pton(2, *((const char **)a1 + 14), v214) != 1
          && inet_pton(30, *((const char **)a1 + 14), v214) != 1 )
        {
          v198 = 0;
          v35 = (char *)__ptr[1];
          v36 = v194;
          if ( (char *)__ptr[1] + 2 <= (void *)v194 )
          {
            v38 = __ptr[0];
          }
          else
          {
            if ( v194 == 0 )
              v36 = 1024;
            do
            {
              v37 = v36;
              v13 = (void *)v36 >= (char *)__ptr[1] + 2;
              v36 *= 2;
            }
            while ( !v13 );
            v38 = realloc(__ptr[0], v37);
            if ( v38 == NULL )
              goto LABEL_281;
            __ptr[0] = v38;
            v194 = v37;
            v35 = (char *)__ptr[1];
          }
          *(_WORD *)&v35[(_DWORD)v38] = v198;
          v39 = (char *)__ptr[1];
          v40 = (char *)__ptr[1] + 2;
          __ptr[1] = (char *)__ptr[1] + 2;
          LOBYTE(v199) = (uint16_t)(v3 + 5) >> 8;
          v41 = v39 + 4;
          HIBYTE(v199) = v3 + 5;
          v42 = v194;
          if ( (unsigned int)v41 <= v194 )
          {
            v44 = __ptr[0];
          }
          else
          {
            if ( v194 == 0 )
              v42 = 1024;
            do
            {
              v43 = v42;
              v13 = v42 >= (unsigned int)v41;
              v42 *= 2;
            }
            while ( !v13 );
            v44 = realloc(__ptr[0], v43);
            if ( v44 == NULL )
              goto LABEL_281;
            __ptr[0] = v44;
            v194 = v43;
            v40 = (char *)__ptr[1];
          }
          *(_WORD *)&v40[(_DWORD)v44] = v199;
          v45 = (char *)__ptr[1];
          v46 = (char *)__ptr[1] + 2;
          __ptr[1] = (char *)__ptr[1] + 2;
          LOBYTE(v200) = (uint16_t)(v3 + 3) >> 8;
          v47 = v45 + 4;
          HIBYTE(v200) = v3 + 3;
          v48 = v194;
          if ( (unsigned int)v47 <= v194 )
          {
            v50 = __ptr[0];
          }
          else
          {
            if ( v194 == 0 )
              v48 = 1024;
            do
            {
              v49 = v48;
              v13 = v48 >= (unsigned int)v47;
              v48 *= 2;
            }
            while ( !v13 );
            v50 = realloc(__ptr[0], v49);
            if ( v50 == NULL )
              goto LABEL_281;
            __ptr[0] = v50;
            v194 = v49;
            v46 = (char *)__ptr[1];
          }
          *(_WORD *)&v46[(_DWORD)v50] = v200;
          v51 = (char *)__ptr[1];
          v52 = (char *)__ptr[1] + 2;
          __ptr[1] = (char *)__ptr[1] + 2;
          v53 = v194;
          v54 = v51 + 3;
          if ( (unsigned int)v54 <= v194 )
          {
            v56 = __ptr[0];
          }
          else
          {
            if ( v194 == 0 )
              v53 = 1024;
            do
            {
              v55 = v53;
              v13 = v53 >= (unsigned int)v54;
              v53 *= 2;
            }
            while ( !v13 );
            v56 = realloc(__ptr[0], v55);
            if ( v56 == NULL )
              goto LABEL_281;
            __ptr[0] = v56;
            v194 = v55;
            v52 = (char *)__ptr[1];
          }
          v52[(_DWORD)v56] = 0;
          v57 = (char *)__ptr[1];
          v58 = (char *)++__ptr[1];
          LOBYTE(v201) = BYTE1(v3);
          v59 = v57 + 3;
          HIBYTE(v201) = v3;
          v60 = v194;
          if ( (unsigned int)v59 <= v194 )
          {
            v62 = __ptr[0];
          }
          else
          {
            if ( v194 == 0 )
              v60 = 1024;
            do
            {
              v61 = v60;
              v13 = v60 >= (unsigned int)v59;
              v60 *= 2;
            }
            while ( !v13 );
            v62 = realloc(__ptr[0], v61);
            if ( v62 == NULL )
              goto LABEL_281;
            __ptr[0] = v62;
            v194 = v61;
            v58 = (char *)__ptr[1];
          }
          *(_WORD *)&v58[(_DWORD)v62] = v201;
          v63 = (char *)__ptr[1] + 2;
          __ptr[1] = v63;
          v64 = *((const void **)a1 + 14);
          v65 = v194;
          if ( (unsigned int)&v63[v3] <= v194 )
          {
            v67 = __ptr[0];
          }
          else
          {
            if ( v194 == 0 )
              v65 = 1024;
            do
            {
              v66 = v65;
              v13 = v65 >= (unsigned int)&v63[v3];
              v65 *= 2;
            }
            while ( !v13 );
            v67 = realloc(__ptr[0], v66);
            if ( v67 == NULL )
              goto LABEL_281;
            __ptr[0] = v67;
            v194 = v66;
            v63 = (char *)__ptr[1];
          }
          memcpy(&v63[(_DWORD)v67], v64, v3);
          __ptr[1] = (char *)__ptr[1] + v3;
        }
        v68 = (char *)__ptr[1];
        if ( v191 != NULL )
        {
          v69 = v194;
          if ( (char *)__ptr[1] + 10 <= (void *)v194 )
          {
            v71 = __ptr[0];
          }
          else
          {
            if ( v194 == 0 )
              v69 = 1024;
            do
            {
              v70 = v69;
              v13 = (void *)v69 >= (char *)__ptr[1] + 10;
              v69 *= 2;
            }
            while ( !v13 );
            v71 = realloc(__ptr[0], v70);
            if ( v71 == NULL )
              goto LABEL_281;
            __ptr[0] = v71;
            v194 = v70;
            v68 = (char *)__ptr[1];
          }
          memcpy(&v68[(_DWORD)v71], ogquic_extension_supported_groups, 0xAu);
          v75 = (char *)__ptr[1] + 10;
        }
        else
        {
          v72 = v194;
          if ( (char *)__ptr[1] + 8 <= (void *)v194 )
          {
            v74 = __ptr[0];
          }
          else
          {
            if ( v194 == 0 )
              v72 = 1024;
            do
            {
              v73 = v72;
              v13 = (void *)v72 >= (char *)__ptr[1] + 8;
              v72 *= 2;
            }
            while ( !v13 );
            v74 = realloc(__ptr[0], v73);
            if ( v74 == NULL )
              goto LABEL_281;
            __ptr[0] = v74;
            v194 = v73;
            v68 = (char *)__ptr[1];
          }
          *(_DWORD *)&v68[(_DWORD)v74] = 67111424;
          *(_DWORD *)&v68[(_DWORD)v74 + 4] = 486539776;
          v75 = (char *)__ptr[1] + 8;
        }
        __ptr[1] = v75;
        v76 = v194;
        if ( (unsigned int)(v75 + 22) <= v194 )
        {
          v78 = __ptr[0];
        }
        else
        {
          if ( v194 == 0 )
            v76 = 1024;
          do
          {
            v77 = v76;
            v13 = v76 >= (unsigned int)(v75 + 22);
            v76 *= 2;
          }
          while ( !v13 );
          v78 = realloc(__ptr[0], v77);
          if ( v78 == NULL )
            goto LABEL_281;
          __ptr[0] = v78;
          v76 = v77;
          v194 = v77;
          v75 = (char *)__ptr[1];
        }
        memcpy(&v75[(_DWORD)v78], ogquic_extension_signature_algorithms, 0x16u);
        v79 = v75 + 22;
        __ptr[1] = v75 + 22;
        if ( (unsigned int)(v75 + 29) <= v76 )
        {
          v81 = __ptr[0];
        }
        else
        {
          if ( v76 == 0 )
            v76 = 1024;
          do
          {
            v80 = v76;
            v13 = v76 >= (unsigned int)(v75 + 29);
            v76 *= 2;
          }
          while ( !v13 );
          v81 = realloc(__ptr[0], v80);
          if ( v81 == NULL )
            goto LABEL_281;
          __ptr[0] = v81;
          v194 = v80;
          v79 = (char *)__ptr[1];
        }
        memcpy(&v79[(_DWORD)v81], ogquic_extension_supported_versions, 7u);
        v82 = (char *)__ptr[1];
        v83 = (char *)__ptr[1] + 7;
        __ptr[1] = (char *)__ptr[1] + 7;
        v202 = 13056;
        v84 = v82 + 9;
        v85 = v194;
        if ( (unsigned int)v84 <= v194 )
        {
          v87 = __ptr[0];
        }
        else
        {
          if ( v194 == 0 )
            v85 = 1024;
          do
          {
            v86 = v85;
            v13 = v85 >= (unsigned int)v84;
            v85 *= 2;
          }
          while ( !v13 );
          v87 = realloc(__ptr[0], v86);
          if ( v87 == NULL )
            goto LABEL_281;
          __ptr[0] = v87;
          v194 = v86;
          v83 = (char *)__ptr[1];
        }
        *(_WORD *)&v83[(_DWORD)v87] = v202;
        v88 = (char *)__ptr[1];
        v89 = (char *)__ptr[1] + 2;
        __ptr[1] = (char *)__ptr[1] + 2;
        LOBYTE(v203) = 0;
        v90 = 38;
        v91 = v88 + 4;
        if ( v191 != NULL )
          v90 = 107;
        HIBYTE(v203) = v90;
        v92 = v194;
        if ( (unsigned int)v91 <= v194 )
        {
          v94 = __ptr[0];
        }
        else
        {
          if ( v194 == 0 )
            v92 = 1024;
          do
          {
            v93 = v92;
            v13 = v92 >= (unsigned int)v91;
            v92 *= 2;
          }
          while ( !v13 );
          v94 = realloc(__ptr[0], v93);
          if ( v94 == NULL )
            goto LABEL_281;
          __ptr[0] = v94;
          v194 = v93;
          v89 = (char *)__ptr[1];
        }
        *(_WORD *)&v89[(_DWORD)v94] = v203;
        v95 = (char *)__ptr[1];
        v96 = (char *)__ptr[1] + 2;
        __ptr[1] = (char *)__ptr[1] + 2;
        LOBYTE(v204) = 0;
        v97 = 36;
        v98 = v95 + 4;
        if ( v191 != NULL )
          v97 = 105;
        HIBYTE(v204) = v97;
        v99 = v194;
        if ( (unsigned int)v98 <= v194 )
        {
          v101 = __ptr[0];
        }
        else
        {
          if ( v194 == 0 )
            v99 = 1024;
          do
          {
            v100 = v99;
            v13 = v99 >= (unsigned int)v98;
            v99 *= 2;
          }
          while ( !v13 );
          v101 = realloc(__ptr[0], v100);
          if ( v101 == NULL )
            goto LABEL_281;
          __ptr[0] = v101;
          v194 = v100;
          v96 = (char *)__ptr[1];
        }
        *(_WORD *)&v96[(_DWORD)v101] = v204;
        v102 = (char *)__ptr[1];
        v103 = (char *)__ptr[1] + 2;
        __ptr[1] = (char *)__ptr[1] + 2;
        v205 = 7424;
        v104 = v102 + 4;
        v105 = v194;
        if ( (unsigned int)v104 <= v194 )
        {
          v107 = __ptr[0];
        }
        else
        {
          if ( v194 == 0 )
            v105 = 1024;
          do
          {
            v106 = v105;
            v13 = v105 >= (unsigned int)v104;
            v105 *= 2;
          }
          while ( !v13 );
          v107 = realloc(__ptr[0], v106);
          if ( v107 == NULL )
            goto LABEL_281;
          __ptr[0] = v107;
          v194 = v106;
          v103 = (char *)__ptr[1];
        }
        *(_WORD *)&v103[(_DWORD)v107] = v205;
        v108 = (char *)__ptr[1];
        v109 = (char *)__ptr[1] + 2;
        __ptr[1] = (char *)__ptr[1] + 2;
        v206 = 0x2000;
        v110 = v108 + 4;
        v111 = v194;
        if ( (unsigned int)v110 <= v194 )
        {
          v113 = __ptr[0];
        }
        else
        {
          if ( v194 == 0 )
            v111 = 1024;
          do
          {
            v112 = v111;
            v13 = v111 >= (unsigned int)v110;
            v111 *= 2;
          }
          while ( !v13 );
          v113 = realloc(__ptr[0], v112);
          if ( v113 == NULL )
            goto LABEL_281;
          __ptr[0] = v113;
          v194 = v112;
          v109 = (char *)__ptr[1];
        }
        *(_WORD *)&v109[(_DWORD)v113] = v206;
        v114 = (char *)__ptr[1];
        v115 = (char *)__ptr[1] + 2;
        __ptr[1] = (char *)__ptr[1] + 2;
        v116 = v194;
        v117 = v114 + 34;
        if ( (unsigned int)v117 <= v194 )
        {
          v119 = __ptr[0];
        }
        else
        {
          if ( v194 == 0 )
            v116 = 1024;
          do
          {
            v118 = v116;
            v13 = v116 >= (unsigned int)v117;
            v116 *= 2;
          }
          while ( !v13 );
          v119 = realloc(__ptr[0], v118);
          if ( v119 == NULL )
            goto LABEL_281;
          __ptr[0] = v119;
          v194 = v118;
          v115 = (char *)__ptr[1];
        }
        memcpy(&v115[(_DWORD)v119], v215, 0x20u);
        v120 = v115 + 32;
        __ptr[1] = v115 + 32;
        if ( v191 != NULL )
        {
          v207 = 5888;
          v121 = v115 + 34;
          v122 = v194;
          if ( (unsigned int)(v115 + 34) <= v194 )
          {
            v124 = __ptr[0];
          }
          else
          {
            if ( v194 == 0 )
              v122 = 1024;
            do
            {
              v123 = v122;
              v13 = v122 >= (unsigned int)v121;
              v122 *= 2;
            }
            while ( !v13 );
            v124 = realloc(__ptr[0], v123);
            if ( v124 == NULL )
              goto LABEL_281;
            __ptr[0] = v124;
            v194 = v123;
            v120 = (char *)__ptr[1];
          }
          *(_WORD *)&v120[(_DWORD)v124] = v207;
          v125 = (char *)__ptr[1];
          v126 = (char *)__ptr[1] + 2;
          __ptr[1] = (char *)__ptr[1] + 2;
          v208 = 16640;
          v127 = v125 + 4;
          v128 = v194;
          if ( (unsigned int)v127 <= v194 )
          {
            v130 = __ptr[0];
          }
          else
          {
            if ( v194 == 0 )
              v128 = 1024;
            do
            {
              v129 = v128;
              v13 = v128 >= (unsigned int)v127;
              v128 *= 2;
            }
            while ( !v13 );
            v130 = realloc(__ptr[0], v129);
            if ( v130 == NULL )
              goto LABEL_281;
            __ptr[0] = v130;
            v194 = v129;
            v126 = (char *)__ptr[1];
          }
          *(_WORD *)&v126[(_DWORD)v130] = v208;
          v131 = (char *)__ptr[1];
          v132 = (char *)__ptr[1] + 2;
          __ptr[1] = (char *)__ptr[1] + 2;
          v133 = v194;
          v134 = v131 + 67;
          if ( (unsigned int)v134 <= v194 )
          {
            v136 = __ptr[0];
          }
          else
          {
            if ( v194 == 0 )
              v133 = 1024;
            do
            {
              v135 = v133;
              v13 = v133 >= (unsigned int)v134;
              v133 *= 2;
            }
            while ( !v13 );
            v136 = realloc(__ptr[0], v135);
            if ( v136 == NULL )
              goto LABEL_281;
            __ptr[0] = v136;
            v194 = v135;
            v132 = (char *)__ptr[1];
          }
          memcpy(&v132[(_DWORD)v136], (char *)a1 + 728, 0x41u);
          v120 = v132 + 65;
          __ptr[1] = v132 + 65;
        }
        v209 = 4096;
        v137 = v194;
        if ( (unsigned int)(v120 + 2) <= v194 )
        {
          v139 = __ptr[0];
        }
        else
        {
          if ( v194 == 0 )
            v137 = 1024;
          do
          {
            v138 = v137;
            v13 = v137 >= (unsigned int)(v120 + 2);
            v137 *= 2;
          }
          while ( !v13 );
          v139 = realloc(__ptr[0], v138);
          if ( v139 == NULL )
            goto LABEL_281;
          __ptr[0] = v139;
          v194 = v138;
          v120 = (char *)__ptr[1];
        }
        *(_WORD *)&v120[(_DWORD)v139] = v209;
        v140 = (char *)__ptr[1];
        v141 = (char *)__ptr[1] + 2;
        __ptr[1] = (char *)__ptr[1] + 2;
        LOBYTE(v210) = (uint16_t)(v5 + 3) >> 8;
        v142 = v140 + 4;
        HIBYTE(v210) = v5 + 3;
        v143 = v194;
        if ( (unsigned int)v142 <= v194 )
        {
          v145 = __ptr[0];
        }
        else
        {
          if ( v194 == 0 )
            v143 = 1024;
          do
          {
            v144 = v143;
            v13 = v143 >= (unsigned int)v142;
            v143 *= 2;
          }
          while ( !v13 );
          v145 = realloc(__ptr[0], v144);
          if ( v145 == NULL )
            goto LABEL_281;
          __ptr[0] = v145;
          v194 = v144;
          v141 = (char *)__ptr[1];
        }
        *(_WORD *)&v141[(_DWORD)v145] = v210;
        v146 = (char *)__ptr[1];
        v147 = (char *)__ptr[1] + 2;
        __ptr[1] = (char *)__ptr[1] + 2;
        LOBYTE(v211) = (uint16_t)(v5 + 1) >> 8;
        v148 = v146 + 4;
        HIBYTE(v211) = v5 + 1;
        v149 = v194;
        if ( (unsigned int)v148 <= v194 )
        {
          v151 = __ptr[0];
        }
        else
        {
          if ( v194 == 0 )
            v149 = 1024;
          do
          {
            v150 = v149;
            v13 = v149 >= (unsigned int)v148;
            v149 *= 2;
          }
          while ( !v13 );
          v151 = realloc(__ptr[0], v150);
          if ( v151 == NULL )
            goto LABEL_281;
          __ptr[0] = v151;
          v194 = v150;
          v147 = (char *)__ptr[1];
        }
        *(_WORD *)&v147[(_DWORD)v151] = v211;
        v152 = (char *)__ptr[1];
        v153 = (char *)__ptr[1] + 2;
        __ptr[1] = (char *)__ptr[1] + 2;
        v154 = v152 + 3;
        v155 = v194;
        if ( (unsigned int)v154 <= v194 )
        {
          v157 = __ptr[0];
        }
        else
        {
          if ( v194 == 0 )
            v155 = 1024;
          do
          {
            v156 = v155;
            v13 = v155 >= (unsigned int)v154;
            v155 *= 2;
          }
          while ( !v13 );
          v157 = realloc(__ptr[0], v156);
          if ( v157 == NULL )
            goto LABEL_281;
          __ptr[0] = v157;
          v194 = v156;
          v153 = (char *)__ptr[1];
        }
        v153[(_DWORD)v157] = v5;
        v158 = (char *)__ptr[1] + 1;
        __ptr[1] = v158;
        v159 = *((const void **)a1 + 15);
        v160 = v194;
        if ( (unsigned int)&v158[v5] <= v194 )
        {
          v162 = __ptr[0];
        }
        else
        {
          if ( v194 == 0 )
            v160 = 1024;
          do
          {
            v161 = v160;
            v13 = v160 >= (unsigned int)&v158[v5];
            v160 *= 2;
          }
          while ( !v13 );
          v162 = realloc(__ptr[0], v161);
          if ( v162 == NULL )
            goto LABEL_281;
          __ptr[0] = v162;
          v194 = v161;
          v158 = (char *)__ptr[1];
        }
        memcpy(&v158[(_DWORD)v162], v159, v5);
        __ptr[1] = (char *)__ptr[1] + v5;
        v212 = 14592;
        v163 = (char *)__ptr[1];
        v164 = v194;
        if ( (char *)__ptr[1] + 2 <= (void *)v194 )
        {
          v166 = __ptr[0];
        }
        else
        {
          if ( v194 == 0 )
            v164 = 1024;
          do
          {
            v165 = v164;
            v13 = (void *)v164 >= (char *)__ptr[1] + 2;
            v164 *= 2;
          }
          while ( !v13 );
          v166 = realloc(__ptr[0], v165);
          if ( v166 == NULL )
            goto LABEL_281;
          __ptr[0] = v166;
          v194 = v165;
          v163 = (char *)__ptr[1];
        }
        *(_WORD *)&v163[(_DWORD)v166] = v212;
        v167 = (char *)__ptr[1];
        v168 = (char *)__ptr[1] + 2;
        __ptr[1] = (char *)__ptr[1] + 2;
        v169 = *((_DWORD *)a1 + 46);
        v170 = v167 + 4;
        LOBYTE(v213) = BYTE1(v169);
        HIBYTE(v213) = v169;
        v171 = v194;
        if ( (unsigned int)v170 <= v194 )
        {
          v173 = __ptr[0];
        }
        else
        {
          if ( v194 == 0 )
            v171 = 1024;
          do
          {
            v172 = v171;
            v13 = v171 >= (unsigned int)v170;
            v171 *= 2;
          }
          while ( !v13 );
          v173 = realloc(__ptr[0], v172);
          if ( v173 == NULL )
            goto LABEL_281;
          __ptr[0] = v173;
          v194 = v172;
          v168 = (char *)__ptr[1];
        }
        *(_WORD *)&v168[(_DWORD)v173] = v213;
        v174 = (char *)__ptr[1] + 2;
        __ptr[1] = (char *)__ptr[1] + 2;
        v175 = *((_DWORD *)a1 + 46);
        if ( v175 == 0 )
          goto LABEL_286;
        v176 = *((const void **)a1 + 45);
        v177 = v194;
        if ( (unsigned int)&v174[v175] <= v194 )
        {
          v179 = __ptr[0];
          goto LABEL_285;
        }
        if ( v194 == 0 )
          v177 = 1024;
        do
        {
          v178 = v177;
          v13 = v177 >= (unsigned int)&v174[v175];
          v177 *= 2;
        }
        while ( !v13 );
        v179 = realloc(__ptr[0], v178);
        if ( v179 != NULL )
        {
          __ptr[0] = v179;
          v194 = v178;
          v174 = (char *)__ptr[1];
LABEL_285:
          memcpy(&v174[(_DWORD)v179], v176, v175);
          LOWORD(v174) = LOWORD(__ptr[1]) + v175;
          __ptr[1] = (char *)__ptr[1] + v175;
LABEL_286:
          v181 = (_WORD)v174 - (_WORD)v190 - 2;
          *((_BYTE *)__ptr[0] + (unsigned int)v190) = HIBYTE(v181);
          *((_BYTE *)__ptr[0] + (unsigned int)v189 + 9) = v181;
          v182 = LOWORD(__ptr[1]) - 4;
          *((_BYTE *)__ptr[0] + 1) = ((unsigned int)__ptr[1] - 4) >> 16;
          *((_BYTE *)__ptr[0] + 2) = HIBYTE(v182);
          *((_BYTE *)__ptr[0] + 3) = v182;
          SHA256_Update((int)a1 + 220, __ptr[0], (size_t)__ptr[1]);
          v183 = (size_t)__ptr[1];
          v2 = 1;
          if ( __ptr[1] != NULL )
          {
            v184 = *((_DWORD *)a1 + 95);
            v185 = __ptr[0];
            v186 = *((_DWORD *)a1 + 96);
            if ( (char *)__ptr[1] + v184 <= (void *)v186 )
            {
              v188 = *((char **)a1 + 94);
            }
            else
            {
              if ( v186 == 0 )
                v186 = 1024;
              do
              {
                v187 = v186;
                v13 = (void *)v186 >= (char *)__ptr[1] + v184;
                v186 *= 2;
              }
              while ( !v13 );
              v188 = (char *)realloc(*((void **)a1 + 94), v187);
              v2 = 0;
              if ( v188 == NULL )
                goto LABEL_296;
              *((_DWORD *)a1 + 94) = v188;
              *((_DWORD *)a1 + 96) = v187;
              v184 = *((_DWORD *)a1 + 95);
            }
            memcpy(&v188[v184], v185, v183);
            v2 = 1;
            *((_DWORD *)a1 + 95) += v183;
          }
LABEL_296:
          free(__ptr[0]);
          v194 = 0;
          goto LABEL_282;
        }
LABEL_281:
        free(__ptr[0]);
        v2 = 0;
        v194 = 0;
LABEL_282:
        *(_QWORD *)__ptr = 0;
        return v2;
      }
      __src = NULL;
      EVP_PKEY_free(*((EVP_PKEY **)a1 + 181));
      v7 = (int)(uintptr_t)OGCoreTLSIdentityGenerateKey();
      *((_DWORD *)a1 + 181) = v7;
      if ( v7 != 0 )
      {
        v8 = (EVP_PKEY **)((char *)a1 + 724);
        if ( ogquic_p256_public_key((EVP_PKEY *)(uintptr_t)v7, (unsigned char **)&__src) == 65 )
        {
          v9 = __src;
          memcpy((char *)a1 + 728, __src, 0x41u);
          CRYPTO_free(v9);
          goto LABEL_10;
        }
        CRYPTO_free(__src);
        EVP_PKEY_free(*v8);
        v2 = 0;
        *v8 = NULL;
        ERR_clear_error();
      }
      else
      {
        ERR_clear_error();
        return 0;
      }
    }
  }
  return v2;
}



int OGQUICTLSReceive(OGQUICTLS *a1, uint32_t a2, const void *a3, size_t a4) {
  char *v4; // r10
  int result; // r0
  char *v8; // r3
  void **v9; // r6
  unsigned int v10; // r2
  unsigned int v11; // r1
  size_t *v12; // r11
  size_t v13; // r4
  bool v14; // cf
  char *v15; // r0
  unsigned int *v16; // r4
  const void *v17; // r6
  uint8_t *v18; // r4
  unsigned int v19; // r8
  unsigned int v20; // r5
  bool v21; // zf
  bool v22; // zf
  int v23; // r1
  uint8_t *v24; // r5
  int v25; // r0
  int v26; // r3
  unsigned int v27; // r4
  unsigned int v28; // r1
  int v29; // r11
  uint8_t *v30; // r6
  int v31; // r10
  unsigned int v32; // r8
  int v33; // r4
  bool v34; // zf
  uint8_t *v35; // r8
  EVP_PKEY *v36; // r5
  int v37; // r0
  int v38; // r4
  unsigned int v39; // r6
  const EVP_MD *v40; // r0
  int v41; // r0
  const EVP_MD *v42; // r0
  int v43; // r11
  uint8_t *v44; // r6
  uint8_t *v45; // r11
  unsigned int v46; // r9
  int v47; // r0
  bool v48; // zf
  unsigned int v49; // r3
  _BOOL4 v50; // r4
  int v51; // r0
  unsigned int v52; // r8
  char *v53; // r11
  uint8_t *v54; // r10
  size_t v55; // r5
  size_t v56; // r4
  _BOOL4 v57; // r1
  size_t v58; // r0
  size_t v59; // r0
  void *v60; // r0
  size_t v61; // r3
  uint8_t *v62; // r1
  size_t v63; // r2
  void *v64; // r0
  int v65; // r0
  bool v66; // zf
  int v67; // r0
  const EVP_MD *v68; // r0
  int v69; // r0
  const EVP_MD *v70; // r0
  int v71; // r0
  size_t v72; // r3
  int v73; // r5
  char *v74; // r4
  char *v75; // r0
  size_t v76; // r10
  char *v77; // r11
  size_t v78; // r6
  unsigned int v79; // r5
  char *v80; // r8
  int v81; // r0
  bool v82; // zf
  int v83; // r0
  int v84; // r11
  unsigned int v85; // r8
  char *v86; // r3
  unsigned int v87; // r5
  int v88; // r0
  bool v89; // zf
  void *v90; // r0
  size_t v91; // r4
  int v92; // r0
  int v93; // r0
  bool v94; // zf
  int v95; // r0
  int v96; // r8
  int v97; // r5
  X509 *v98; // r4
  unsigned int v99; // r5
  void *v100; // r0
  int v101; // r0
  bool v102; // zf
  int v103; // r0
  int v104; // r0
  unsigned int v105; // r0
  size_t v106; // r4
  size_t v107; // r11
  char *v108; // r6
  size_t v109; // r8
  size_t v110; // r10
  char *v111; // r5
  size_t v112; // r2
  char *v113; // r11
  size_t v114; // r4
  size_t v115; // r6
  char *v116; // r0
  int v117; // r0
  size_t v118; // r4
  char *v119; // r5
  uint8_t *v120; // r10
  unsigned int v121; // r6
  size_t v122; // r0
  void *v123; // r0
  int v124; // r0
  int16_t v125; // r11
  int v126; // r0
  size_t v127; // r5
  size_t v128; // r1
  char *v129; // r4
  int v130; // r6
  EVP_PKEY *pubkey; // r8
  int v132; // r10
  int v133; // r0
  EVP_MD_CTX *v134; // r4
  int v135; // r2
  unsigned int v136; // r1
  size_t v137; // r6
  char *v138; // r0
  int v139; // r1
  unsigned int v140; // r2
  size_t v141; // r6
  char *v142; // r0
  size_t v143; // r5
  int v144; // r2
  unsigned int v145; // r1
  size_t v146; // r4
  char *v147; // r0
  int v148; // r1
  unsigned int v149; // r2
  size_t v150; // r4
  char *v151; // r0
  int v152; // r0
  const EVP_MD *v153; // r0
  int v154; // r2
  unsigned int v155; // r1
  size_t v156; // r4
  char *v157; // r0
  size_t v158; // r4
  const char *v159; // r0
  const char *v160; // r0
  const char *v161; // r0
  EVP_PKEY *v162; // r0
  int v163; // r0
  const char *v164; // r0
  const char *v165; // r0
  void *v166; // r0
  const char *v167; // r0
  const void *v168; // [sp+38h] [bp-694h]
  void *v169; // [sp+3Ch] [bp-690h]
  void *__s2; // [sp+40h] [bp-68Ch]
  uint8_t *v171; // [sp+4Ch] [bp-680h]
  uint8_t *v172; // [sp+50h] [bp-67Ch]
  uint8_t *v173; // [sp+5Ch] [bp-670h]
  void *v174; // [sp+60h] [bp-66Ch]
  void *v175; // [sp+64h] [bp-668h]
  void *v176; // [sp+68h] [bp-664h]
  unsigned int *v178; // [sp+70h] [bp-65Ch]
  void **v179; // [sp+74h] [bp-658h]
  size_t v180; // [sp+78h] [bp-654h]
  void *__src; // [sp+7Ch] [bp-650h]
  unsigned int v182; // [sp+80h] [bp-64Ch]
  unsigned int v183; // [sp+80h] [bp-64Ch]
  char *v184; // [sp+84h] [bp-648h]
  void *v185; // [sp+88h] [bp-644h]
  void *v186; // [sp+88h] [bp-644h]
  void *v187; // [sp+88h] [bp-644h]
  void *v188; // [sp+88h] [bp-644h]
  uint8_t a; // [sp+8Ch] [bp-640h]
  X509 *aa; // [sp+8Ch] [bp-640h]
  X509 *ab; // [sp+8Ch] [bp-640h]
  X509 *ac; // [sp+8Ch] [bp-640h]
  X509 *ad; // [sp+8Ch] [bp-640h]
  X509 *ae; // [sp+8Ch] [bp-640h]
  size_t __n; // [sp+90h] [bp-63Ch]
  size_t __na; // [sp+90h] [bp-63Ch]
  _BYTE v198[3]; // [sp+9Ch] [bp-630h] BYREF
  _BYTE v199[3]; // [sp+A0h] [bp-62Ch] BYREF
  unsigned int v200; // [sp+A4h] [bp-628h] BYREF
  int v201; // [sp+A8h] [bp-624h] BYREF
  _BYTE v202[112]; // [sp+ACh] [bp-620h] BYREF
  int v203; // [sp+11Ch] [bp-5B0h] BYREF
  int v204; // [sp+120h] [bp-5ACh] BYREF
  uint8_t v205[32]; // [sp+124h] [bp-5A8h] BYREF
  uint8_t v206[36]; // [sp+144h] [bp-588h] BYREF
  char v207[32]; // [sp+168h] [bp-564h] BYREF
  uint8_t v208[32]; // [sp+188h] [bp-544h] BYREF
  uint8_t v209[32]; // [sp+1A8h] [bp-524h] BYREF
  uint8_t v210[32]; // [sp+1C8h] [bp-504h] BYREF
  uint8_t md[32]; // [sp+1E8h] [bp-4E4h] BYREF
  uint8_t d[32]; // [sp+208h] [bp-4C4h] BYREF
  unsigned int __dst[257]; // [sp+228h] [bp-4A4h] BYREF
  _DWORD v214[33]; // [sp+62Ch] [bp-A0h] BYREF

  v4 = (char *)a1;
  result = 0;
  if ( *((_DWORD *)a1 + 83) == 6 || a2 > 2 )
    return result;
  v8 = &v4[12 * a2];
  v9 = (void **)(v8 + 340);
  v10 = *((_DWORD *)v8 + 86);
  v178 = (unsigned int *)(v8 + 344);
  if ( a4 != 0 )
  {
    v11 = *((_DWORD *)v8 + 87);
    if ( v10 + a4 <= v11 )
    {
      v179 = (void **)(v8 + 340);
      v15 = (char *)*v9;
      v16 = (unsigned int *)(v8 + 344);
    }
    else
    {
      v12 = (size_t *)(v8 + 348);
      if ( v11 == 0 )
        v11 = 1024;
      do
      {
        v13 = v11;
        v14 = v11 >= v10 + a4;
        v11 *= 2;
      }
      while ( !v14 );
      v15 = (char *)realloc(*v9, v13);
      if ( v15 == NULL )
      {
        v160 = "out of memory";
LABEL_273:
        *((_DWORD *)v4 + 83) = 6;
        *((_DWORD *)v4 + 270) = v160;
        return 0;
      }
      *v9 = v15;
      *v12 = v13;
      v16 = v178;
      v179 = v9;
      v10 = *v178;
    }
    v178 = v16;
    memcpy(&v15[v10], a3, a4);
    v10 = *v16 + a4;
    *v16 = v10;
  }
  else
  {
    v179 = (void **)(v8 + 340);
  }
  result = 1;
  if ( v10 < 4 )
    return result;
  v17 = v4 + 220;
  __src = v4 + 220;
  v172 = (uint8_t *)(v4 + 584);
  v171 = (uint8_t *)(v4 + 488);
  __s2 = v4 + 68;
  v169 = v4 + 104;
  v168 = v4 + 140;
  v176 = v4 + 820;
  v184 = v4 + 188;
  v175 = v4 + 552;
  v174 = v4 + 456;
  v173 = (uint8_t *)(v4 + 616);
  while ( 1 )
  {
    v18 = (uint8_t *)*v179;
    v19 = (*((uint8_t *)*v179 + 2) << 8)
        | (*((uint8_t *)*v179 + 1) << 16)
        | *((uint8_t *)*v179 + 3);
    if ( v19 >= 0x10001 )
    {
      v160 = "handshake message too large";
      goto LABEL_273;
    }
    result = 1;
    if ( v10 < v19 + 4 )
      return result;
    v180 = v19 + 4;
    a = *v18;
    v20 = *v18;
    v21 = v20 == 4;
    if ( v20 == 4 )
      v21 = *((_DWORD *)v4 + 83) == 5;
    if ( !v21 )
      break;
    v61 = v19 + 4;
    if ( v10 <= v180 )
    {
      *v178 = 0;
      return 1;
    }
    v62 = &v18[v180];
    v63 = v10 - v180;
    v64 = *v179;
LABEL_267:
    v158 = v61;
    memmove(v64, v62, v63);
    v10 = *v178 - v158;
    result = 1;
    *v178 = v10;
    if ( v10 <= 3 )
      return result;
  }
  memcpy(__dst, v17, 0x70u);
  SHA256_Final(v205, __dst);
  SHA256_Update((int)v17, *v179, v180);
  if ( v20 > 7 )
  {
    v44 = v18;
    v45 = v18 + 4;
    __n = (size_t)v18;
    if ( v20 <= 0x13 )
    {
      v46 = v19;
      switch ( a )
      {
        case 8u:
          v47 = *((_DWORD *)v4 + 83);
          v48 = v47 == 1;
          if ( v47 == 1 )
            v48 = a2 == 1;
          if ( !v48 )
            goto LABEL_269;
          if ( v19 <= 1 || (v49 = (v18[5] | (v18[4] << 8)) + 2, v183 = v49, v49 > v19) )
          {
            v159 = "bad EncryptedExtensions";
            goto LABEL_270;
          }
          if ( v49 < 6 )
            goto LABEL_294;
          v50 = false;
          v51 = 2;
          v52 = 6;
          while ( 1 )
          {
            v53 = v4;
            v54 = &v44[v51];
            v55 = v44[v51 + 7] | (v44[v51 + 6] << 8);
            if ( v55 + v52 > v49 )
              break;
            ab = (X509 *)(v51 + 4);
            v186 = (void *)(v54[5] | (v44[v51 + 4] << 8));
            if ( v186 == (void *)16 && v55 >= 3 )
            {
              v56 = v54[10];
              v57 = false;
              if ( v56 + 3 <= v55 )
              {
                v58 = strlen(*((const char **)v53 + 15));
                v57 = false;
                if ( v56 == v58 )
                  v57 = memcmp(v54 + 11, *((const void **)v53 + 15), v56) == 0;
              }
              v50 = v57;
            }
            v4 = v53;
            if ( v186 == (void *)57 )
            {
              free(*((void **)v53 + 162));
              v59 = v55;
              if ( v55 == 0 )
                v59 = 1;
              v60 = malloc(v59);
              *((_DWORD *)v53 + 162) = v60;
              if ( v60 == NULL )
              {
                v159 = "out of memory";
                goto LABEL_270;
              }
              memcpy(v60, (const void *)(__n + v52 + 4), v55);
              *((_DWORD *)v53 + 163) = v55;
            }
            v49 = v183;
            v51 = (int)ab + v55;
            v44 = (uint8_t *)__n;
            v52 = (unsigned int)&ab->sig_alg + v55;
            if ( v52 > v183 )
            {
              if ( v50 )
              {
                v43 = (int)__src;
                if ( *((_DWORD *)v4 + 162) == 0 )
                {
                  v159 = "server sent no QUIC transport parameters";
                  goto LABEL_270;
                }
                *((_DWORD *)v4 + 83) = 2;
LABEL_264:
                crypto_wipe(v205, 32);
LABEL_265:
                v61 = v180;
                if ( *v178 > v180 )
                {
                  v64 = *v179;
                  v63 = *v178 - v180;
                  v17 = (const void *)v43;
                  v62 = (uint8_t *)*v179 + v180;
                  goto LABEL_267;
                }
                *v178 = 0;
                return 1;
              }
LABEL_294:
              v159 = "server did not accept ALPN";
              goto LABEL_270;
            }
          }
          v164 = "bad extension";
          goto LABEL_320;
        case 0xBu:
          v81 = *((_DWORD *)v4 + 83);
          v82 = v81 == 2;
          if ( v81 == 2 )
            v82 = a2 == 1;
          if ( !v82 )
            goto LABEL_269;
          if ( v19 <= 3 || (v83 = *v45, v84 = v83 + 4, v83 + 4 > v19) )
          {
            v159 = "bad Certificate";
            goto LABEL_270;
          }
          v85 = v83 + 7;
          v86 = v4;
          v87 = (v18[v83 + 7] | (v18[v83 + 6] << 8) | (v18[v83 + 5] << 16)) + v84;
          ad = (X509 *)v87;
          if ( v87 > v46 )
          {
            v165 = "bad Certificate";
          }
          else
          {
            while ( 1 )
            {
              if ( v85 > v87 )
              {
                v4 = v86;
                if ( *((_DWORD *)v86 + 180) == 0 )
                {
                  v159 = "server sent no certificate";
                  goto LABEL_270;
                }
                v43 = (int)__src;
                *((_DWORD *)v86 + 83) = 3;
                goto LABEL_264;
              }
              v118 = (v44[v84 + 5] << 8) | (v44[v84 + 4] << 16) | v44[v84 + 6];
              if ( v85 + v118 + 2 > v87 )
                break;
              v119 = v86;
              v120 = v44;
              v121 = *((_DWORD *)v86 + 180);
              if ( v121 <= 7 )
              {
                v122 = v118;
                if ( v118 == 0 )
                  v122 = 1;
                *(_DWORD *)&v86[4 * v121 + 656] = malloc(v122);
                v123 = *(void **)&v119[4 * *((_DWORD *)v119 + 180) + 656];
                if ( v123 == NULL )
                {
                  *((_DWORD *)v119 + 83) = 6;
                  *((_DWORD *)v119 + 270) = "out of memory";
                  goto LABEL_271;
                }
                memcpy(v123, &v120[v85 + 4], v118);
                v124 = *((_DWORD *)v119 + 180);
                *((_DWORD *)v119 + 180) = v124 + 1;
                *(_DWORD *)&v119[4 * v124 + 688] = v118;
              }
              v44 = v120;
              v86 = v119;
              v87 = (unsigned int)ad;
              v117 = v84 + v118 + (v120[v84 + 8 + v118] | (v120[v84 + 7 + v118] << 8));
              v85 = v117 + 8;
              v84 = v117 + 5;
            }
            v165 = "bad certificate entry";
          }
          *((_DWORD *)v86 + 83) = 6;
          *((_DWORD *)v86 + 270) = v165;
          goto LABEL_271;
        case 0xDu:
          v88 = *((_DWORD *)v4 + 83);
          v89 = v88 == 2;
          if ( v88 == 2 )
            v89 = a2 == 1;
          if ( !v89 )
            goto LABEL_269;
          v90 = *((void **)v4 + 199);
          if ( v90 == NULL )
          {
            v159 = "server requires a client certificate";
            goto LABEL_270;
          }
          if ( *((_DWORD *)v4 + 204) != 0 || v19 == 0 || (v91 = *v45, v43 = (int)__src, v91 + 1 > v19) )
          {
            v159 = "bad CertificateRequest";
            goto LABEL_270;
          }
          v92 = OGCoreTLSIdentityScheme(v90);
          if ( OGCoreTLSIdentityAccepted(&v44[v91 + 5], v19 - 1 - v91, v92) == 0 )
          {
            v159 = "server does not accept the client key";
            goto LABEL_270;
          }
          memcpy(v176, v44 + 5, v91);
          *((_DWORD *)v4 + 269) = v91;
          *((_DWORD *)v4 + 204) = 1;
          goto LABEL_264;
        case 0xFu:
          v93 = *((_DWORD *)v4 + 83);
          v94 = v93 == 3;
          if ( v93 == 3 )
            v94 = a2 == 1;
          if ( !v94 )
            goto LABEL_269;
          v95 = *((_DWORD *)v4 + 164);
          v204 = v95;
          v203 = 0;
          if ( v19 <= 3 || (unsigned int)(v187 = (void *)(v18[7] | (v18[6] << 8))) + 4 > v19 )
          {
            v159 = "bad CertificateVerify";
            goto LABEL_270;
          }
          v96 = v18[4];
          v97 = v18[5];
          SHA256((const unsigned char *)v95, *((_DWORD *)v4 + 172), v168);
          *((_DWORD *)v4 + 43) = 1;
          if ( *((_DWORD *)v4 + 25) != 0 && memcmp(v168, __s2, 0x20u) != 0 )
          {
            v159 = "certificate does not match pinned SHA-256";
            goto LABEL_270;
          }
          v98 = d2i_X509(NULL, (const unsigned char **)&v204, *((_DWORD *)v4 + 172));
          if ( v98 == NULL )
          {
            v159 = "bad server certificate";
            goto LABEL_270;
          }
          v99 = v97 | (v96 << 8);
          if ( *((_DWORD *)v4 + 202) == 0 )
            goto LABEL_136;
          {
            EVP_PKEY *pinned_key = X509_get_pubkey(v98);
            int pinned_match = pinned_key != NULL && OGCoreTLSIdentityMatches(pinned_key, *((const void **)v4 + 202), *((_DWORD *)v4 + 203)) != 0;
            if ( pinned_key != NULL )
              EVP_PKEY_free(pinned_key);
            if ( !pinned_match )
            {
              X509_free(v98);
              v159 = "server key does not match the pinned key";
              goto LABEL_270;
            }
          }
          if ( *((_DWORD *)v4 + 202) == 0 )
          {
LABEL_136:
            if ( *((_DWORD *)v4 + 25) == 0 )
            {
              if ( *((_DWORD *)v4 + 2) != 0 )
                goto LABEL_139;
              if ( ogquic_verify_certificate((int)v4, v98) == 0 )
              {
                X509_free(v98);
                v159 = "server certificate is not trusted";
                goto LABEL_270;
              }
              v101 = *((_DWORD *)v4 + 202);
              v102 = v101 == 0;
              if ( v101 == 0 )
                v102 = *((_DWORD *)v4 + 25) == 0;
              if ( v102 && *((_DWORD *)v4 + 2) != 0 )
              {
LABEL_139:
                if ( *((_DWORD *)v4 + 34) != 0 && memcmp(v168, v169, 0x20u) != 0 && ogquic_verify_certificate((int)v4, v98) == 0 )
                {
                  X509_free(v98);
                  *((_DWORD *)v4 + 44) = 1;
                  v159 = "server certificate changed";
                  goto LABEL_270;
                }
              }
            }
          }
          if ( v99 > 0x803 )
          {
            if ( v99 == 2054 )
            {
              v125 = 2054;
              v126 = EVP_sha512();
              goto LABEL_201;
            }
            v104 = 2053;
            if ( v99 == 2053 )
            {
LABEL_186:
              v125 = v99;
              v126 = EVP_sha384();
LABEL_201:
              v130 = v126;
              memset(v214, 32, 64);
              strcpy((char *)&v214[16], "TLS 1.3, server CertificateVerify");
              memcpy((char *)&v214[24] + 2, v205, 0x20u);
              ae = v98;
              pubkey = X509_get_pubkey(v98);
              v132 = 0;
              v133 = EVP_MD_CTX_new();
              v134 = (EVP_MD_CTX *)v133;
              if ( v133 != 0 && pubkey != NULL )
              {
                v132 = 0;
                if ( EVP_DigestVerifyInit(v133, (int)&v203, v130, NULL, (int)pubkey) == 1 )
                {
                  if ( (uint16_t)(v125 - 2052) > 2u
                    || (v132 = 0, EVP_PKEY_CTX_set_rsa_padding(v203, 6) == 1)
                    && (v132 = 0, EVP_PKEY_CTX_set_rsa_pss_saltlen(v203, -1) == 1) )
                  {
                    v132 = 0;
                    if ( EVP_DigestVerifyUpdate(v134, v214, 0x82u) == 1 )
                    {
                      v132 = EVP_DigestVerifyFinal(v134, (const void *)(__n + 8), (unsigned int)v187);
                      if ( v132 != 1 )
                        v132 = 0;
                    }
                  }
                }
              }
              if ( v134 != NULL )
                EVP_MD_CTX_free(v134);
              if ( pubkey != NULL )
                EVP_PKEY_free(pubkey);
              X509_free(ae);
              ERR_clear_error();
              if ( v132 != 0 )
              {
                v4 = (char *)a1;
                *((_DWORD *)a1 + 83) = 4;
                crypto_wipe(v205, 32);
                v43 = (int)__src;
                goto LABEL_265;
              }
              v53 = (char *)a1;
              v164 = "bad server signature";
LABEL_320:
              *((_DWORD *)v53 + 83) = 6;
              *((_DWORD *)v53 + 270) = v164;
              goto LABEL_271;
            }
            v103 = 2052;
            if ( v99 != 2052 )
            {
LABEL_318:
              X509_free(v98);
              v159 = "unsupported signature algorithm";
              goto LABEL_270;
            }
          }
          else
          {
            v103 = 1027;
            if ( v99 != 1027 )
            {
              v104 = 1283;
              if ( v99 == 1283 )
                goto LABEL_186;
              goto LABEL_318;
            }
          }
          v125 = v99;
          v126 = EVP_sha256();
          goto LABEL_201;
        default:
          goto LABEL_269;
      }
    }
    if ( v20 != 20 )
      goto LABEL_269;
    v65 = *((_DWORD *)v4 + 83);
    v66 = v65 == 4;
    if ( v65 == 4 )
      v66 = a2 == 1;
    if ( !v66 )
    {
LABEL_269:
      v159 = "unexpected handshake message";
      goto LABEL_270;
    }
    __dst[0] = 32;
    v67 = OGQUICHKDFExpandLabel(v175, "finished", NULL, 0, d, 0x20u);
    v68 = (const EVP_MD *)EVP_sha256();
    HMAC(v68, d, 32, v205, 0x20u, md, __dst);
    if ( v19 != 32 || crypto_verify32(md, v45) != 0 )
    {
      v159 = "bad server Finished";
      goto LABEL_270;
    }
    memcpy(__dst, __src, 0x70u);
    SHA256_Final(v208, __dst);
    SHA256((const unsigned char *)"", 0, v207);
    v69 = OGQUICHKDFExpandLabel(v173, "derived", v207, 0x20u, v210, 0x20u);
    __dst[0] = 32;
    v70 = (const EVP_MD *)EVP_sha256();
    HMAC(v70, v210, 32, ogquic_zero32, 0x20u, v209, __dst);
    OGQUICHKDFExpandLabel(v209, "c ap traffic", v208, 0x20u, v171, 0x20u);
    v43 = (int)__src;
    OGQUICHKDFExpandLabel(v209, "s ap traffic", v208, 0x20u, v172, 0x20u);
    if ( *((_DWORD *)v4 + 204) == 0 )
    {
LABEL_255:
      v206[0] = 20;
      v206[1] = 0;
      v206[2] = 0;
      v206[3] = 32;
      __dst[0] = 32;
      v152 = OGQUICHKDFExpandLabel(v174, "finished", NULL, 0, d, 0x20u);
      v153 = (const EVP_MD *)EVP_sha256();
      HMAC(v153, d, 32, v208, 0x20u, &v206[4], __dst);
      SHA256_Update(v43, v206, 0x24u);
      v154 = *((_DWORD *)v4 + 98);
      v155 = *((_DWORD *)v4 + 99);
      if ( v154 + 36 <= v155 )
      {
        v157 = *((char **)v4 + 97);
      }
      else
      {
        if ( v155 == 0 )
          v155 = 1024;
        do
        {
          v156 = v155;
          v14 = v155 >= v154 + 36;
          v155 *= 2;
        }
        while ( !v14 );
        v157 = (char *)realloc(*((void **)v4 + 97), v156);
        if ( v157 == NULL )
        {
          v159 = "out of memory";
          goto LABEL_270;
        }
        *((_DWORD *)v4 + 97) = v157;
        *((_DWORD *)v4 + 99) = v156;
        v154 = *((_DWORD *)v4 + 98);
      }
      memcpy(&v157[v154], v206, 0x24u);
      *((_DWORD *)v4 + 98) += 36;
      *((_DWORD *)v4 + 105) = 1;
      crypto_wipe(v209, 32);
      *((_DWORD *)v4 + 83) = 5;
      goto LABEL_264;
    }
    v71 = OGCoreTLSIdentityScheme(*((void **)v4 + 199));
    v72 = *((_DWORD *)v4 + 201);
    ac = (X509 *)v71;
    v200 = 0;
    v73 = *((_DWORD *)v4 + 269);
    __na = v72;
    v199[0] = (v72 + 5) >> 16;
    v199[1] = (uint16_t)(v72 + 5) >> 8;
    v199[2] = v72 + 5;
    v198[0] = BYTE2(v72);
    v198[1] = BYTE1(v72);
    v198[2] = v72;
    v74 = (char *)realloc(NULL, 0x400u);
    if ( v74 == NULL )
      goto LABEL_322;
    v75 = v4;
    *v74 = v73;
    v76 = *((_DWORD *)v4 + 269);
    v77 = v75;
    if ( v76 != 0 )
    {
      v79 = v76 + 1;
      v105 = 1024;
      if ( v76 + 1 <= 0x400 )
      {
        v78 = 1024;
        v80 = v74;
      }
      else
      {
        do
        {
          v78 = v105;
          v14 = v105 >= v79;
          v105 *= 2;
        }
        while ( !v14 );
        v80 = (char *)realloc(v74, v78);
        if ( v80 == NULL )
        {
          free(v74);
          v4 = v77;
          goto LABEL_322;
        }
      }
      memcpy(v80 + 1, v176, v76);
    }
    else
    {
      v78 = 1024;
      v79 = 1;
      v80 = v74;
    }
    v106 = v79 + 3;
    v4 = v77;
    if ( v79 + 3 <= v78 )
    {
      v107 = v78;
      v108 = v80;
    }
    else
    {
      if ( v78 == 0 )
        v78 = 1024;
      do
      {
        v107 = v78;
        v14 = v78 >= v106;
        v78 *= 2;
      }
      while ( !v14 );
      v108 = (char *)realloc(v80, v107);
      if ( v108 == NULL )
      {
        free(v80);
        goto LABEL_322;
      }
    }
    memcpy(&v108[v79], v199, 3u);
    v109 = v79 + 6;
    if ( v79 + 6 <= v107 )
    {
      v110 = v107;
      v111 = v108;
    }
    else
    {
      if ( v107 == 0 )
        v107 = 1024;
      do
      {
        v110 = v107;
        v14 = v107 >= v109;
        v107 *= 2;
      }
      while ( !v14 );
      v111 = (char *)realloc(v108, v110);
      if ( v111 == NULL )
      {
        v166 = v108;
        goto LABEL_312;
      }
    }
    memcpy(&v111[v106], v198, 3u);
    v112 = __na;
    if ( __na == 0 )
    {
      v113 = v111;
      v114 = v110;
      v115 = v109;
      goto LABEL_189;
    }
    v115 = v109 + __na;
    v188 = *((void **)a1 + 200);
    if ( v109 + __na <= v110 )
    {
      v114 = v110;
      v113 = v111;
LABEL_188:
      memcpy(&v113[v109], v188, v112);
LABEL_189:
      v4 = (char *)a1;
      v127 = v115 + 2;
      if ( v115 + 2 <= v114 )
      {
        v129 = v113;
      }
      else
      {
        if ( v114 == 0 )
          v114 = 1024;
        do
        {
          v128 = v114;
          v14 = v114 >= v127;
          v114 *= 2;
        }
        while ( !v14 );
        v129 = (char *)realloc(v113, v128);
        if ( v129 == NULL )
        {
          free(v113);
          goto LABEL_322;
        }
      }
      *(_WORD *)&v129[v115] = 0;
      v43 = (int)__src;
      LOBYTE(v201) = 11;
      BYTE1(v201) = (v115 + 2) >> 16;
      BYTE2(v201) = (uint16_t)(v115 + 2) >> 8;
      HIBYTE(v201) = v115 + 2;
      SHA256_Update((int)__src, &v201, 4u);
      SHA256_Update((int)__src, v129, v115 + 2);
      v135 = *((_DWORD *)a1 + 98);
      v136 = *((_DWORD *)a1 + 99);
      if ( v135 + 4 <= v136 )
      {
        v138 = *((char **)a1 + 97);
      }
      else
      {
        if ( v136 == 0 )
          v136 = 1024;
        do
        {
          v137 = v136;
          v14 = v136 >= v135 + 4;
          v136 *= 2;
        }
        while ( !v14 );
        v138 = (char *)realloc(*((void **)a1 + 97), v137);
        if ( v138 == NULL )
          goto LABEL_321;
        *((_DWORD *)a1 + 97) = v138;
        *((_DWORD *)a1 + 99) = v137;
        v135 = *((_DWORD *)a1 + 98);
      }
      *(_DWORD *)&v138[v135] = v201;
      v139 = *((_DWORD *)a1 + 98) + 4;
      *((_DWORD *)a1 + 98) = v139;
      if ( v127 == 0 )
      {
LABEL_235:
        free(v129);
        memcpy(v202, __src, sizeof(v202));
        SHA256_Final(d, v202);
        if ( OGCoreTLSIdentitySign(*((void **)a1 + 199), (unsigned int)ac, d, 0x20u, &__dst[1], 0x400u, &v200) == 0 )
        {
          v167 = "unable to sign the client certificate proof";
          goto LABEL_324;
        }
        LOBYTE(__dst[0]) = BYTE1(ac);
        BYTE1(__dst[0]) = (_BYTE)ac;
        v143 = v200 + 4;
        BYTE2(__dst[0]) = BYTE1(v200);
        HIBYTE(__dst[0]) = v200;
        LOBYTE(v201) = 15;
        BYTE1(v201) = (v200 + 4) >> 16;
        BYTE2(v201) = (uint16_t)(v200 + 4) >> 8;
        HIBYTE(v201) = v200 + 4;
        SHA256_Update((int)__src, &v201, 4u);
        SHA256_Update((int)__src, __dst, v143);
        v144 = *((_DWORD *)a1 + 98);
        v145 = *((_DWORD *)a1 + 99);
        if ( v144 + 4 <= v145 )
        {
          v147 = *((char **)a1 + 97);
          goto LABEL_244;
        }
        if ( v145 == 0 )
          v145 = 1024;
        do
        {
          v146 = v145;
          v14 = v145 >= v144 + 4;
          v145 *= 2;
        }
        while ( !v14 );
        v147 = (char *)realloc(*((void **)a1 + 97), v146);
        if ( v147 != NULL )
        {
          *((_DWORD *)a1 + 97) = v147;
          *((_DWORD *)a1 + 99) = v146;
          v144 = *((_DWORD *)a1 + 98);
LABEL_244:
          *(_DWORD *)&v147[v144] = v201;
          v148 = *((_DWORD *)a1 + 98) + 4;
          *((_DWORD *)a1 + 98) = v148;
          if ( v143 == 0 )
          {
LABEL_254:
            memcpy(__dst, __src, 0x70u);
            SHA256_Final(v208, __dst);
            goto LABEL_255;
          }
          v149 = *((_DWORD *)a1 + 99);
          if ( v148 + v143 <= v149 )
          {
            v151 = *((char **)a1 + 97);
            goto LABEL_253;
          }
          if ( v149 == 0 )
            v149 = 1024;
          do
          {
            v150 = v149;
            v14 = v149 >= v148 + v143;
            v149 *= 2;
          }
          while ( !v14 );
          v151 = (char *)realloc(*((void **)a1 + 97), v150);
          if ( v151 != NULL )
          {
            *((_DWORD *)a1 + 97) = v151;
            *((_DWORD *)a1 + 99) = v150;
            v148 = *((_DWORD *)a1 + 98);
LABEL_253:
            memcpy(&v151[v148], __dst, v143);
            *((_DWORD *)a1 + 98) += v143;
            goto LABEL_254;
          }
        }
LABEL_322:
        v167 = "out of memory";
LABEL_324:
        *((_DWORD *)v4 + 83) = 6;
        *((_DWORD *)v4 + 270) = v167;
        crypto_wipe(v209, 32);
        goto LABEL_271;
      }
      v140 = *((_DWORD *)a1 + 99);
      if ( v139 + v127 <= v140 )
      {
        v142 = *((char **)a1 + 97);
        goto LABEL_234;
      }
      if ( v140 == 0 )
        v140 = 1024;
      do
      {
        v141 = v140;
        v14 = v140 >= v139 + v127;
        v140 *= 2;
      }
      while ( !v14 );
      v142 = (char *)realloc(*((void **)a1 + 97), v141);
      if ( v142 != NULL )
      {
        *((_DWORD *)a1 + 97) = v142;
        *((_DWORD *)a1 + 99) = v141;
        v139 = *((_DWORD *)a1 + 98);
LABEL_234:
        memcpy(&v142[v139], v129, v127);
        *((_DWORD *)a1 + 98) += v127;
        goto LABEL_235;
      }
LABEL_321:
      free(v129);
      goto LABEL_322;
    }
    if ( v110 == 0 )
      v110 = 1024;
    do
    {
      v114 = v110;
      v14 = v110 >= v115;
      v110 *= 2;
    }
    while ( !v14 );
    v116 = (char *)realloc(v111, v114);
    v112 = __na;
    v113 = v116;
    if ( v116 != NULL )
      goto LABEL_188;
    v166 = v111;
LABEL_312:
    free(v166);
    v4 = (char *)a1;
    goto LABEL_322;
  }
  v22 = v20 == 2;
  if ( v20 == 2 )
    v22 = (*((_DWORD *)v4 + 83) | a2) == 0;
  if ( !v22 )
    goto LABEL_269;
  if ( v19 <= 0x22 )
  {
    v159 = "short ServerHello";
    goto LABEL_270;
  }
  if ( memcmp(v18 + 6, ogquic_hello_retry_random, 0x20u) == 0 )
  {
    v159 = "server requested HelloRetryRequest";
    goto LABEL_270;
  }
  v23 = v18[38];
  v24 = v18;
  v25 = v23 + 40;
  if ( v23 + 40 > v19 )
  {
    v159 = "bad ServerHello";
    goto LABEL_270;
  }
  v26 = v18[v25] | (v18[v23 + 39] << 8);
  *((_DWORD *)v4 + 84) = v26;
  if ( (v26 | 2) != 0x1303 )
  {
    v159 = "unsupported cipher suite";
    goto LABEL_270;
  }
  v27 = (v18[v23 + 43] | (v18[v23 + 42] << 8)) + v25;
  v182 = v27;
  if ( v27 > v19 )
  {
    v159 = "bad ServerHello extensions";
    goto LABEL_270;
  }
  v28 = v23 + 44;
  v29 = 0;
  v185 = NULL;
  if ( v28 > v27 )
  {
LABEL_57:
    v4 = (char *)a1;
    EVP_PKEY_free(*((EVP_PKEY **)a1 + 181));
    *((_DWORD *)a1 + 181) = 0;
    if ( v185 == (void *)772 && v29 != 0 )
    {
      __dst[0] = 32;
      v40 = (const EVP_MD *)EVP_sha256();
      HMAC(v40, ogquic_zero32, 32, ogquic_zero32, 0x20u, md, __dst);
      SHA256((const unsigned char *)"", 0, v208);
      v41 = OGQUICHKDFExpandLabel(md, "derived", v208, 0x20u, v210, 0x20u);
      __dst[0] = 32;
      v42 = (const EVP_MD *)EVP_sha256();
      HMAC(v42, v210, 32, d, 0x20u, v173, __dst);
      memcpy(__dst, __src, 0x70u);
      SHA256_Final(v209, __dst);
      OGQUICHKDFExpandLabel(v173, "c hs traffic", v209, 0x20u, (uint8_t *)v174, 0x20u);
      v43 = (int)__src;
      OGQUICHKDFExpandLabel(v173, "s hs traffic", v209, 0x20u, (uint8_t *)v175, 0x20u);
      *((_DWORD *)a1 + 104) = 1;
      crypto_wipe(d, 32);
      crypto_wipe(v184, 32);
      *((_DWORD *)a1 + 83) = 1;
      goto LABEL_264;
    }
    v159 = "server did not negotiate TLS 1.3 with a supported key exchange";
LABEL_270:
    *((_DWORD *)v4 + 83) = 6;
    *((_DWORD *)v4 + 270) = v159;
    goto LABEL_271;
  }
  while ( 1 )
  {
    v30 = &v24[v25];
    v31 = v24[v25 + 7] | (v24[v25 + 6] << 8);
    if ( v31 + v28 > v27 )
    {
      v161 = "bad extension";
      goto LABEL_290;
    }
    aa = (X509 *)(v25 + 4);
    v32 = v28 + 4;
    v33 = v30[5] | (v24[v25 + 4] << 8);
    if ( v33 == 43 && v31 == 2 )
      v185 = (void *)(v30[9] | (v24[v32] << 8));
    v34 = v33 == 51;
    if ( v33 == 51 )
      v34 = v31 == 36;
    if ( v34 && (v30[9] | (v24[v32] << 8)) == 0x1D && (v30[11] | (v30[10] << 8)) == 0x20 )
    {
      crypto_x25519(d, v184, v30 + 12);
      v29 = 1;
    }
    if ( v33 == 51
      && *((_DWORD *)a1 + 181) != 0
      && v31 == 69
      && (v30[9] | (v24[v32] << 8)) == 0x17
      && (v30[11] | (v30[10] << 8)) == 0x41 )
    {
      break;
    }
LABEL_56:
    v27 = v182;
    v25 = (int)aa + v31;
    v28 = (unsigned int)&aa->sig_alg + v31;
    if ( v28 > v182 )
      goto LABEL_57;
  }
  v35 = v24;
  v36 = EVP_PKEY_new();
  __dst[0] = 32;
  if ( v36 == NULL )
  {
    EVP_PKEY_CTX_free(0);
    v162 = NULL;
    goto LABEL_288;
  }
  if ( EVP_PKEY_copy_parameters(v36, *((const EVP_PKEY **)a1 + 181)) != 1
    || ogquic_p256_set_peer_public_key(v36, v30 + 12, 65) != 1
    || (v37 = EVP_PKEY_CTX_new(*((_DWORD *)a1 + 181), 0), v38 = v37, v37 == 0) )
  {
    v163 = 0;
    goto LABEL_287;
  }
  if ( EVP_PKEY_derive_init(v37) == 1 && EVP_PKEY_derive_set_peer(v38, v36) == 1 && EVP_PKEY_derive(v38, d, __dst) == 1 )
  {
    v39 = __dst[0];
    EVP_PKEY_CTX_free(v38);
    EVP_PKEY_free(v36);
    ERR_clear_error();
    v29 = 1;
    v24 = v35;
    if ( v39 != 32 )
      goto LABEL_289;
    goto LABEL_56;
  }
  v163 = v38;
LABEL_287:
  EVP_PKEY_CTX_free(v163);
  v162 = v36;
LABEL_288:
  EVP_PKEY_free(v162);
  ERR_clear_error();
LABEL_289:
  v161 = "bad P-256 key share";
LABEL_290:
  *((_DWORD *)a1 + 83) = 6;
  *((_DWORD *)a1 + 270) = v161;
LABEL_271:
  crypto_wipe(v205, 32);
  return 0;
}



OGQUICBuffer *OGQUICTLSOutput(OGQUICTLS *a1, uint32_t a2) {
  void *result; // r0

  result = NULL;
  if ( a2 <= 2 )
    return (char *)a1 + 12 * a2 + 376;
  return result;
}



int OGQUICTLSSecrets(OGQUICTLS *a1, int a2, void *a3, void *a4) {
  int v5; // r3
  char *v6; // r5

  v5 = 0;
  if ( (unsigned int)(a2 - 1) <= 1 )
  {
    v5 = 0;
    if ( *((_DWORD *)a1 + a2 + 103) != 0 )
    {
      v6 = (char *)a1 + 32 * a2;
      memcpy(a3, v6 + 424, 0x20u);
      memcpy(a4, v6 + 520, 0x20u);
      return 1;
    }
  }
  return v5;
}



int OGQUICTLSCipher(OGQUICTLS *a1) {
  return *((_DWORD *)a1 + 84);
}



bool OGQUICTLSComplete(OGQUICTLS *a1) {
  return *((_DWORD *)a1 + 83) == 5;
}



const void *OGQUICTLSPeerTransportParameters(OGQUICTLS *a1, uint32_t *a2) {
  *a2 = *((_DWORD *)a1 + 163);
  return *((const void **)a1 + 162);
}



bool OGQUICTLSPeerCertificateHash(OGQUICTLS *a1, uint8_t *a2) {
  int v2; // r2

  v2 = 0;
  if ( a1 != NULL )
  {
    v2 = 0;
    if ( *((_DWORD *)a1 + 43) != 0 )
    {
      memcpy(a2, (char *)a1 + 140, 0x20u);
      return 1;
    }
  }
  return v2;
}



bool OGQUICTLSCertificateChanged(OGQUICTLS *a1) {
  int result; // r0

  result = 0;
  if ( a1 != NULL )
    return *((_DWORD *)a1 + 44) != 0;
  return result;
}



const char *OGQUICTLSError(OGQUICTLS *a1) {
  return *((const char **)a1 + 270);
}



