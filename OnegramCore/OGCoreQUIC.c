// Reconstructed Vangram Core QUIC transport. Exported symbols match the binary.
#include "OGCoreQUICPrivate.h"

static int ogquic_install_initial_keys(int a1);
static int ogquic_process_tls(int *a1);
static void ogquic_process_ack(int a1, _DWORD *a2, unsigned int a3, unsigned int a4);
static unsigned int ogquic_process_frame(unsigned int a1, _DWORD *a2, int a3);
static unsigned int ogquic_build_packets(size_t *a1, int a2, char *a3, unsigned int a4, unsigned int a5, int64_t a6);
static void ogquic_release_stream(int a1, _DWORD *a2);
static int ogquic_range_remove(int a1, unsigned int a2, unsigned int a3, unsigned int a4, unsigned int a5);
static int ogquic_range_add(void **a1, unsigned int a2, unsigned int a3, unsigned int a4, unsigned int a5);
static int ogquic_build_nonce(int a1, int a2, unsigned int a3, uint8_t *a4);
static int ogquic_read_stream(
        int a1,
        unsigned int a2,
        unsigned int a3,
        unsigned int a4,
        _QWORD *a5,
        unsigned int *a6,
        _DWORD *a7,
        _DWORD *a8);
static int ogquic_rotate_crypto(int a1, int a2);
static int ogquic_decrypt_packet(
        int a1,
        int a2,
        int a3,
        const uint8_t *a4,
        int a5,
        uint8_t *a6,
        unsigned int a7);
static int ogquic_receive_stream(char **a1, unsigned int a2, unsigned int a3, char *a4, unsigned int a5);
static int ogquic_consume_ranges(int a1, unsigned int a2, unsigned int a3, unsigned int a4, unsigned int a5, int a6);
static int ogquic_init_crypto(int a1, int a2, const void *a3);
int ogquic_verify_certificate(int a1, X509 *a2);

static int ogquic_install_initial_keys(int a1) {
  _BOOL4 v2; // r4
  uint8_t v4[32]; // [sp+8h] [bp-7Ch] BYREF
  uint8_t v5[32]; // [sp+28h] [bp-5Ch] BYREF
  uint8_t v6[32]; // [sp+48h] [bp-3Ch] BYREF

  OGQUICHKDFExtract(ogquic_initial_salt, 20, (const uint8_t *)(a1 + 268), *(_DWORD *)(a1 + 288), v6);
  v2 = false;
  OGQUICHKDFExpandLabel(v6, "client in", NULL, 0, v5, 0x20u);
  OGQUICHKDFExpandLabel(v6, "server in", NULL, 0, v4, 0x20u);
  if ( ogquic_init_crypto(a1 + 312, 4865, v5) != 0 )
    v2 = ogquic_init_crypto(a1 + 680, 4865, v4) != 0;
  crypto_wipe(v6, 32);
  crypto_wipe(v5, 32);
  crypto_wipe(v4, 32);
  return v2;
}



static int ogquic_process_tls(int *a1) {
  int v2; // r0
  int v3; // r0
  int v4; // r0
  int v5; // r0
  _DWORD *v6; // r0
  unsigned int v7; // r2
  _DWORD *v8; // r5
  bool v9; // zf
  _DWORD *v10; // r0
  unsigned int v11; // r2
  _DWORD *v12; // r5
  bool v13; // zf
  _DWORD *v14; // r0
  unsigned int v15; // r2
  _DWORD *v16; // r5
  bool v17; // zf
  char *v18; // r0
  unsigned int v19; // r1
  bool v20; // zf
  unsigned int v21; // r11
  unsigned int v22; // r3
  unsigned int v23; // r5
  unsigned int v25; // r4
  char *v26; // r6
  int v27; // t1
  unsigned int v28; // r6
  unsigned int v29; // r9
  unsigned int v30; // r10
  int v31; // r5
  char *v32; // r4
  unsigned int v33; // r2
  int v34; // t1
  int v35; // r4
  _BOOL4 v36; // r4
  unsigned int v37; // r5
  _BOOL4 v38; // r4
  int v39; // r8
  unsigned int v40; // r2
  _DWORD *v43; // r0
  unsigned int v44; // r2
  char *v45; // r3
  int v46; // t1
  _DWORD *i; // r0
  int *v48; // r3
  int v49; // r6
  int v50; // r3
  int *v52; // [sp+0h] [bp-8Ch]
  int *v53; // [sp+4h] [bp-88h]
  int *v54; // [sp+8h] [bp-84h]
  int *v55; // [sp+Ch] [bp-80h]
  int *v56; // [sp+10h] [bp-7Ch]
  int *v57; // [sp+14h] [bp-78h]
  int *v58; // [sp+18h] [bp-74h]
  int *v59; // [sp+1Ch] [bp-70h]
  int *v60; // [sp+20h] [bp-6Ch]
  char *v61; // [sp+24h] [bp-68h]
  char *v62; // [sp+28h] [bp-64h]
  unsigned int v63; // [sp+2Ch] [bp-60h] BYREF
  _BYTE v64[32]; // [sp+30h] [bp-5Ch] BYREF
  _BYTE __dst[32]; // [sp+50h] [bp-3Ch] BYREF
  uint64_t v66; // 0:r12.4,4:lr.4

  if ( a1[314] == 0 && OGQUICTLSSecrets((void *)a1[18], 1, __dst, v64) != 0 )
  {
    v2 = OGQUICTLSCipher((void *)a1[18]);
    if ( ogquic_init_crypto((int)(a1 + 314), v2, __dst) == 0
      || (v3 = OGQUICTLSCipher((void *)a1[18]), ogquic_init_crypto((int)(a1 + 406), v3, v64) == 0) )
    {
      if ( a1[19] != 2 )
      {
        a1[19] = 2;
        a1[20] = (int)"key installation failed";
      }
    }
    crypto_wipe(__dst, 32);
    crypto_wipe(v64, 32);
  }
  if ( a1[550] == 0 && OGQUICTLSSecrets((void *)a1[18], 2, __dst, v64) != 0 )
  {
    v4 = OGQUICTLSCipher((void *)a1[18]);
    if ( ogquic_init_crypto((int)(a1 + 550), v4, __dst) == 0
      || (v5 = OGQUICTLSCipher((void *)a1[18]), ogquic_init_crypto((int)(a1 + 642), v5, v64) == 0) )
    {
      if ( a1[19] != 2 )
      {
        a1[19] = 2;
        a1[20] = (int)"key installation failed";
      }
    }
    crypto_wipe(__dst, 32);
    crypto_wipe(v64, 32);
  }
  v6 = OGQUICTLSOutput((void *)a1[18], 0);
  v8 = v6;
  v9 = v6 == NULL;
  if ( v6 != NULL )
  {
    v7 = v6[1];
    v9 = v7 == 0;
  }
  if ( !v9 )
  {
    OGQUICBufferAppend((void **)a1 + 285, (const void *)*v6, v7);
    v8[1] = 0;
  }
  v10 = OGQUICTLSOutput((void *)a1[18], 1u);
  v12 = v10;
  v13 = v10 == NULL;
  if ( v10 != NULL )
  {
    v11 = v10[1];
    v13 = v11 == 0;
  }
  if ( !v13 )
  {
    OGQUICBufferAppend((void **)a1 + 521, (const void *)*v10, v11);
    v12[1] = 0;
  }
  v14 = OGQUICTLSOutput((void *)a1[18], 2u);
  v16 = v14;
  v17 = v14 == NULL;
  if ( v14 != NULL )
  {
    v15 = v14[1];
    v17 = v15 == 0;
  }
  if ( !v17 )
  {
    OGQUICBufferAppend((void **)a1 + 757, (const void *)*v14, v15);
    v16[1] = 0;
  }
  if ( OGQUICTLSComplete((void *)a1[18]) != 0 && a1[788] == 0 )
  {
    a1[788] = 1;
    v63 = 0;
    v60 = a1;
    v18 = (char *)OGQUICTLSPeerTransportParameters((void *)a1[18], &v63);
    v20 = v18 == NULL;
    v62 = v18;
    if ( v18 != NULL )
    {
      v19 = v63;
      v20 = v63 == 0;
    }
    if ( !v20 )
    {
      v21 = 0;
      v59 = a1 + 830;
      v58 = a1 + 832;
      v57 = a1 + 820;
      v56 = a1 + 818;
      v55 = a1 + 828;
      v54 = a1 + 826;
      v52 = a1 + 835;
      v53 = a1 + 807;
      v61 = v18 + 1;
      do
      {
        v22 = 1 << ((uint8_t)v62[v21] >> 6);
        v23 = v22 + v21;
        if ( v22 + v21 > v19 )
          break;
        LODWORD(v66) = v62[v21] & 0x3F;
        HIDWORD(v66) = 0;
        if ( v22 >= 2 )
        {
          v25 = v22 - 1;
          v26 = &v61[v21];
          do
          {
            v27 = (uint8_t)*v26++;
            HIDWORD(v66) = (HIDWORD(v66) << 8) | BYTE3(v66);
            --v25;
            LODWORD(v66) = v27 | ((_DWORD)v66 << 8);
          }
          while ( v25 != 0 );
        }
        if ( v23 >= v19 )
          break;
        v28 = 1 << ((uint8_t)v62[v23] >> 6);
        v29 = v28 + v23;
        if ( v28 + v23 > v19 )
          break;
        v30 = v62[v23] & 0x3F;
        v31 = 0;
        if ( v28 >= 2 )
        {
          v32 = &v61[v21 + v22];
          v33 = v28 - 1;
          do
          {
            v34 = (uint8_t)*v32++;
            v31 = (v31 << 8) | HIBYTE(v30);
            --v33;
            v30 = v34 | (v30 << 8);
          }
          while ( v33 != 0 );
        }
        v35 = (__PAIR64__(v31, v30) + v29) >> 32;
        v9 = v35 == 0;
        v36 = v35 != 0;
        if ( v9 )
          v36 = v30 + v29 > v19;
        if ( v36 )
          break;
        v37 = 0;
        v38 = HIDWORD(v66) != 0 || (unsigned int)v66 > 0x10;
        if ( v38 || ((1 << v66) & 0x1A004u) == 0 )
        {
          if ( v29 < v30 + v29 && (v40 = 1 << ((uint8_t)v62[v29] >> 6)) + v29 <= v30 + v29 )
          {
            v37 = v62[v29] & 0x3F;
            v39 = 0;
            if ( v40 >= 2 )
            {
              v44 = v40 - 1;
              v45 = &v61[v21 + v28 + v22];
              do
              {
                v46 = (uint8_t)*v45++;
                v39 = (v39 << 8) | HIBYTE(v37);
                --v44;
                v37 = v46 | (v37 << 8);
              }
              while ( v44 != 0 );
            }
          }
          else
          {
            v37 = 0;
            v39 = 0;
          }
        }
        else
        {
          v39 = 0;
        }
        if ( HIDWORD(v66) != 0 || (unsigned int)v66 > 0x1F )
        {
          if ( ((unsigned int)v66 ^ 0x20 | HIDWORD(v66)) == 0 )
            v60[834] = v37;
        }
        else if ( (v66 - 1) >> 32 == 0 && (unsigned int)(v66 - 1) <= 0xA )
        {
          switch ( (int)v66 )
          {
            case 1:
              v43 = v52;
              goto LABEL_79;
            case 2:
            case 3:
            case 5:
              break;
            case 4:
              v43 = v53;
              goto LABEL_79;
            case 6:
              v43 = v54;
              goto LABEL_79;
            case 7:
              v43 = v55;
              goto LABEL_79;
            case 8:
              v43 = v56;
              goto LABEL_79;
            case 9:
              v43 = v57;
              goto LABEL_79;
            case 10:
              v43 = v58;
              goto LABEL_79;
            case 11:
              v43 = v59;
LABEL_79:
              *v43 = v37;
              v43[1] = v39;
              break;
            default:
              abort();
          }
        }
        v21 = v30 + v29;
      }
      while ( v30 + v29 < v19 );
    }
    for ( i = (_DWORD *)v60[837]; i != NULL; i = (_DWORD *)i[41] )
    {
      if ( (*i & 1) == 0 )
      {
        v48 = v60 + 828;
        if ( (*i & 2) == 0 )
          v48 = v60 + 826;
        v49 = *v48;
        v50 = v48[1];
        i[19] = v49;
        i[20] = v50;
      }
    }
    v60[19] = 1;
  }
  return 0;
}



static void ogquic_process_ack(int a1, _DWORD *a2, unsigned int a3, unsigned int a4) {
  unsigned int v5; // r2
  unsigned int v7; // r6
  unsigned int v8; // r0
  unsigned int v9; // r1
  _BOOL4 v10; // r5
  unsigned int v11; // r0
  unsigned int v12; // r1
  int v13; // r3
  _DWORD *v14; // lr
  _DWORD *v15; // r0
  _DWORD *v16; // r6
  int64_t v17; // r2
  _BOOL4 v19; // r1
  uint64_t v20; // kr18_8
  _BOOL4 v21; // r1
  _BOOL4 v22; // r1
  int v23; // r4
  unsigned int v24; // r5
  unsigned int v25; // r2
  _BOOL4 v26; // r3
  int64_t v27; // r0
  _BOOL4 v28; // r1
  _BOOL4 v29; // r2
  int64_t v30; // r0
  int64_t v31; // r2
  _BOOL4 v32; // r1
  int64_t *v33; // [sp+0h] [bp-44h]
  int64_t *v34; // [sp+4h] [bp-40h]
  unsigned int *v35; // [sp+8h] [bp-3Ch]
  _DWORD *v36; // [sp+Ch] [bp-38h]
  int v37; // [sp+14h] [bp-30h]
  unsigned int v38; // [sp+18h] [bp-2Ch]
  _DWORD **v39; // [sp+1Ch] [bp-28h]
  unsigned int *v40; // [sp+20h] [bp-24h]
  int64_t v43; // 0:r5.4,4:r4.4

  v5 = *(_DWORD *)(a1 + 3156);
  v7 = *(_DWORD *)(a1 + 3172);
  v8 = *(_DWORD *)(a1 + 3160);
  v9 = *(_DWORD *)(a1 + 3176);
  v10 = v9 > v8;
  if ( v9 == v8 )
    v10 = v7 > v5;
  if ( v10 )
    v5 = v7;
  a2[202] = 0;
  a2[203] = 0;
  if ( v10 )
    v8 = v9;
  v11 = (9 * __PAIR64__(v8, v5)) >> 32;
  v12 = ((9 * v5) >> 3) | (v11 << 29);
  v13 = v12 | (v11 >> 3);
  if ( v13 == 0 )
    v12 = 1;
  v38 = v12;
  if ( v13 != 0 )
    v13 = v11 >> 3;
  v37 = v13;
  if ( a2[199] != 0 )
  {
    v14 = a2 + 198;
    v15 = (_DWORD *)a2[198];
    if ( v15 != NULL )
    {
      v33 = (int64_t *)(a2 + 202);
      v36 = (_DWORD *)(a1 + 3196);
      v40 = (unsigned int *)(a1 + 3220);
      v35 = (unsigned int *)(a1 + 3212);
      v34 = (int64_t *)(a2 + 200);
      do
      {
        v16 = v15;
        v39 = (_DWORD **)v14;
        while ( 1 )
        {
          v17 = *v34;
          v43 = *(_QWORD *)v16;
          v19 = v16[1] <= a2[201];
          if ( v16[1] == a2[201] )
            v19 = *v16 <= *(_DWORD *)v34;
          if ( !v19 )
            break;
          v20 = *((_QWORD *)v16 + 1) + __PAIR64__(v37, v38);
          v21 = HIDWORD(v20) <= a4;
          if ( HIDWORD(v20) == a4 )
            v21 = (unsigned int)v20 <= a3;
          if ( !v21 )
          {
            v22 = HIDWORD(v17) < (uint64_t)(v43 + 3) >> 32;
            if ( HIDWORD(v17) == (uint64_t)(v43 + 3) >> 32 )
              v22 = (unsigned int)v17 < (int)v43 + 3;
            if ( v22 )
            {
              v31 = *v33;
              if ( *v33 == 0 )
                goto LABEL_46;
              v32 = HIDWORD(v20) >= HIDWORD(v31);
              if ( HIDWORD(v20) == HIDWORD(v31) )
                v32 = (unsigned int)v20 >= (unsigned int)v31;
              if ( !v32 )
              {
LABEL_46:
                *(_DWORD *)v33 = v20;
                a2[203] = HIDWORD(v20);
              }
              break;
            }
          }
          *v14 = v16[175];
          if ( v16[6] != 0 )
          {
            v23 = (int)(v16 + 7);
            v24 = 0;
            do
            {
              ogquic_process_frame(a1, a2, v23);
              v23 += 28;
              ++v24;
            }
            while ( v24 < v16[6] );
          }
          if ( v16[5] != 0 )
          {
            v25 = v16[4];
            v26 = *v35 < v25;
            if ( *(_DWORD *)(a1 + 3216) != 0 )
              v26 = false;
            v27 = *(_QWORD *)v35 - v25;
            if ( v26 )
              v27 = 0;
            *(_QWORD *)v35 = v27;
            v28 = v16[3] <= *(_DWORD *)(a1 + 3224);
            if ( v16[3] == *(_DWORD *)(a1 + 3224) )
              v28 = v16[2] <= *v40;
            if ( !v28 )
            {
              *v40 = a3;
              *(_DWORD *)(a1 + 3224) = a4;
              v29 = *v36 < 0x12C0u;
              if ( *(_DWORD *)(a1 + 3200) != 0 )
                v29 = false;
              v30 = *(_QWORD *)v36 >> 1;
              if ( v29 )
                v30 = 2400;
              *(_QWORD *)v36 = v30;
              *(_QWORD *)(a1 + 3204) = v30;
            }
          }
          free(v16);
          v14 = v39;
          v16 = *v39;
          if ( *v39 == NULL )
            return;
        }
        v15 = (_DWORD *)v16[175];
        v14 = v16 + 175;
      }
      while ( v15 != NULL );
    }
  }
}



static unsigned int ogquic_process_frame(unsigned int a1, _DWORD *a2, int a3) {
  unsigned int v4; // r3
  unsigned int v5; // r9
  unsigned int v6; // r12
  unsigned int v7; // lr
  unsigned int v8; // r1
  unsigned int v9; // r6
  _BOOL4 v10; // r5
  unsigned int v11; // r2
  uint64_t v12; // kr00_8
  unsigned int v13; // r6
  int v14; // r5
  int v15; // r6
  unsigned int v16; // r3
  unsigned int v17; // r5
  unsigned int v18; // r9
  unsigned int v19; // r12
  unsigned int v20; // r1
  unsigned int v21; // lr
  char v22; // r8
  _BOOL4 v23; // r2
  unsigned int v24; // r4
  uint64_t v25; // kr08_8
  unsigned int v26; // r5
  int v27; // r4
  int64_t v28; // r2
  unsigned int *v29; // r1
  int64_t v30; // r2
  unsigned int *v31; // r1
  int64_t v32; // r2
  unsigned int *v33; // r1

  switch ( *(_BYTE *)a3 )
  {
    case 1:
      v4 = *(_DWORD *)(a3 + 12);
      v5 = *(_DWORD *)(a3 + 16);
      v6 = *(_DWORD *)(a3 + 20);
      v7 = *(_DWORD *)(a3 + 24);
      a1 = 0;
      v8 = a2[210];
      v9 = a2[211];
      v10 = v9 > v5;
      if ( v9 == v5 )
        v10 = v8 > v4;
      v11 = 0;
      if ( !v10 )
        v8 = v4;
      v12 = __PAIR64__(v7, v4) + __PAIR64__(v5, v6);
      if ( v8 >= v4 + v6 )
        v11 = 1;
      if ( v10 )
        v5 = a2[211];
      if ( v5 >= HIDWORD(v12) )
        a1 = 1;
      if ( v5 == HIDWORD(v12) )
        a1 = v11;
      if ( a1 == 0 )
      {
        ogquic_range_add((void **)a2 + 217, v8, v5, v12, HIDWORD(v12));
        a1 = a2[215];
        if ( a1 != 0 )
        {
          v13 = 0;
          v14 = 8;
          do
          {
            ogquic_range_remove(
              (int)(a2 + 217),
              *(_DWORD *)(a2[214] + v14 - 8),
              *(_DWORD *)(a2[214] + v14 - 4),
              *(_DWORD *)(a2[214] + v14),
              *(_DWORD *)(a2[214] + v14 + 4));
            v14 += 16;
            ++v13;
            a1 = a2[215];
          }
          while ( v13 < a1 );
        }
      }
      break;
    case 2:
      a1 += 3348;
      while ( 1 )
      {
        v15 = *(_DWORD *)a1;
        if ( *(_DWORD *)a1 == 0 )
          break;
        a1 = v15 + 164;
        if ( *(_QWORD *)v15 == *(_QWORD *)(a3 + 4) )
        {
          a1 = *(_DWORD *)(v15 + 144);
          if ( a1 == 0 )
          {
            v16 = *(_DWORD *)(a3 + 12);
            v17 = *(_DWORD *)(a3 + 16);
            v18 = *(_DWORD *)(a3 + 20);
            v19 = *(_DWORD *)(a3 + 24);
            a1 = 0;
            v20 = *(_DWORD *)(v15 + 20);
            v21 = *(_DWORD *)(v15 + 24);
            v22 = *(_BYTE *)(a3 + 1);
            v23 = v21 > v17;
            if ( v21 == v17 )
              v23 = v20 > v16;
            v24 = 0;
            if ( !v23 )
              v20 = v16;
            v25 = __PAIR64__(v19, v16) + __PAIR64__(v17, v18);
            if ( v20 >= v16 + v18 )
              v24 = 1;
            if ( v23 )
              v17 = *(_DWORD *)(v15 + 24);
            if ( v17 >= HIDWORD(v25) )
              a1 = 1;
            if ( v17 == HIDWORD(v25) )
              a1 = v24;
            if ( a1 == 0 )
            {
              ogquic_range_add((void **)(v15 + 48), v20, v17, v25, HIDWORD(v25));
              a1 = *(_DWORD *)(v15 + 40);
              if ( a1 != 0 )
              {
                v26 = 0;
                v27 = 8;
                do
                {
                  ogquic_range_remove(
                    v15 + 48,
                    *(_DWORD *)(*(_DWORD *)(v15 + 36) + v27 - 8),
                    *(_DWORD *)(*(_DWORD *)(v15 + 36) + v27 - 4),
                    *(_DWORD *)(*(_DWORD *)(v15 + 36) + v27),
                    *(_DWORD *)(*(_DWORD *)(v15 + 36) + v27 + 4));
                  v27 += 16;
                  ++v26;
                  a1 = *(_DWORD *)(v15 + 40);
                }
                while ( v26 < a1 );
              }
            }
            if ( v22 != 0 )
            {
              a1 = *(_DWORD *)(v15 + 68);
              if ( a1 == 0 )
              {
                a1 = 1;
                *(_DWORD *)(v15 + 72) = 1;
              }
            }
          }
          return a1;
        }
      }
      break;
    case 3:
      *(_DWORD *)(a1 + 3268) = 1;
      break;
    case 4:
      v28 = *(_QWORD *)(a3 + 4);
      v29 = (unsigned int *)(a1 + 3348);
      while ( 1 )
      {
        a1 = *v29;
        if ( *v29 == 0 )
          break;
        v29 = (unsigned int *)(a1 + 164);
        if ( *(_QWORD *)a1 == v28 )
        {
          *(_DWORD *)(a1 + 136) = 1;
          return a1;
        }
      }
      break;
    case 5:
      v30 = *(_QWORD *)(a3 + 4);
      v31 = (unsigned int *)(a1 + 3348);
      while ( 1 )
      {
        a1 = *v31;
        if ( *v31 == 0 )
          break;
        v31 = (unsigned int *)(a1 + 164);
        if ( *(_QWORD *)a1 == v30 )
        {
          if ( *(_DWORD *)(a1 + 144) == 3 )
            *(_DWORD *)(a1 + 144) = 1;
          return a1;
        }
      }
      break;
    case 6:
      v32 = *(_QWORD *)(a3 + 4);
      v33 = (unsigned int *)(a1 + 3348);
      while ( 1 )
      {
        a1 = *v33;
        if ( *v33 == 0 )
          break;
        v33 = (unsigned int *)(a1 + 164);
        if ( *(_QWORD *)a1 == v32 )
        {
          if ( *(_DWORD *)(a1 + 140) == 0 )
            *(_DWORD *)(a1 + 148) = 1;
          return a1;
        }
      }
      break;
    default:
      return a1;
  }
  return a1;
}



static unsigned int ogquic_build_packets(size_t *a1, int a2, char *a3, unsigned int a4, unsigned int a5, int64_t a6) {
  unsigned int v8; // r11
  size_t *v10; // r4
  void *v11; // r0
  size_t v12; // r0
  char v13; // r1
  size_t *v14; // r2
  size_t v15; // r10
  size_t v16; // r5
  char v17; // r0
  int v18; // r4
  size_t v19; // r2
  char *v20; // r2
  size_t v21; // r8
  char *v22; // r11
  size_t *v23; // lr
  size_t v24; // r6
  size_t v25; // r1
  unsigned int v26; // r3
  char v27; // r9
  int v28; // r5
  size_t v29; // r0
  unsigned int v30; // r4
  int v31; // r6
  size_t v32; // r2
  int v33; // r0
  size_t v34; // r4
  size_t *v35; // r0
  size_t v36; // r2
  size_t *v37; // r5
  int v38; // r3
  void *v39; // r0
  size_t *v40; // r4
  unsigned int v41; // r1
  size_t v42; // r0
  const void *v43; // r10
  size_t v44; // r8
  unsigned int v45; // lr
  int v46; // r12
  size_t v47; // r2
  _BOOL4 v48; // r0
  unsigned int v49; // r6
  size_t v50; // r3
  unsigned int v52; // r9
  _BOOL4 v53; // r3
  unsigned int v54; // r12
  unsigned int v55; // r8
  _BOOL4 v56; // r0
  int v57; // r4
  unsigned int i2; // r5
  int v59; // r3
  int v60; // r1
  char v61; // r0
  unsigned int v62; // r12
  unsigned int v63; // r3
  char v64; // lr
  _BYTE *v65; // r4
  int v66; // r0
  unsigned int i3; // r5
  size_t v68; // r1
  int v69; // r6
  unsigned int v70; // r4
  size_t v71; // r11
  _BOOL4 v72; // r6
  _DWORD *v73; // r5
  unsigned int v74; // r1
  unsigned int v75; // r2
  unsigned int v76; // t1
  uint64_t v77; // kr10_8
  _BOOL4 v78; // r1
  int v79; // r2
  char v80; // lr
  unsigned int v81; // r9
  _BOOL4 v82; // r2
  int v83; // r1
  int v84; // r2
  unsigned int i; // r1
  unsigned int v86; // r3
  int v87; // r5
  unsigned int v88; // r11
  int v89; // r2
  _BOOL4 v90; // r0
  unsigned int v91; // lr
  _BOOL4 v92; // r0
  int v93; // r6
  unsigned int j; // r0
  int v95; // r3
  int v96; // r5
  unsigned int v97; // r11
  unsigned int v98; // r0
  unsigned int v99; // r3
  char v100; // r8
  int v101; // r6
  unsigned int k; // r12
  unsigned int v103; // r10
  int v104; // r5
  unsigned int v105; // r5
  unsigned int v106; // r6
  unsigned int v107; // r12
  int v108; // r10
  _QWORD *v109; // r2
  int64_t v110; // kr18_8
  _BOOL4 v111; // r1
  unsigned int v112; // r1
  _BOOL4 v113; // r1
  bool v114; // zf
  int v115; // r6
  unsigned int v116; // r4
  _BYTE *v117; // r3
  unsigned int v118; // r2
  int v119; // r5
  size_t v120; // r11
  unsigned int v121; // r0
  int v122; // r1
  int v123; // r1
  unsigned int v124; // r0
  _QWORD *v125; // lr
  uint64_t v126; // kr20_8
  _BOOL4 v127; // r0
  unsigned int v128; // r1
  char v129; // r0
  _BOOL4 v130; // r0
  _BOOL4 v131; // r0
  int v132; // r6
  unsigned int m; // r12
  unsigned int v134; // r8
  int v135; // r5
  size_t v136; // r12
  unsigned int v137; // r5
  unsigned int v138; // r6
  char v139; // r8
  int64_t v140; // r2
  int64_t v141; // kr28_8
  _BOOL4 v142; // r2
  unsigned int v143; // r1
  _BOOL4 v144; // r1
  _BOOL4 v145; // r1
  int v146; // r5
  unsigned int n; // r2
  unsigned int v148; // r3
  int v149; // r0
  _DWORD *v150; // r1
  size_t *v151; // r1
  size_t *v152; // r0
  size_t v153; // r0
  int64_t v154; // kr30_8
  _BOOL4 v155; // r0
  size_t v156; // r6
  size_t *v157; // r0
  unsigned int v158; // r0
  size_t v159; // r5
  unsigned int v160; // r11
  unsigned int v161; // r8
  size_t v162; // r10
  _BOOL4 v163; // r0
  char v164; // lr
  unsigned int v165; // r0
  _BOOL4 v166; // r0
  _BOOL4 v167; // r0
  size_t v168; // r9
  char *v169; // r6
  int v170; // r4
  unsigned int ii; // r1
  int v172; // r2
  int v173; // r3
  size_t v174; // r4
  size_t v175; // r12
  unsigned int v176; // r3
  char v177; // lr
  int v178; // r1
  char *v179; // r0
  unsigned int jj; // r2
  size_t v181; // r6
  int v182; // r5
  _DWORD *v183; // r2
  unsigned int v184; // r6
  int v185; // r0
  _DWORD *v186; // r0
  size_t *v187; // r1
  size_t *v188; // r2
  int v189; // r12
  unsigned int v190; // r6
  _BYTE *v191; // r0
  size_t v192; // r1
  unsigned int v193; // r8
  int v194; // r10
  int v195; // r0
  int v196; // r12
  int v197; // r3
  size_t v198; // r0
  unsigned int v199; // r11
  size_t v200; // lr
  unsigned int v201; // r5
  _BOOL4 v202; // r0
  unsigned int v203; // r1
  _BOOL4 v204; // r0
  int v205; // r2
  _BYTE *v206; // r3
  unsigned int kk; // r0
  int v208; // r4
  int v209; // r6
  _DWORD *v210; // r0
  unsigned int *v211; // r9
  unsigned int v212; // r10
  int v213; // r0
  size_t v214; // r8
  unsigned int v215; // r12
  char v216; // r11
  unsigned int v217; // r3
  _BOOL4 v218; // r0
  unsigned int v219; // r4
  _BOOL4 v220; // r0
  _BOOL4 v221; // r0
  char *v222; // r5
  int v223; // r0
  unsigned int mm; // r1
  int v225; // r2
  char v226; // r11
  unsigned int v227; // lr
  unsigned int v228; // r12
  unsigned int v229; // r3
  size_t v230; // r8
  _BOOL4 v231; // r0
  unsigned int v232; // r6
  _BOOL4 v233; // r0
  _BOOL4 v234; // r0
  int v235; // r5
  char *v236; // r4
  unsigned int nn; // r0
  int v238; // r2
  int v239; // r1
  unsigned int v240; // r0
  unsigned int v241; // r2
  _DWORD *v242; // r1
  int v243; // r8
  size_t v244; // r10
  unsigned int v245; // r3
  unsigned int v246; // r4
  char v247; // r11
  _BOOL4 v248; // r0
  unsigned int v249; // lr
  _BOOL4 v250; // r0
  _BOOL4 v251; // r0
  unsigned int v252; // r1
  char *v253; // r2
  int v254; // r0
  int v255; // r5
  int v256; // r6
  unsigned int v257; // r1
  unsigned int v258; // r10
  char v259; // r11
  unsigned int v260; // r3
  size_t v261; // r8
  _BOOL4 v262; // r0
  unsigned int v263; // r4
  _BOOL4 v264; // r0
  _BOOL4 v265; // r0
  int v266; // r1
  char *v267; // r0
  unsigned int v268; // r2
  int v269; // r12
  int v270; // r6
  size_t v271; // r12
  char v272; // r3
  unsigned int v273; // r1
  unsigned int v274; // r5
  size_t v275; // r10
  _BOOL4 v276; // r0
  unsigned int v277; // r8
  _BOOL4 v278; // r0
  _BOOL4 v279; // r0
  int v280; // r11
  unsigned int v281; // r0
  unsigned int v282; // r4
  char *v283; // r0
  int v284; // r6
  int v285; // r2
  unsigned int v286; // r6
  int v287; // r3
  unsigned int v288; // r0
  unsigned int v289; // r2
  _DWORD *v290; // r1
  unsigned int v291; // r10
  int v292; // r0
  int v293; // r12
  unsigned int v294; // lr
  int v295; // r1
  unsigned int v296; // r6
  size_t v297; // r8
  _BOOL4 v298; // r0
  char v299; // r11
  unsigned int v300; // r2
  _BOOL4 v301; // r0
  _BOOL4 v302; // r0
  unsigned int v303; // r4
  char *v304; // r1
  int v305; // r0
  int v306; // r5
  int v307; // r3
  char v308; // r0
  size_t v309; // r1
  unsigned int v310; // r0
  unsigned int v311; // r2
  _DWORD *v312; // r1
  size_t *v313; // r0
  size_t *v314; // r10
  unsigned int v315; // r6
  size_t v316; // r0
  int v317; // r1
  bool v318; // cf
  unsigned int v319; // r1
  int v320; // r0
  unsigned int v321; // r3
  size_t v322; // r12
  unsigned int v323; // r6
  char v324; // lr
  unsigned int v325; // r4
  char *v326; // r0
  int v327; // r1
  unsigned int v328; // r5
  unsigned int v329; // r4
  size_t *v330; // r6
  size_t v331; // r8
  unsigned int v332; // lr
  unsigned int v333; // r10
  unsigned int v334; // r12
  unsigned int v335; // r9
  unsigned int v337; // r1
  unsigned int v338; // r2
  unsigned int v339; // r3
  unsigned int v340; // r6
  _BOOL4 v341; // r0
  uint64_t v342; // kr38_8
  _BOOL4 v343; // r0
  char v344; // r1
  unsigned int v345; // r9
  size_t v346; // r12
  char v347; // lr
  unsigned int v348; // r3
  unsigned int v349; // r6
  _BOOL4 v350; // r0
  unsigned int v351; // r10
  _BOOL4 v352; // r0
  _BOOL4 v353; // r0
  unsigned int v354; // r2
  unsigned int v355; // r5
  int v356; // r1
  int v357; // r4
  int v358; // r0
  size_t v359; // r12
  unsigned int v360; // r8
  char v361; // lr
  _BOOL4 v362; // r1
  size_t v363; // r9
  unsigned int v364; // r1
  _BOOL4 v365; // r1
  _BOOL4 v366; // r1
  int v367; // r5
  unsigned int v368; // r3
  unsigned int v369; // r11
  unsigned int v370; // r2
  int v371; // r4
  char v372; // r0
  bool v373; // nf
  char v374; // r0
  size_t v375; // r4
  size_t v376; // r12
  unsigned int v377; // r5
  char v378; // lr
  int v379; // r3
  unsigned int v380; // r0
  unsigned int i1; // r1
  size_t v382; // r2
  int v383; // r6
  unsigned int v384; // r5
  int v385; // r0
  int v386; // r3
  char *v387; // r0
  unsigned int v388; // r1
  int v389; // r2
  unsigned int v390; // r1
  _DWORD *v391; // r0
  size_t v392; // r4
  uint8_t *v394; // r8
  size_t v395; // r2
  int v396; // r5
  uint8_t *v397; // r6
  size_t *v398; // r4
  size_t v399; // r0
  int v400; // r10
  size_t v401; // r5
  EVP_CIPHER_CTX **v402; // r4
  size_t *v403; // r2
  char v404; // r1
  int v405; // r0
  size_t v406; // r2
  _DWORD *v407; // r0
  unsigned int v408; // r4
  size_t *v409; // r3
  size_t *v410; // r1
  size_t v411; // r2
  size_t *v412; // r3
  size_t *v413; // r0
  int *v414; // [sp+8h] [bp-7C8h]
  int *v415; // [sp+Ch] [bp-7C4h]
  size_t v416; // [sp+18h] [bp-7B8h]
  size_t v417; // [sp+1Ch] [bp-7B4h]
  size_t v418; // [sp+20h] [bp-7B0h]
  size_t v419; // [sp+24h] [bp-7ACh]
  _QWORD *v420; // [sp+28h] [bp-7A8h]
  int v421; // [sp+2Ch] [bp-7A4h]
  int v422; // [sp+30h] [bp-7A0h]
  char *v423; // [sp+34h] [bp-79Ch]
  size_t *v424; // [sp+38h] [bp-798h]
  int v425; // [sp+3Ch] [bp-794h]
  size_t v426; // [sp+40h] [bp-790h]
  size_t v427; // [sp+44h] [bp-78Ch]
  int v428; // [sp+48h] [bp-788h]
  size_t v429; // [sp+4Ch] [bp-784h]
  size_t *v430; // [sp+50h] [bp-780h]
  unsigned int *v431; // [sp+54h] [bp-77Ch]
  uint64_t *v432; // [sp+58h] [bp-778h]
  _DWORD *v433; // [sp+5Ch] [bp-774h]
  unsigned int *v434; // [sp+60h] [bp-770h]
  unsigned int v435; // [sp+64h] [bp-76Ch]
  void *v436; // [sp+68h] [bp-768h]
  unsigned int v437; // [sp+6Ch] [bp-764h]
  int v438; // [sp+70h] [bp-760h]
  unsigned int *v439; // [sp+74h] [bp-75Ch]
  _DWORD *v440; // [sp+78h] [bp-758h]
  size_t v441; // [sp+7Ch] [bp-754h]
  unsigned int v442; // [sp+80h] [bp-750h]
  unsigned int v443; // [sp+84h] [bp-74Ch]
  _DWORD *v444; // [sp+88h] [bp-748h]
  unsigned int v445; // [sp+8Ch] [bp-744h]
  _DWORD __dst[2]; // [sp+90h] [bp-740h] BYREF
  _BYTE v447[48]; // [sp+98h] [bp-738h] BYREF
  int outl; // [sp+C8h] [bp-708h] BYREF
  int v449; // [sp+CCh] [bp-704h] BYREF
  int v450; // [sp+D0h] [bp-700h] BYREF
  size_t __n; // [sp+D4h] [bp-6FCh] BYREF
  char __src; // [sp+D8h] [bp-6F8h] BYREF
  _BYTE v453[1199]; // [sp+D9h] [bp-6F7h]
  uint8_t out[16]; // [sp+588h] [bp-248h] BYREF
  uint8_t iv[12]; // [sp+598h] [bp-238h] BYREF
  char v456; // [sp+5A4h] [bp-22Ch] BYREF
  _BYTE v457[527]; // [sp+5A5h] [bp-22Bh]
  int64_t v458; // 0:r1.4,4:r0.4
  int64_t v459; // 0:r1.4,4:r0.4
  int64_t v460; // 0:r1.4,4:r0.4
  uint64_t v461; // 0:r4.4,4:r8.4

  v445 = a4;
  v8 = 0;
  if ( a4 < 0x40 )
    return v8;
  v10 = &a1[236 * a2];
  v425 = v10[262];
  v422 = v10[263];
  v11 = calloc(1u, 0x2C0u);
  v8 = 0;
  if ( v11 == NULL )
    return v8;
  v436 = v11;
  v420 = v10 + 262;
  if ( a2 == 2 )
  {
    v12 = a1[786];
    v428 = 2;
    v13 = 67;
    if ( v12 != 0 )
      v13 = 71;
    *a3 = v13;
    memcpy(a3 + 1, a1 + 67, a1[72]);
    v14 = a1;
    v15 = 0;
    v16 = a1[72] + 1;
  }
  else
  {
    v17 = -29;
    if ( a2 == 0 )
      v17 = -61;
    *a3 = v17;
    a3[1] = 0;
    v18 = a2;
    a3[2] = 0;
    a3[3] = 0;
    a3[4] = 1;
    a3[5] = a1[72];
    v19 = a1[72];
    v428 = a2;
    memcpy(a3 + 6, a1 + 67, v19);
    v20 = a3;
    v21 = a1[72];
    v22 = v20;
    v20[v21 + 6] = a1[66];
    memcpy(&v20[v21 + 7], a1 + 61, a1[66]);
    v23 = a1;
    v24 = a1[66];
    v15 = v24 + v21 + 7;
    if ( v18 != 0 )
    {
      v14 = a1;
      a3 = v22;
    }
    else
    {
      v25 = a1[77];
      if ( v25 >= 0x40 )
      {
        if ( v25 >= 0x4000 )
        {
          v27 = -64;
          v26 = 8;
          if ( v25 < 0x40000000 )
          {
            v27 = 0x80;
            v26 = 4;
          }
        }
        else
        {
          v26 = 2;
          v27 = 64;
        }
      }
      else
      {
        v26 = 1;
        v27 = 0;
      }
      v28 = 8 * v26 - 8;
      v29 = v21 + v24;
      a3 = v22;
      v30 = 0;
      v31 = (int)&v22[v29 + 7];
      do
      {
        v32 = v25 >> v28;
        v33 = v28 - 32;
        v28 -= 8;
        if ( v33 >= 0 )
          LOBYTE(v32) = 0;
        *(_BYTE *)(v31 + v30++) = v32;
      }
      while ( v30 < v26 );
      v34 = v26 + v15;
      v22[v15] |= v27;
      v35 = v23;
      v36 = v23[77];
      if ( v36 != 0 )
      {
        v37 = v23;
        memcpy(&v22[v34], (const void *)v23[76], v36);
        v35 = v37;
      }
      v14 = v35;
      v15 = v35[77] + v34;
    }
    v16 = v15 + 2;
  }
  v38 = v425;
  v418 = v16 + 1;
  v39 = v436;
  a3[v16] = HIBYTE(v425);
  a3[v16 + 1] = BYTE2(v38);
  a3[v16 + 2] = BYTE1(v38);
  a3[v16 + 3] = v38;
  v419 = v16 + 3;
  v417 = v16 + 2;
  if ( v16 + 28 > v445 )
  {
LABEL_471:
    free(v39);
    return 0;
  }
  v436 = v39;
  v40 = v14;
  v41 = v445 - (v16 + 4) - 16;
  v421 = v16 + 4;
  v42 = v14[844];
  v416 = v15;
  v423 = a3;
  if ( v41 > 0x4B0 )
    v41 = 1200;
  v427 = v41;
  if ( v42 == 0 )
  {
    v50 = 0;
    v426 = v16;
    v430 = v14;
    v424 = &v14[236 * v428];
    if ( v424[272] != 0 )
    {
      v440 = v424 + 272;
      v458 = *(_QWORD *)(v424 + 267);
      v52 = v424[270];
      v53 = HIDWORD(v458) >= HIDWORD(a6);
      if ( HIDWORD(v458) == HIDWORD(a6) )
        v53 = (unsigned int)v458 >= (unsigned int)a6;
      if ( v53 )
      {
        v54 = 0;
        v55 = 0;
      }
      else
      {
        v459 = a6 - v458;
        HIDWORD(v459) = (uint64_t)(1000 * v459) >> 32;
        v54 = (125 * v459) & 0x1FFFFFFF | (HIDWORD(v459) << 29);
        v55 = HIDWORD(v459) >> 3;
      }
      v50 = 0;
      if ( v52 != 0 )
      {
        v74 = v430[236 * v428 + 269];
        v456 = 2;
        v443 = v52 - 1;
        v445 = v74;
        v75 = v74 + 16 * (v52 - 1);
        v76 = *(_DWORD *)(v75 + 8);
        v441 = v75 + 8;
        v77 = __PAIR64__(*(_DWORD *)(v75 + 12), v76) - 1;
        v78 = v76 - 1 < 0x40;
        if ( (__PAIR64__(*(_DWORD *)(v75 + 12), v76) - 1) >> 32 != 0 )
          v78 = false;
        v79 = v52;
        if ( v52 > 0x10 )
          v79 = 16;
        v444 = (_DWORD *)v79;
        if ( v78 )
        {
          v442 = v52;
          v80 = 0;
          v81 = 1;
        }
        else
        {
          v442 = v52;
          v82 = (unsigned int)v77 < 0x4000;
          v83 = 0;
          if ( HIDWORD(v77) != 0 )
            v82 = false;
          if ( v82 )
          {
            v81 = 2;
            v80 = 64;
          }
          else
          {
            v80 = -64;
            if ( (unsigned int)v77 < 0x40000000 )
              v83 = 1;
            if ( HIDWORD(v77) != 0 )
              v83 = 0;
            v81 = 8;
            if ( v83 != 0 )
            {
              v80 = 0x80;
              v81 = 4;
            }
          }
        }
        v84 = 8 * v81 - 8;
        for ( i = 0; i < v81; ++i )
        {
          v86 = ((unsigned int)v77 >> v84) | (HIDWORD(v77) << (32 - v84));
          v87 = v84 - 32;
          v84 -= 8;
          if ( v87 >= 0 )
            v86 = HIDWORD(v77) >> v87;
          v457[i] = v86;
        }
        v88 = v81 + 1;
        v89 = 0;
        v457[0] |= v80;
        if ( v428 != 2 )
          v54 = 0;
        v90 = v54 < 0x40;
        if ( v428 != 2 )
          v55 = 0;
        if ( v55 != 0 )
          v90 = false;
        if ( v90 )
        {
          v91 = 1;
        }
        else
        {
          if ( v54 < 0x4000 )
            v89 = 1;
          if ( v55 != 0 )
            v89 = 0;
          if ( v89 != 0 )
          {
            v91 = 2;
            LOBYTE(v89) = 64;
          }
          else
          {
            v92 = v54 < 0x40000000;
            if ( v55 != 0 )
              v92 = false;
            LOBYTE(v89) = -64;
            v91 = 8;
            if ( v92 )
            {
              LOBYTE(v89) = 0x80;
              v91 = 4;
            }
          }
        }
        v93 = 8 * v91 - 8;
        for ( j = 0; j < v91; ++j )
        {
          v95 = (v54 >> v93) | (v55 << (32 - v93));
          v96 = v93 - 32;
          v93 -= 8;
          if ( v96 >= 0 )
            v95 = v55 >> v96;
          v457[v81 + j] = v95;
        }
        v457[v88 - 1] |= v89;
        v97 = v88 + v91;
        v98 = (unsigned int)v444 - 1;
        if ( (unsigned int)v444 - 1 >= 0x40 )
        {
          if ( v98 >= 0x4000 )
          {
            v100 = -64;
            v99 = 8;
            if ( v98 < 0x40000000 )
            {
              v100 = 0x80;
              v99 = 4;
            }
          }
          else
          {
            v99 = 2;
            v100 = 64;
          }
        }
        else
        {
          v99 = 1;
          v100 = 0;
        }
        v101 = 8 * v99 - 8;
        for ( k = 0; k < v99; ++k )
        {
          v103 = v98 >> v101;
          v104 = v101 - 32;
          v101 -= 8;
          if ( v104 >= 0 )
            LOBYTE(v103) = 0;
          v457[v81 + v91 + k] = v103;
        }
        v105 = v443;
        v106 = v445;
        v107 = v99 + v97;
        v108 = 0;
        v109 = (_QWORD *)v441;
        v457[v97 - 1] |= v100;
        v110 = *v109 - 1LL - *(_QWORD *)(v106 + 16 * v105);
        v111 = (unsigned int)v110 < 0x40;
        if ( HIDWORD(v110) != 0 )
          v111 = false;
        if ( v111 )
        {
          v112 = 1;
        }
        else
        {
          if ( (unsigned int)v110 < 0x4000 )
            v108 = 1;
          if ( HIDWORD(v110) != 0 )
            v108 = 0;
          if ( v108 != 0 )
          {
            v112 = 2;
            LOBYTE(v108) = 64;
          }
          else
          {
            v113 = (unsigned int)v110 < 0x40000000;
            if ( HIDWORD(v110) != 0 )
              v113 = false;
            LOBYTE(v108) = -64;
            v114 = !v113;
            v112 = 8;
            if ( !v114 )
            {
              LOBYTE(v108) = 0x80;
              v112 = 4;
            }
          }
        }
        v115 = 8 * v112 - 8;
        v116 = 0;
        v117 = &v457[v81 + v99 + v91];
        do
        {
          v118 = ((unsigned int)v110 >> v115) | (HIDWORD(v110) << (32 - v115));
          v119 = v115 - 32;
          v115 -= 8;
          if ( v119 >= 0 )
            v118 = HIDWORD(v110) >> v119;
          v117[v116++] = v118;
        }
        while ( v116 < v112 );
        v120 = v112 + v107;
        v457[v107 - 1] |= v108;
        v121 = v442;
        if ( (unsigned int)v444 >= 2 )
        {
          v122 = v442;
          if ( v442 >= 0x10 )
            v122 = 16;
          v441 = v122;
          v123 = 1;
          do
          {
            v124 = v121 - v123;
            v443 = v124 - 1;
            v444 = (_DWORD *)v123;
            v125 = (_QWORD *)(v445 + 16 * (v124 - 1) + 8);
            v460 = *(_QWORD *)(v445 + 16 * v124) - *v125;
            v126 = v460 - 1;
            v127 = (unsigned int)(v460 - 1) < 0x40;
            if ( HIDWORD(v126) != 0 )
              v127 = false;
            if ( v127 )
            {
              v128 = 1;
              v129 = 0;
            }
            else
            {
              v130 = (unsigned int)v126 < 0x4000;
              if ( HIDWORD(v126) != 0 )
                v130 = false;
              if ( v130 )
              {
                v128 = 2;
                v129 = 64;
              }
              else
              {
                v131 = (unsigned int)v126 < 0x40000000;
                if ( HIDWORD(v126) != 0 )
                  v131 = false;
                v128 = 8;
                v114 = !v131;
                v129 = -64;
                if ( !v114 )
                {
                  v129 = 0x80;
                  v128 = 4;
                }
              }
            }
            v132 = 8 * v128 - 8;
            for ( m = 0; m < v128; ++m )
            {
              v134 = ((unsigned int)v126 >> v132) | (HIDWORD(v126) << (32 - v132));
              v135 = v132 - 32;
              v132 -= 8;
              if ( v135 >= 0 )
                v134 = HIDWORD(v126) >> v135;
              v457[v120 - 1 + m] = v134;
            }
            v136 = v128 + v120;
            v137 = v443;
            v138 = v445;
            v457[v120 - 1] |= v129;
            v139 = 0;
            v140 = *v125 - 1LL;
            v141 = v140 - *(_QWORD *)(v138 + 16 * v137);
            v142 = (unsigned int)(v140 - *(_DWORD *)(v138 + 16 * v137)) < 0x40;
            if ( HIDWORD(v141) != 0 )
              v142 = false;
            if ( v142 )
            {
              v143 = 1;
            }
            else
            {
              v144 = (unsigned int)v141 < 0x4000;
              if ( HIDWORD(v141) != 0 )
                v144 = false;
              if ( v144 )
              {
                v143 = 2;
                v139 = 64;
              }
              else
              {
                v145 = (unsigned int)v141 < 0x40000000;
                if ( HIDWORD(v141) != 0 )
                  v145 = false;
                v139 = -64;
                v114 = !v145;
                v143 = 8;
                if ( !v114 )
                {
                  v139 = 0x80;
                  v143 = 4;
                }
              }
            }
            v146 = 8 * v143 - 8;
            for ( n = 0; n < v143; ++n )
            {
              v148 = ((unsigned int)v141 >> v146) | (HIDWORD(v141) << (32 - v146));
              v149 = v146 - 32;
              v146 -= 8;
              if ( v149 >= 0 )
                v148 = HIDWORD(v141) >> v149;
              v457[v136 - 1 + n] = v148;
            }
            v120 = v143 + v136;
            v150 = v444;
            v457[v136 - 1] |= v139;
            v123 = (int)v150 + 1;
            v121 = v442;
          }
          while ( v123 != v441 );
        }
        v50 = 0;
        if ( v120 <= v427 )
        {
          __memcpy_chk(&__src, &v456, v120, 1200);
          v50 = 0;
          if ( v120 != 0 )
          {
            v151 = v430;
            v114 = v428 == 2;
            v152 = &v430[236 * v428];
            *v440 = 0;
            v152[273] = 0;
            v50 = v120;
            if ( v114 )
              v151[871] = 0;
          }
        }
      }
    }
    v73 = v436;
    v429 = v50;
    if ( v424[284] == 0 )
    {
      v153 = v430[800];
      v154 = *(_QWORD *)(v430 + 803) + 1200LL;
      v72 = false;
      v114 = HIDWORD(v154) == v153;
      v155 = HIDWORD(v154) > v153;
      if ( v114 )
        v155 = (unsigned int)v154 > v430[799];
      if ( v155 )
      {
        v71 = v429;
        goto LABEL_465;
      }
    }
    v156 = 0;
    v442 = v427 - v429;
    if ( v427 - v429 >= 0x11 )
    {
      v156 = 0;
      v157 = &v430[236 * v428];
      v445 = (unsigned int)(v157 + 285);
      v441 = (size_t)(v157 + 288);
      v444 = &v453[v429];
      v158 = v442;
      while ( v73[6] <= 0x17u )
      {
        if ( ogquic_read_stream(v445, 0xFFFFFFFF, 0xFFFFFFFF, v158 - 13, out, &__n, &v450, &v449) == 0 )
        {
          v73 = v436;
          break;
        }
        v159 = v429;
        v160 = *(_DWORD *)out;
        v161 = *(_DWORD *)&out[4];
        v162 = v156 + 1;
        v318 = *(_DWORD *)out >= 0x40u;
        v453[v156 - 1 + v429] = 6;
        v163 = !v318;
        if ( v161 != 0 )
          v163 = false;
        v164 = 0;
        if ( v163 )
        {
          v165 = 1;
        }
        else
        {
          v166 = v160 < 0x4000;
          if ( v161 != 0 )
            v166 = false;
          if ( v166 )
          {
            v165 = 2;
            v164 = 64;
          }
          else
          {
            v167 = v160 < 0x40000000;
            if ( v161 != 0 )
              v167 = false;
            v164 = -64;
            v114 = !v167;
            v165 = 8;
            if ( !v114 )
            {
              v164 = 0x80;
              v165 = 4;
            }
          }
        }
        v168 = v156;
        v169 = (char *)v444 + v156;
        v170 = 8 * v165 - 8;
        for ( ii = 0; ii < v165; ++ii )
        {
          v172 = (v160 >> v170) | (v161 << (32 - v170));
          v173 = v170 - 32;
          v170 -= 8;
          if ( v173 >= 0 )
            v172 = v161 >> v173;
          v169[ii] = v172;
        }
        v453[v162 - 1 + v159] |= v164;
        v174 = __n;
        v175 = v165 + v162 + v159;
        v443 = v165 + v162;
        if ( __n >= 0x40 )
        {
          if ( __n >= 0x4000 )
          {
            v177 = -64;
            v176 = 8;
            if ( __n < 0x40000000 )
            {
              v177 = 0x80;
              v176 = 4;
            }
          }
          else
          {
            v176 = 2;
            v177 = 64;
          }
        }
        else
        {
          v176 = 1;
          v177 = 0;
        }
        v178 = 8 * v176 - 8;
        v179 = (char *)v444 + v165 + v168;
        for ( jj = 0; jj < v176; ++jj )
        {
          v181 = v174 >> v178;
          v182 = v178 - 32;
          v178 -= 8;
          if ( v182 >= 0 )
            LOBYTE(v181) = 0;
          v179[jj] = v181;
        }
        v183 = (_DWORD *)v445;
        v453[v175 - 1] |= v177;
        v184 = v176 + v443;
        memcpy(&v453[v429 - 1 + v176 + v443], (const void *)(v160 - *(_DWORD *)v441 + *v183), v174);
        v73 = v436;
        v156 = v184 + v174;
        v185 = *((_DWORD *)v436 + 6);
        if ( v185 != 24 )
        {
          *((_DWORD *)v436 + 6) = v185 + 1;
          v186 = &v73[7 * v185];
          *((_BYTE *)v186 + 28) = 1;
          v186[8] = 0;
          v186[9] = 0;
          v186[10] = v160;
          v186[11] = v161;
          v186[12] = v174;
          v186[13] = 0;
          *((_BYTE *)v186 + 29) = 0;
        }
        v158 = v442 - v156;
        if ( v442 - v156 <= 0x10 )
          break;
      }
    }
    v71 = v156 + v429;
    v441 = v156 + v429;
    if ( v428 == 2 )
    {
      v187 = v430;
      if ( v430[19] == 1 )
      {
        v188 = v430;
        v189 = 0;
        v190 = v427 - v71;
        if ( v430[841] != 0 && v190 >= 9 )
        {
          v189 = 9;
          v453[v71 - 1] = 27;
          v191 = &v453[v71 - 1];
          v192 = v187[842];
          *(_DWORD *)(v191 + 5) = v188[843];
          *(_DWORD *)(v191 + 1) = v192;
          v188[841] = 0;
        }
        if ( v188[817] != 0 )
        {
          if ( v190 - v189 < 9 )
          {
            v435 = v190;
          }
          else
          {
            v193 = v73[6];
            v435 = v190;
            if ( v193 <= 0x17 )
            {
              v194 = 0;
              v453[v189 - 1 + v71] = 16;
              v195 = v189;
              v196 = v189 + 1;
              v197 = v195;
              v198 = v71;
              v199 = v188[811];
              v200 = v196 + v198;
              v201 = v188[812];
              v441 = v198;
              v202 = v199 < 0x40;
              if ( v201 != 0 )
                v202 = false;
              if ( v202 )
              {
                v203 = 1;
              }
              else
              {
                if ( v199 < 0x4000 )
                  v194 = 1;
                if ( v201 != 0 )
                  v194 = 0;
                if ( v194 != 0 )
                {
                  v203 = 2;
                  LOBYTE(v194) = 64;
                }
                else
                {
                  v204 = v199 < 0x40000000;
                  if ( v201 != 0 )
                    v204 = false;
                  LOBYTE(v194) = -64;
                  v203 = 8;
                  if ( v204 )
                  {
                    LOBYTE(v194) = 0x80;
                    v203 = 4;
                  }
                }
              }
              v205 = 8 * v203 - 8;
              v206 = &v453[v441 + v197];
              for ( kk = 0; kk < v203; ++kk )
              {
                v208 = (v199 >> v205) | (v201 << (32 - v205));
                v209 = v205 - 32;
                v205 -= 8;
                if ( v209 >= 0 )
                  v208 = v201 >> v209;
                v206[kk] = v208;
              }
              v73 = v436;
              v189 = v196 + v203;
              v453[v200 - 1] |= v194;
              v73[6] = v193 + 1;
              v210 = &v73[7 * v193];
              *((_BYTE *)v210 + 28) = 3;
              *((_BYTE *)v210 + 29) = 0;
              v210[8] = 0;
              v210[9] = 0;
              v210[10] = 0;
              v210[11] = 0;
              v210[12] = 0;
              v210[13] = 0;
              v71 = v441;
              v188 = v430;
              v430[817] = 0;
            }
          }
        }
        else
        {
          v435 = v190;
        }
        v211 = (unsigned int *)v188[837];
        if ( v211 != NULL )
        {
          v444 = &v453[v71];
          do
          {
            if ( v435 - v189 < 0x20 )
              break;
            v212 = v73[6];
            if ( v212 > 0x17 )
              break;
            if ( v211[34] != 0 )
            {
              v445 = v189;
              v453[v189 - 1 + v71] = 17;
              v213 = v189 + 1;
              v214 = v189 + 1 + v71;
              v215 = *v211;
              v216 = 0;
              v217 = v211[1];
              v443 = v213;
              v218 = v215 < 0x40;
              if ( v217 != 0 )
                v218 = false;
              if ( v218 )
              {
                v219 = 1;
              }
              else
              {
                v220 = v215 < 0x4000;
                if ( v217 != 0 )
                  v220 = false;
                if ( v220 )
                {
                  v219 = 2;
                  v216 = 64;
                }
                else
                {
                  v221 = v215 < 0x40000000;
                  if ( v217 != 0 )
                    v221 = false;
                  v216 = -64;
                  v219 = 8;
                  if ( v221 )
                  {
                    v216 = 0x80;
                    v219 = 4;
                  }
                }
              }
              v222 = (char *)v444 + v445;
              v223 = 8 * v219 - 8;
              for ( mm = 0; mm < v219; ++mm )
              {
                v225 = (v215 >> v223) | (v217 << (32 - v223));
                if ( v223 - 32 >= 0 )
                  v225 = v217 >> (v223 - 32);
                v223 -= 8;
                v222[mm] = v225;
              }
              v453[v214 - 1] |= v216;
              v226 = 0;
              v227 = v211[32];
              v228 = v219 + v443;
              v229 = v211[33];
              v230 = v219 + v443 + v441;
              v231 = v227 < 0x40;
              if ( v229 != 0 )
                v231 = false;
              if ( v231 )
              {
                v232 = 1;
              }
              else
              {
                v233 = v227 < 0x4000;
                if ( v229 != 0 )
                  v233 = false;
                if ( v233 )
                {
                  v232 = 2;
                  v226 = 64;
                }
                else
                {
                  v234 = v227 < 0x40000000;
                  if ( v229 != 0 )
                    v234 = false;
                  v226 = -64;
                  v232 = 8;
                  if ( v234 )
                  {
                    v226 = 0x80;
                    v232 = 4;
                  }
                }
              }
              v235 = 8 * v232 - 8;
              v236 = (char *)v444 + v445 + v219;
              for ( nn = 0; nn < v232; ++nn )
              {
                v238 = (v227 >> v235) | (v229 << (32 - v235));
                v239 = v235 - 32;
                v235 -= 8;
                if ( v239 >= 0 )
                  v238 = v229 >> v239;
                v236[nn] = v238;
              }
              v73 = v436;
              v189 = v228 + v232;
              v453[v230 - 1] |= v226;
              v240 = *v211;
              v241 = v211[1];
              v73[6] = v212 + 1;
              v242 = &v73[7 * v212];
              *((_BYTE *)v242 + 28) = 4;
              v242[9] = v241;
              v242[8] = v240;
              *((_BYTE *)v242 + 29) = 0;
              v242[13] = 0;
              v242[12] = 0;
              v242[11] = 0;
              v242[10] = 0;
              v71 = v441;
              v211[34] = 0;
            }
            if ( v211[36] == 1 && v73[6] <= 0x17u )
            {
              v443 = v73[6];
              v243 = v189 + 1;
              v453[v189 - 1 + v71] = 4;
              v244 = v189 + 1 + v71;
              v245 = *v211;
              v246 = v211[1];
              v247 = 0;
              v248 = *v211 < 0x40;
              if ( v246 != 0 )
                v248 = false;
              if ( v248 )
              {
                v249 = 1;
              }
              else
              {
                v250 = v245 < 0x4000;
                if ( v246 != 0 )
                  v250 = false;
                if ( v250 )
                {
                  v249 = 2;
                  v247 = 64;
                }
                else
                {
                  v251 = v245 < 0x40000000;
                  if ( v246 != 0 )
                    v251 = false;
                  v247 = -64;
                  v249 = 8;
                  if ( v251 )
                  {
                    v247 = 0x80;
                    v249 = 4;
                  }
                }
              }
              v252 = 0;
              v253 = (char *)v444 + v189;
              v254 = 8 * v249 - 8;
              do
              {
                v255 = (v245 >> v254) | (v246 << (32 - v254));
                v256 = v254 - 32;
                v254 -= 8;
                if ( v256 >= 0 )
                  v255 = v246 >> v256;
                v253[v252++] = v255;
              }
              while ( v252 < v249 );
              v453[v244 - 1] |= v247;
              v257 = v249 + v243;
              v258 = v211[38];
              v259 = 0;
              v260 = v211[39];
              v261 = v249 + v243 + v441;
              v442 = v257;
              v262 = v258 < 0x40;
              if ( v260 != 0 )
                v262 = false;
              if ( v262 )
              {
                v263 = 1;
              }
              else
              {
                v264 = v258 < 0x4000;
                if ( v260 != 0 )
                  v264 = false;
                if ( v264 )
                {
                  v263 = 2;
                  v259 = 64;
                }
                else
                {
                  v265 = v258 < 0x40000000;
                  if ( v260 != 0 )
                    v265 = false;
                  v259 = -64;
                  v263 = 8;
                  if ( v265 )
                  {
                    v259 = 0x80;
                    v263 = 4;
                  }
                }
              }
              v266 = 8 * v263 - 8;
              v267 = (char *)v444 + v249 + v189;
              v268 = 0;
              v445 = v189;
              do
              {
                v269 = (v258 >> v266) | (v260 << (32 - v266));
                v270 = v266 - 32;
                v266 -= 8;
                if ( v270 >= 0 )
                  v269 = v260 >> v270;
                v267[v268++] = v269;
              }
              while ( v268 < v263 );
              v271 = v441;
              v272 = 0;
              v453[v261 - 1] |= v259;
              v273 = v211[7];
              v274 = v211[8];
              v442 += v263;
              v275 = v442 + v271;
              v276 = v273 < 0x40;
              if ( v274 != 0 )
                v276 = false;
              if ( v276 )
              {
                v277 = 1;
              }
              else
              {
                v278 = v273 < 0x4000;
                if ( v274 != 0 )
                  v278 = false;
                if ( v278 )
                {
                  v277 = 2;
                  v272 = 64;
                }
                else
                {
                  v279 = v273 < 0x40000000;
                  if ( v274 != 0 )
                    v279 = false;
                  v272 = -64;
                  v277 = 8;
                  if ( v279 )
                  {
                    v272 = 0x80;
                    v277 = 4;
                  }
                }
              }
              v280 = 8 * v277 - 8;
              v281 = v249 + v263 + v445;
              v282 = 0;
              v283 = (char *)v444 + v281;
              do
              {
                v284 = (v273 >> v280) | (v274 << (32 - v280));
                v285 = v280 - 32;
                v280 -= 8;
                if ( v285 >= 0 )
                  v284 = v274 >> v285;
                v283[v282++] = v284;
              }
              while ( v282 < v277 );
              v286 = v443;
              v73 = v436;
              v71 = v271;
              v114 = v443 == 24;
              v453[v275 - 1] |= v272;
              v287 = v277 + v442;
              if ( !v114 )
              {
                v288 = *v211;
                v289 = v211[1];
                v73[6] = v286 + 1;
                v290 = &v73[7 * v286];
                *((_BYTE *)v290 + 28) = 5;
                v290[9] = v289;
                v290[8] = v288;
                *((_BYTE *)v290 + 29) = 0;
                v290[13] = 0;
                v290[12] = 0;
                v290[11] = 0;
                v290[10] = 0;
              }
              v189 = v287;
              v211[36] = 3;
            }
            if ( v211[37] != 0 )
            {
              v291 = v73[6];
              if ( v291 <= 0x17 )
              {
                v453[v189 - 1 + v71] = 5;
                v292 = v189;
                v293 = v189 + 1;
                v294 = *v211;
                v295 = v292;
                v296 = v211[1];
                v297 = v293 + v71;
                v298 = *v211 < 0x40;
                if ( v296 != 0 )
                  v298 = false;
                v299 = 0;
                if ( v298 )
                {
                  v300 = 1;
                }
                else
                {
                  v301 = v294 < 0x4000;
                  if ( v296 != 0 )
                    v301 = false;
                  if ( v301 )
                  {
                    v300 = 2;
                    v299 = 64;
                  }
                  else
                  {
                    v302 = v294 < 0x40000000;
                    if ( v296 != 0 )
                      v302 = false;
                    v299 = -64;
                    v300 = 8;
                    if ( v302 )
                    {
                      v299 = 0x80;
                      v300 = 4;
                    }
                  }
                }
                v303 = 0;
                v304 = (char *)v444 + v295;
                v305 = 8 * v300 - 8;
                do
                {
                  v306 = (v294 >> v305) | (v296 << (32 - v305));
                  v307 = v305 - 32;
                  v305 -= 8;
                  if ( v307 >= 0 )
                    v306 = v296 >> v307;
                  v304[v303++] = v306;
                }
                while ( v303 < v300 );
                v73 = v436;
                v308 = v453[v297 - 1] | v299;
                v71 = v441;
                v453[v297 - 1] = v308;
                v309 = v300 + v293 + v71;
                v189 = v300 + v293 + 1;
                v453[v309 - 1] = 0;
                v310 = *v211;
                v311 = v211[1];
                v73[6] = v291 + 1;
                v312 = &v73[7 * v291];
                *((_BYTE *)v312 + 28) = 6;
                v312[9] = v311;
                v312[8] = v310;
                *((_BYTE *)v312 + 29) = 0;
                v312[13] = 0;
                v312[12] = 0;
                v312[11] = 0;
                v312[10] = 0;
                v211[37] = 0;
              }
            }
            v211 = (unsigned int *)v211[41];
          }
          while ( v211 != NULL );
        }
        v313 = v430;
        v314 = (size_t *)v430[838];
        if ( v314 != NULL )
        {
          v315 = v435;
          v444 = &v453[v71];
          while ( v313[834] != 0 )
          {
            v316 = *v314;
            v317 = 2;
            v318 = *v314 >= 0x40;
            if ( *v314 >= 0x40 )
            {
              v317 = 3;
              v318 = v316 >= 0x4000;
            }
            if ( v318 )
            {
              v317 = 9;
              if ( v316 < 0x40000000 )
                v317 = 5;
            }
            if ( v316 + v317 > v315 - v189 )
              break;
            v453[v189 - 1 + v71] = 49;
            v319 = v189 + 1;
            v320 = v189;
            v321 = *v314;
            v322 = v189 + 1 + v71;
            v445 = v319;
            if ( v321 >= 0x40 )
            {
              if ( v321 >= 0x4000 )
              {
                v324 = -64;
                v323 = 8;
                if ( v321 < 0x40000000 )
                {
                  v324 = 0x80;
                  v323 = 4;
                }
              }
              else
              {
                v323 = 2;
                v324 = 64;
              }
            }
            else
            {
              v323 = 1;
              v324 = 0;
            }
            v325 = 0;
            v326 = (char *)v444 + v320;
            v327 = 8 * v323 - 8;
            do
            {
              v328 = v321 >> v327;
              if ( v327 - 32 >= 0 )
                LOBYTE(v328) = 0;
              v327 -= 8;
              v326[v325++] = v328;
            }
            while ( v325 < v323 );
            v453[v322 - 1] |= v324;
            v329 = v323 + v445;
            memcpy(&v453[v323 - 1 + v445 + v71], v314 + 2, *v314);
            v330 = v430;
            v331 = *v314;
            v430[838] = v314[1];
            free(v314);
            v313 = v330;
            v315 = v435;
            v314 = (size_t *)v313[838];
            v189 = v331 + v329;
            if ( v314 == NULL )
              goto LABEL_380;
          }
          v313 = v430;
        }
        else
        {
          v315 = v435;
        }
LABEL_380:
        v444 = (_DWORD *)v313[837];
        if ( v444 != NULL )
        {
          v73 = v436;
          v443 = (unsigned int)&v453[v71];
          v439 = v313 + 809;
          v431 = v313 + 807;
          do
          {
            v332 = v315 - v189;
            if ( v315 - v189 >= 0x21 )
            {
              v434 = v444 + 19;
              v433 = v444 + 5;
              v432 = (uint64_t *)(v444 + 7);
              v440 = v444 + 2;
              while ( v73[6] <= 0x17u && v444[36] == 0 )
              {
                v333 = v189;
                v334 = *v434;
                v335 = v434[1];
                v461 = *v432;
                v337 = *v439;
                v338 = v439[1];
                v339 = *v431;
                v340 = v431[1];
                v414 = &v450;
                v415 = &v449;
                v341 = v340 > v338;
                if ( v340 == v338 )
                  v341 = v339 > v337;
                v342 = __PAIR64__(v340, v339) - __PAIR64__(v338, v337) + v461;
                if ( !v341 )
                  v342 = v461;
                v343 = HIDWORD(v342) < v335;
                if ( HIDWORD(v342) == v335 )
                  v343 = (unsigned int)v342 < v334;
                if ( !v343 )
                  v342 = __PAIR64__(v335, v334);
                if ( ogquic_read_stream((int)v440, v342, HIDWORD(v342), v332 - 19, out, &__n, v414, v415) == 0 )
                {
                  v73 = v436;
                  v189 = v333;
                  v315 = v435;
                  break;
                }
                v438 = v450;
                v344 = 14;
                v445 = v333;
                if ( v450 != 0 )
                  v344 = 15;
                v453[v333 - 1 + v71] = v344;
                v345 = v333 + 1;
                v346 = v333 + 1 + v71;
                v347 = 0;
                v348 = *v444;
                v349 = v444[1];
                v350 = *v444 < 0x40u;
                if ( v349 != 0 )
                  v350 = false;
                if ( v350 )
                {
                  v351 = 1;
                }
                else
                {
                  v352 = v348 < 0x4000;
                  if ( v349 != 0 )
                    v352 = false;
                  if ( v352 )
                  {
                    v351 = 2;
                    v347 = 64;
                  }
                  else
                  {
                    v353 = v348 < 0x40000000;
                    if ( v349 != 0 )
                      v353 = false;
                    v347 = -64;
                    v351 = 8;
                    if ( v353 )
                    {
                      v347 = 0x80;
                      v351 = 4;
                    }
                  }
                }
                v354 = 0;
                v355 = v443 + v445;
                v356 = 8 * v351 - 8;
                do
                {
                  v357 = (v348 >> v356) | (v349 << (32 - v356));
                  v358 = v356 - 32;
                  v356 -= 8;
                  if ( v358 >= 0 )
                    v357 = v349 >> v358;
                  *(_BYTE *)(v355 + v354++) = v357;
                }
                while ( v354 < v351 );
                v453[v346 - 1] |= v347;
                v359 = v351 + v345 + v71;
                v360 = *(_DWORD *)&out[4];
                v361 = 0;
                v437 = v351 + v345;
                v362 = *(_DWORD *)out < 0x40u;
                if ( *(_DWORD *)&out[4] != 0 )
                  v362 = false;
                if ( v362 )
                {
                  v363 = v71;
                  v364 = 1;
                }
                else
                {
                  v365 = *(_DWORD *)out < 0x4000u;
                  if ( *(_DWORD *)&out[4] != 0 )
                    v365 = false;
                  v363 = v71;
                  if ( v365 )
                  {
                    v364 = 2;
                    v361 = 64;
                  }
                  else
                  {
                    v366 = *(_DWORD *)out < 0x40000000u;
                    if ( *(_DWORD *)&out[4] != 0 )
                      v366 = false;
                    v361 = -64;
                    v114 = !v366;
                    v364 = 8;
                    if ( !v114 )
                    {
                      v361 = 0x80;
                      v364 = 4;
                    }
                  }
                }
                v367 = 8 * v364 - 8;
                v368 = 0;
                v369 = *(_DWORD *)out;
                v370 = v443 + v445 + v351;
                do
                {
                  v371 = (v360 << (32 - v367)) | (v369 >> v367);
                  v372 = v367 - 32;
                  v373 = v367 - 32 < 0;
                  v367 -= 8;
                  if ( !v373 )
                    v371 = v360 >> v372;
                  *(_BYTE *)(v370 + v368++) = v371;
                }
                while ( v368 < v364 );
                v374 = v453[v359 - 1];
                v442 = v369;
                v453[v359 - 1] = v374 | v361;
                v375 = __n;
                v437 += v364;
                v376 = v437 + v363;
                if ( __n >= 0x40 )
                {
                  if ( __n >= 0x4000 )
                  {
                    v378 = -64;
                    v377 = 8;
                    if ( __n < 0x40000000 )
                    {
                      v378 = 0x80;
                      v377 = 4;
                    }
                  }
                  else
                  {
                    v377 = 2;
                    v378 = 64;
                  }
                }
                else
                {
                  v377 = 1;
                  v378 = 0;
                }
                v379 = 8 * v377 - 8;
                v380 = v351 + v364 + v445 + v443;
                for ( i1 = 0; i1 < v377; ++i1 )
                {
                  v382 = v375 >> v379;
                  v383 = v379 - 32;
                  v379 -= 8;
                  if ( v383 >= 0 )
                    LOBYTE(v382) = 0;
                  *(_BYTE *)(v380 + i1) = v382;
                }
                v453[v376 - 1] |= v378;
                v384 = v377 + v437;
                if ( v375 != 0 )
                  memcpy(&v453[v441 - 1 + v384], (const void *)(v442 - *v433 + *v440), v375);
                v189 = v384 + v375;
                if ( v449 != 0 )
                  *(_QWORD *)v439 += v375;
                v73 = v436;
                v315 = v435;
                v385 = *((_DWORD *)v436 + 6);
                if ( v385 != 24 )
                {
                  v386 = v385 + 1;
                  v387 = (char *)v436 + 28 * v385;
                  v388 = *v444;
                  v389 = v444[1];
                  *((_DWORD *)v436 + 6) = v386;
                  v387[28] = 2;
                  *((_DWORD *)v387 + 8) = v388;
                  v390 = v442;
                  *((_DWORD *)v387 + 9) = v389;
                  *((_DWORD *)v387 + 10) = v390;
                  LOBYTE(v390) = v438;
                  *((_DWORD *)v387 + 11) = v360;
                  *((_DWORD *)v387 + 12) = v375;
                  *((_DWORD *)v387 + 13) = 0;
                  v387[29] = v390;
                }
                v71 = v441;
                v332 = v315 - v189;
                if ( v315 - v189 <= 0x20 )
                  break;
              }
            }
            v444 = (_DWORD *)v444[41];
            v313 = v430;
          }
          while ( v444 != NULL );
        }
        else
        {
          v73 = v436;
        }
        v71 += v189;
        v430 = v313;
      }
    }
    v391 = v424 + 284;
    v72 = v71 > v429;
    if ( v424[284] != 0 )
    {
      if ( v71 < v427 && v71 <= v429 )
      {
LABEL_460:
        v72 = true;
        v453[v71++ - 1] = 1;
      }
    }
    else
    {
      if ( v428 != 2 )
      {
LABEL_464:
        *v391 = 0;
        goto LABEL_465;
      }
      if ( v430[870] != 0 && v71 <= v429 && v71 < v427 )
        goto LABEL_460;
    }
    if ( v72 && v428 == 2 )
      v430[870] = 0;
    goto LABEL_464;
  }
  v43 = v14 + 850;
  v44 = strlen((const char *)v14 + 3400);
  __src = 28;
  v45 = v40[845];
  v46 = 0;
  v47 = v40[846];
  v430 = v40;
  v48 = v45 < 0x40;
  if ( v47 != 0 )
    v48 = false;
  if ( v48 )
  {
    v426 = v16;
    v49 = 1;
  }
  else
  {
    v426 = v16;
    if ( v45 < 0x4000 )
      v46 = 1;
    if ( v47 != 0 )
      v46 = 0;
    if ( v46 != 0 )
    {
      v49 = 2;
      LOBYTE(v46) = 64;
    }
    else
    {
      v56 = v45 < 0x40000000;
      if ( v47 != 0 )
        v56 = false;
      LOBYTE(v46) = -64;
      v49 = 8;
      if ( v56 )
      {
        LOBYTE(v46) = 0x80;
        v49 = 4;
      }
    }
  }
  v57 = 8 * v49 - 8;
  for ( i2 = 0; i2 < v49; ++i2 )
  {
    v59 = (v45 >> v57) | (v47 << (32 - v57));
    v60 = v57 - 32;
    v57 -= 8;
    if ( v60 >= 0 )
      v59 = v47 >> v60;
    v453[i2] = v59;
  }
  v61 = v453[0] | v46;
  v62 = v49 + 2;
  v453[0] = v61;
  v453[v49] = 0;
  if ( v44 >= 0x40 )
  {
    if ( v44 >= 0x4000 )
    {
      v64 = -64;
      v63 = 8;
      if ( v44 < 0x40000000 )
      {
        v64 = 0x80;
        v63 = 4;
      }
    }
    else
    {
      v63 = 2;
      v64 = 64;
    }
  }
  else
  {
    v63 = 1;
    v64 = 0;
  }
  v65 = &v453[v49 + 1];
  v66 = 8 * v63 - 8;
  for ( i3 = 0; i3 < v63; ++i3 )
  {
    v68 = v44 >> v66;
    v69 = v66 - 32;
    v66 -= 8;
    if ( v69 >= 0 )
      LOBYTE(v68) = 0;
    v65[i3] = v68;
  }
  v70 = v63 + v62;
  v453[v62 - 1] |= v64;
  memcpy(&v453[v63 - 1 + v62], v43, v44);
  v71 = v70 + v44;
  v72 = false;
  v73 = v436;
LABEL_465:
  if ( v71 == 0 )
  {
    v39 = v73;
    goto LABEL_471;
  }
  v444 = (_DWORD *)(v426 + 20);
  v445 = v72;
  if ( v426 + 20 + v71 >= a5 )
  {
    v436 = v73;
  }
  else
  {
    v436 = v73;
    v392 = -4 - v426 + a5 - 16 - v71;
    if ( v392 > v427 - v71 )
      v392 = v427 - v71;
    memset(&v453[v71 - 1], 0, v392);
    v71 += v392;
  }
  v394 = (const uint8_t *)v423;
  v395 = v416;
  if ( v71 >= 0xFFFFFFFC )
    v453[v71++ - 1] = 0;
  v396 = v421;
  if ( v395 != 0 )
  {
    v394[v395] = ((uint16_t)(v71 + 20) >> 8) | 0x40;
    v394[v395 + 1] = v71 + 20;
  }
  v397 = (uint8_t *)&v394[v396];
  memcpy((void *)&v394[v396], &__src, v71);
  v398 = &v430[236 * v428];
  outl = 0;
  ogquic_build_nonce((int)(v398 + 78), v425, v422, iv);
  v399 = v398[79];
  v443 = (unsigned int)(v398 + 79);
  if ( v399 == 4867 )
  {
    crypto_aead_init_ietf(v447, v398 + 88, iv);
    crypto_aead_write(v447, v397, &v394[v71 + v396], v394, v396, v397, v71);
    crypto_wipe(v447, 48);
LABEL_480:
    v8 = (unsigned int)v444 + v71;
    v400 = v428;
    if ( *(_DWORD *)v443 == 4867 )
    {
      v401 = v426;
      crypto_chacha20_ietf(
        __dst,
        ogquic_zero5,
        5,
        &v430[236 * v428 + 99],
        &v394[v426 + 8],
        *v397 | (v394[v426 + 5] << 8) | (v394[v426 + 6] << 16) | (v394[v426 + 7] << 24));
    }
    else
    {
      AES_encrypt(v397, out, (const AES_KEY *)&v430[236 * v428 + 109]);
      memcpy(__dst, out, 5u);
      v401 = v426;
    }
    v404 = 15;
    v405 = __dst[0];
    if ( v400 == 2 )
      v404 = 31;
    *v394 ^= v404 & __dst[0];
    v406 = v418;
    v394[v401] ^= BYTE1(v405);
    v394[v406] ^= BYTE2(v405);
    v394[v417] ^= HIBYTE(v405);
    v394[v419] ^= LOBYTE(__dst[1]);
    ++*v420;
    v407 = v436;
    v408 = v445;
    *(_DWORD *)v436 = v425;
    v407[1] = v422;
    *((_QWORD *)v407 + 1) = a6;
    v407[4] = v8;
    v407[5] = v408;
    if ( v408 != 0 || v407[6] != 0 )
    {
      v409 = &v430[236 * v400 + 276];
      do
      {
        v410 = v409;
        v411 = *v409;
        v409 = (size_t *)(*v409 + 700);
      }
      while ( v411 != 0 );
      *v410 = (size_t)v407;
      if ( v408 != 0 )
      {
        v412 = v430;
        v413 = &v430[236 * v400];
        *(_QWORD *)(v430 + 803) += v8;
        *((_QWORD *)v413 + 141) = a6;
        *((_QWORD *)v412 + 434) = a6;
      }
    }
    else
    {
      free(v407);
    }
    return v8;
  }
  if ( EVP_CipherInit_ex((EVP_CIPHER_CTX *)v398[108], NULL, NULL, NULL, iv, 1) == 1 )
  {
    v402 = (EVP_CIPHER_CTX **)(v398 + 108);
    if ( EVP_CipherUpdate(*v402, NULL, &outl, v394, v396) == 1
      && (v71 == 0 || EVP_CipherUpdate(*v402, v397, &outl, v397, v71) == 1)
      && EVP_CipherFinal_ex(*v402, (uint8_t *)&v394[v71 + v396], &outl) == 1
      && EVP_CIPHER_CTX_ctrl(*v402, 16, 16, (void *)&v394[v71 + v396]) == 1 )
    {
      goto LABEL_480;
    }
  }
  free(v436);
  v403 = v430;
  v8 = 0;
  if ( v430[19] != 2 )
  {
    v430[19] = 2;
    v403[20] = (size_t)"packet encryption failed";
    return 0;
  }
  return v8;
}



static void ogquic_release_stream(int a1, _DWORD *a2) {
  int v3; // r2
  _BOOL4 v4; // r1
  _BOOL4 v5; // r2
  bool v6; // zf
  _DWORD **v7; // r2
  _DWORD *v8; // r0
  _DWORD *v9; // r1
  int v10; // r3
  bool v11; // zf

  v3 = *a2 & 3;
  v4 = false;
  if ( v3 == 3 )
    goto LABEL_27;
  v4 = true;
  if ( a2[15] != 0 )
  {
    v4 = true;
    if ( a2[17] != 0 )
      v4 = a2[3] != 0;
  }
  v6 = v3 == 2;
  v5 = false;
  if ( !v6 )
  {
LABEL_27:
    v5 = false;
    if ( a2[35] != 2 )
    {
      if ( a2[31] == 0 )
        return;
      v5 = *((_QWORD *)a2 + 12) != *(_QWORD *)(a2 + 29);
    }
  }
  if ( !v4 )
  {
    v6 = !v5;
    if ( !v5 )
      v6 = a2[36] == 0;
    if ( v6 && a2[37] == 0 && a2[34] == 0 )
    {
      v7 = (_DWORD **)(a1 + 3348);
      do
      {
        v8 = v7;
        v9 = *v7;
        v10 = (int)*v7;
        if ( *v7 != NULL )
          v10 = 1;
        v11 = v9 == a2;
        if ( v9 != a2 )
        {
          v7 = (_DWORD **)(v9 + 41);
          v11 = v10 == 0;
        }
      }
      while ( !v11 );
      if ( v9 != NULL )
      {
        *v8 = a2[41];
        OGQUICBufferFree(a2 + 2);
        free((void *)a2[9]);
        a2[11] = 0;
        a2[10] = 0;
        a2[9] = 0;
        free((void *)a2[12]);
        a2[14] = 0;
        a2[13] = 0;
        a2[12] = 0;
        OGQUICBufferFree(a2 + 21);
        free((void *)a2[26]);
        free(a2);
      }
    }
  }
}



static int ogquic_range_remove(int a1, unsigned int a2, unsigned int a3, unsigned int a4, unsigned int a5) {
  int v5; // r8
  unsigned int v7; // r9
  unsigned int v8; // r10
  unsigned int *v9; // r0
  unsigned int *v10; // r1
  unsigned int v11; // r3
  unsigned int v12; // r12
  _BOOL4 v13; // r6
  int64_t v14; // r4
  _BOOL4 v15; // r2
  _BOOL4 v16; // r2
  _BOOL4 v17; // r2
  _BOOL4 v18; // r6
  _BOOL4 v19; // r3
  _BOOL4 v20; // r6
  unsigned int v21; // [sp+4h] [bp-24h]

  v5 = a1;
  v7 = *(_DWORD *)(a1 + 4);
  if ( v7 != 0 )
  {
    v21 = 0;
    while ( 2 )
    {
      v8 = v21++;
      while ( 1 )
      {
        v9 = (unsigned int *)(*(_DWORD *)v5 + 16 * v8);
        v10 = v9 + 2;
        v11 = v9[2];
        v12 = v9[3];
        v13 = v12 <= a3;
        if ( v12 == a3 )
          v13 = v11 <= a2;
        if ( v13 )
          break;
        v14 = *(_QWORD *)v9;
        v15 = v9[1] < a5;
        if ( v9[1] == a5 )
          v15 = *v9 < a4;
        if ( !v15 )
          break;
        v16 = HIDWORD(v14) < a3;
        if ( HIDWORD(v14) == a3 )
          v16 = (unsigned int)v14 < a2;
        if ( v16 )
          goto LABEL_18;
        v17 = v12 > a5;
        if ( v12 == a5 )
          v17 = v11 > a4;
        if ( v17 )
        {
LABEL_18:
          v18 = HIDWORD(v14) >= a3;
          if ( HIDWORD(v14) == a3 )
            v18 = (unsigned int)v14 >= a2;
          if ( !v18 )
          {
            v20 = v12 <= a5;
            if ( v12 == a5 )
              v20 = v11 <= a4;
            if ( !v20 )
            {
              *v10 = a2;
              v9[3] = a3;
              return ogquic_range_add((void **)v5, a4, a5, v11, v12);
            }
          }
          v19 = HIDWORD(v14) >= a3;
          if ( HIDWORD(v14) == a3 )
            v19 = (unsigned int)v14 >= a2;
          if ( v19 )
          {
            *v9 = a4;
            v9[1] = a5;
          }
          else
          {
            *v10 = a2;
            v9[3] = a3;
          }
          break;
        }
        memmove(v9, (const void *)(*(_DWORD *)v5 + 16 * v21), 16 * (v7 - v8) - 16);
        a1 = *(_DWORD *)(v5 + 4);
        v7 = a1 - 1;
        *(_DWORD *)(v5 + 4) = a1 - 1;
        if ( v8 >= a1 - 1 )
          return a1;
      }
      a1 = v21;
      if ( v21 < v7 )
        continue;
      break;
    }
  }
  return a1;
}



static int ogquic_range_add(void **a1, unsigned int a2, unsigned int a3, unsigned int a4, unsigned int a5) {
  _BOOL4 v7; // r1
  _BOOL4 v9; // r2
  int v10; // r0
  int v11; // r1
  unsigned int v12; // lr
  unsigned int v13; // r8
  int v14; // r11
  int64_t v15; // r0
  _BOOL4 v16; // r0
  _BOOL4 v17; // r1
  _BOOL4 v18; // r3
  unsigned int *v19; // r1
  unsigned int v20; // r12
  unsigned int v21; // r0
  _BOOL4 v22; // r9
  int v23; // r5
  char *v24; // r0
  char *v25; // r0
  char *v26; // r0
  char *v27; // r0
  int v29; // r2
  int v30; // r1
  unsigned int v31; // r11
  unsigned int *v32; // r12
  unsigned int v33; // r9
  unsigned int *v34; // r1
  unsigned int v35; // r5
  unsigned int v36; // r6
  _BOOL4 v37; // r6
  unsigned int v38; // r2
  unsigned int v39; // r6
  bool v40; // cf
  bool v41; // zf
  _BOOL4 v42; // r3
  char *v43; // [sp+0h] [bp-24h]
  char *__dst; // [sp+4h] [bp-20h]

  v7 = a2 >= a4;
  v41 = a3 == a5;
  v9 = a3 >= a5;
  v10 = 0;
  if ( v41 )
    v9 = v7;
  v11 = 1;
  if ( !v9 )
  {
    v12 = (unsigned int)a1[1];
    v13 = 0;
    do
    {
      v14 = v10;
      if ( v13 >= v12 )
        goto LABEL_12;
      ++v13;
      v15 = *(_QWORD *)((char *)*a1 + v10 + 8);
      v16 = (unsigned int)v15 < a2;
      v41 = HIDWORD(v15) == a3;
      v17 = HIDWORD(v15) < a3;
      if ( v41 )
        v17 = v16;
      v10 = v14 + 16;
    }
    while ( v17 );
    v43 = (char *)*a1;
    v18 = false;
    __dst = (char *)*a1 + v10;
    v19 = (unsigned int *)((char *)*a1 + v14);
    v20 = *v19;
    v21 = *((_DWORD *)__dst - 3);
    v22 = v21 > a5;
    if ( v21 == a5 )
      v22 = v20 > a4;
    if ( v22 )
    {
LABEL_12:
      if ( (void *)v12 != a1[2] )
      {
        v24 = (char *)*a1;
        goto LABEL_18;
      }
      v23 = 8;
      if ( v12 != 0 )
        v23 = 2 * v12;
      v24 = (char *)realloc(*a1, 16 * v23);
      v11 = 0;
      if ( v24 != NULL )
      {
        *a1 = v24;
        a1[2] = (void *)v23;
        v12 = (unsigned int)a1[1];
LABEL_18:
        memmove(&v24[v14 + 16], &v24[v14], 16 * v12 - v14);
        v25 = (char *)*a1;
        *(_DWORD *)&v25[v14] = a2;
        v26 = &v25[v14];
        *((_DWORD *)v26 + 1) = a3;
        *((_DWORD *)v26 + 2) = a4;
        *((_DWORD *)v26 + 3) = a5;
        v27 = (char *)a1[1] + 1;
LABEL_19:
        v11 = 1;
        a1[1] = v27;
      }
    }
    else
    {
      if ( v21 <= a3 )
        v18 = true;
      if ( v21 == a3 )
        v18 = v20 <= a2;
      v29 = 0;
      if ( !v18 )
      {
        *v19 = a2;
        v19[1] = a3;
      }
      v30 = 0;
      v32 = (unsigned int *)(__dst - 8);
      v31 = *((_DWORD *)__dst - 2);
      v33 = *((_DWORD *)__dst - 1);
      if ( v31 >= a4 )
        v29 = 1;
      if ( v33 >= a5 )
        v30 = 1;
      if ( v33 == a5 )
        v30 = v29;
      v41 = v30 == 0;
      v11 = 1;
      if ( v41 )
      {
        *v32 = a4;
        *((_DWORD *)__dst - 1) = a5;
        v31 = a4;
        v33 = a5;
      }
      if ( v13 < v12 )
      {
        v34 = (unsigned int *)(__dst + 8);
        v35 = v13;
        do
        {
          v36 = *(v34 - 1);
          v41 = v36 == v33;
          v37 = v36 > v33;
          if ( v41 )
            v37 = *(v34 - 2) > v31;
          if ( v37 )
            break;
          v38 = *v34;
          v39 = v34[1];
          v40 = *v34 >= v31;
          v41 = *v34 == v31;
          v34 += 4;
          v42 = v39 <= v33;
          ++v35;
          if ( v39 == v33 )
            v42 = v41 || !v40;
          if ( !v42 )
          {
            *v32 = v38;
            *((_DWORD *)__dst - 1) = v39;
            v31 = v38;
            v33 = v39;
          }
        }
        while ( v35 < v12 );
        v11 = 1;
        if ( v35 > v13 )
        {
          memmove(__dst, &v43[16 * v35], 16 * (v12 - v35));
          v27 = (char *)a1[1] + v13 - v35;
          goto LABEL_19;
        }
      }
    }
  }
  return v11;
}



static int ogquic_build_nonce(int a1, int a2, unsigned int a3, uint8_t *a4) {
  int result; // r0

  memcpy(a4, (const void *)(a1 + 72), 0xCu);
  a4[11] ^= a2;
  a4[10] ^= BYTE1(a2);
  a4[9] ^= BYTE2(a2);
  a4[8] ^= HIBYTE(a2);
  a4[7] ^= a3;
  a4[6] ^= BYTE1(a3);
  a4[5] ^= BYTE2(a3);
  result = a4[4] ^ HIBYTE(a3);
  a4[4] = result;
  return result;
}



static int ogquic_read_stream(
        int a1,
        unsigned int a2,
        unsigned int a3,
        unsigned int a4,
        _QWORD *a5,
        unsigned int *a6,
        _DWORD *a7,
        _DWORD *a8) {
  int v9; // r5
  unsigned int v10; // r12
  uint64_t v12; // r10
  _QWORD *v13; // lr
  int64_t *v14; // r1
  unsigned int v16; // lr
  _BOOL4 v17; // r9
  int v18; // r4
  unsigned int v19; // r1
  int v20; // r9
  int v21; // r12
  unsigned int v22; // r1
  _BOOL4 v24; // r5
  int v25; // r5
  _BOOL4 v26; // r3
  _BOOL4 v27; // r3
  int v28; // r2
  uint64_t v29; // kr10_8
  int v30; // r0
  int v33; // [sp+8h] [bp-1Ch]
  uint64_t v34; // 0:r0.4,4:r4.4
  int64_t v35; // 0:r2.4,4:r6.4
  int64_t v36; // 0:r6.4,4:r0.4

  v9 = 0;
  LODWORD(v34) = *(_DWORD *)(a1 + 4);
  v10 = *(_DWORD *)(a1 + 12);
  HIDWORD(v34) = *(_DWORD *)(a1 + 16);
  *a8 = 0;
  *a7 = 0;
  v12 = v34 + v10;
  v13 = a5;
  if ( *(_DWORD *)(a1 + 44) == 0 )
  {
    v36 = *(_QWORD *)(a1 + 20);
    v24 = HIDWORD(v36) >= HIDWORD(v12);
    if ( HIDWORD(v36) == HIDWORD(v12) )
      v24 = (unsigned int)v36 >= (unsigned int)v12;
    if ( v24 )
      goto LABEL_35;
    v25 = 0;
    v26 = HIDWORD(v36) >= a3;
    if ( HIDWORD(v36) == a3 )
      v26 = (unsigned int)v36 >= a2;
    if ( v26 )
    {
LABEL_35:
      v9 = 0;
      if ( *(_DWORD *)(a1 + 52) == 0 )
        return v9;
      v9 = 0;
      if ( *(_DWORD *)(a1 + 60) != 0 )
        return v9;
      if ( *(_DWORD *)(a1 + 56) != 0 )
      {
        v9 = 0;
        if ( *(_DWORD *)(a1 + 64) == 0 || v12 != v36 )
          return v9;
      }
      else
      {
        v9 = 0;
        if ( v12 != v36 )
          return v9;
      }
      v22 = 0;
      *a5 = v12;
      *a6 = 0;
    }
    else
    {
      *a5 = v36;
      v27 = HIDWORD(v12) < a3;
      if ( HIDWORD(v12) == a3 )
        v27 = (unsigned int)v12 < a2;
      if ( v27 )
      {
        a3 = HIDWORD(v12);
        a2 = v12;
      }
      v29 = __PAIR64__(a3, a2) - v36;
      v28 = (__PAIR64__(a3, a2) - v36) >> 32;
      v22 = v29;
      v30 = v28;
      if ( v28 != 0 )
        v30 = 1;
      if ( (unsigned int)v29 > a4 )
        v25 = 1;
      if ( v28 != 0 )
        v25 = v30;
      if ( v25 != 0 )
        v22 = a4;
      *a6 = v22;
      *(_QWORD *)(a1 + 20) += v22;
      *a8 = 1;
    }
    goto LABEL_43;
  }
  v14 = *(int64_t **)(a1 + 40);
  v35 = *v14;
  v33 = v34 + v10;
  LODWORD(v12) = (v34 + v10) >> 32;
  v16 = *((_DWORD *)v14 + 2);
  HIDWORD(v12) = *((_DWORD *)v14 + 3);
  v17 = *((_DWORD *)v14 + 1) < HIDWORD(v34);
  if ( *((_DWORD *)v14 + 1) == HIDWORD(v34) )
    v17 = (unsigned int)v35 < v10;
  if ( v17 )
  {
    HIDWORD(v35) = HIDWORD(v34);
    LODWORD(v35) = v10;
  }
  v18 = 0;
  *a5 = v35;
  v20 = (__PAIR64__(HIDWORD(v12), v16) - v35) >> 32;
  v19 = v16 - v35;
  HIDWORD(v12) = v12;
  v21 = v20;
  if ( v20 != 0 )
    v21 = 1;
  if ( v19 > a4 )
    v18 = 1;
  if ( v20 != 0 )
    v18 = v21;
  if ( v18 != 0 )
    v19 = a4;
  *a6 = v19;
  ogquic_range_remove(a1 + 40, v35, HIDWORD(v35), v19 + v35, (__PAIR64__(HIDWORD(v35), v19) + (unsigned int)v35) >> 32);
  v22 = *a6;
  v13 = a5;
  LODWORD(v12) = v33;
  if ( *a6 != 0 )
  {
LABEL_43:
    v9 = 1;
    if ( *(_DWORD *)(a1 + 52) != 0 )
    {
      v9 = 1;
      if ( *v13 + v22 == v12 )
      {
        v9 = 1;
        if ( *(_QWORD *)(a1 + 20) == v12 )
        {
          v9 = 1;
          if ( *(_DWORD *)(a1 + 60) == 0 )
          {
            if ( *(_DWORD *)(a1 + 56) == 0 || (v9 = 1, *(_DWORD *)(a1 + 64) != 0) )
            {
              v9 = 1;
              *a7 = 1;
              *(_DWORD *)(a1 + 56) = 1;
              *(_DWORD *)(a1 + 64) = 0;
            }
          }
        }
      }
    }
  }
  return v9;
}



static int ogquic_rotate_crypto(int a1, int a2) {
  int v4; // r6
  uint8_t v6[32]; // [sp+8h] [bp-3Ch] BYREF

  v4 = 0;
  OGQUICHKDFExpandLabel((const void *)(a2 + 8), "quic ku", NULL, 0, v6, 0x20u);
  memset((void *)a1, 0, 0x170u);
  if ( ogquic_init_crypto(a1, *(_DWORD *)(a2 + 4), v6) != 0 )
  {
    memcpy((void *)(a1 + 84), (const void *)(a2 + 84), 0x20u);
    if ( *(_DWORD *)(a2 + 4) == 4865 )
      AES_set_encrypt_key((const uint8_t *)(a1 + 84), 128, (AES_KEY *)(a1 + 124));
    crypto_wipe(v6, 32);
    return 1;
  }
  return v4;
}



static int ogquic_decrypt_packet(
        int a1,
        int a2,
        int a3,
        const uint8_t *a4,
        int a5,
        uint8_t *a6,
        unsigned int a7) {
  int v9; // r6
  int v10; // r10
  int v11; // r5
  _BYTE v13[48]; // [sp+14h] [bp-5Ch] BYREF
  int outl; // [sp+44h] [bp-2Ch] BYREF
  uint8_t __dst[12]; // [sp+48h] [bp-28h] BYREF

  v9 = 0;
  outl = 0;
  if ( a7 >= 0x10 )
  {
    ogquic_build_nonce(a1, a2, a3, __dst);
    v10 = a7 - 16;
    if ( *(_DWORD *)(a1 + 4) == 4867 )
    {
      crypto_aead_init_ietf(v13, a1 + 40, __dst);
      v11 = crypto_aead_read(v13, a6, &a6[v10], a4, a5, a6, v10);
      crypto_wipe(v13, 48);
      return v11 == 0;
    }
    else
    {
      v9 = 0;
      if ( EVP_CipherInit_ex(*(EVP_CIPHER_CTX **)(a1 + 120), NULL, NULL, NULL, __dst, 0) == 1 )
      {
        v9 = 0;
        if ( EVP_CipherUpdate(*(EVP_CIPHER_CTX **)(a1 + 120), NULL, &outl, a4, a5) == 1 )
        {
          if ( a7 == 16 || (v9 = 0, EVP_CipherUpdate(*(EVP_CIPHER_CTX **)(a1 + 120), a6, &outl, a6, v10) == 1) )
          {
            v9 = 0;
            if ( EVP_CIPHER_CTX_ctrl(*(EVP_CIPHER_CTX **)(a1 + 120), 17, 16, &a6[v10]) == 1 )
            {
              v9 = EVP_CipherFinal_ex(*(EVP_CIPHER_CTX **)(a1 + 120), &a6[v10], &outl);
              if ( v9 != 1 )
                return 0;
            }
          }
        }
      }
    }
  }
  return v9;
}



static int ogquic_receive_stream(char **a1, unsigned int a2, unsigned int a3, char *a4, unsigned int a5) {
  char *v6; // r6
  _BOOL4 v7; // r3
  char *v9; // r0
  char **v10; // r4
  uint64_t v11; // r4
  uint64_t v12; // kr00_8
  bool v13; // zf
  _BOOL4 v14; // r6
  int v15; // r1
  unsigned int v16; // r5
  char *v17; // r4
  char *v18; // r10
  unsigned int v19; // r0
  char *v20; // r8
  bool v21; // cf
  char *v22; // r0
  char **v24; // [sp+4h] [bp-30h]
  unsigned int __n; // [sp+Ch] [bp-28h]
  unsigned int v26; // [sp+14h] [bp-20h]

  v6 = a1[4];
  v7 = false;
  __n = a5;
  v26 = (unsigned int)v6;
  v10 = a1 + 3;
  v9 = a1[3];
  v24 = v10;
  v11 = __PAIR64__(a3, a5) + a2;
  v12 = v11;
  v13 = HIDWORD(v11) == (_DWORD)v6;
  v14 = HIDWORD(v11) <= (unsigned int)v6;
  if ( v13 )
    v14 = (unsigned int)v11 <= (unsigned int)v9;
  v15 = 1;
  if ( !v14 )
  {
    v16 = a2;
    if ( v26 <= a3 )
      v7 = true;
    if ( v26 == a3 )
      v7 = (unsigned int)v9 <= a2;
    if ( v7 )
    {
      v26 = a3;
    }
    else
    {
      v16 = (unsigned int)v9;
      __n = a5 - (_DWORD)&v9[-a2];
      a4 = &v9[(_DWORD)a4 - a2];
    }
    v17 = a1[1];
    v18 = (char *)(v12 - (_DWORD)v9);
    if ( (int)v12 - (int)v9 <= (unsigned int)v17 )
      goto LABEL_21;
    v19 = (unsigned int)a1[2];
    if ( (unsigned int)v18 <= v19 )
    {
      v22 = *a1;
      goto LABEL_20;
    }
    if ( v19 == 0 )
      v19 = 4096;
    do
    {
      v20 = (char *)v19;
      v21 = v19 >= (unsigned int)v18;
      v19 *= 2;
    }
    while ( !v21 );
    v22 = (char *)realloc(*a1, (size_t)v20);
    v15 = 0;
    if ( v22 != NULL )
    {
      *a1 = v22;
      a1[2] = v20;
LABEL_20:
      memset(&v17[(_DWORD)v22], 0, v18 - v17);
      a1[1] = v18;
      v9 = *v24;
LABEL_21:
      memcpy(&(*a1)[v16 - (_DWORD)v9], a4, __n);
      return ogquic_range_add((void **)a1 + 5, v16, v26, v12, HIDWORD(v12));
    }
  }
  return v15;
}



static int ogquic_consume_ranges(int a1, unsigned int a2, unsigned int a3, unsigned int a4, unsigned int a5, int a6) {
  int64_t **v8; // r11
  uint64_t v10; // kr00_8
  int64_t v11; // r0
  int64_t *v12; // r10
  int64_t v13; // r2
  bool v14; // zf
  int64_t v15; // r4
  unsigned int v16; // r5
  unsigned int v17; // r6
  _BOOL4 v18; // r3

  v8 = (int64_t **)(a1 + 28);
  v10 = __PAIR64__(a5, a4) + __PAIR64__(a3, a2);
  ogquic_range_add((void **)(a1 + 28), a2, a3, v10, HIDWORD(v10));
  ogquic_range_remove(a1 + 40, a2, a3, v10, HIDWORD(v10));
  LODWORD(v11) = a6;
  if ( a6 != 0 )
  {
    LODWORD(v11) = 1;
    *(_DWORD *)(a1 + 60) = 1;
  }
  HIDWORD(v11) = *(_DWORD *)(a1 + 32);
  if ( HIDWORD(v11) != 0 )
  {
    v12 = (int64_t *)(a1 + 12);
    do
    {
      LODWORD(v11) = *v8;
      v13 = *v12;
      v15 = **v8;
      v14 = HIDWORD(v15) == *(_DWORD *)(a1 + 16);
      HIDWORD(v15) = HIDWORD(v15) > *(_DWORD *)(a1 + 16);
      if ( v14 )
        HIDWORD(v15) = (unsigned int)v15 > *(_DWORD *)v12;
      if ( HIDWORD(v15) != 0 )
        break;
      v16 = *(_DWORD *)(v11 + 8);
      v17 = *(_DWORD *)(v11 + 12);
      v14 = v17 == HIDWORD(v13);
      v18 = v17 <= HIDWORD(v13);
      if ( v14 )
        v18 = v16 <= (unsigned int)v13;
      if ( !v18 )
      {
        OGQUICBufferConsume((void *)a1, v16 - v13);
        *(_DWORD *)v12 = v16;
        *(_DWORD *)(a1 + 16) = v17;
        v11 = *(_QWORD *)(a1 + 28);
      }
      memmove((void *)v11, (const void *)(v11 + 16), 16 * HIDWORD(v11) - 16);
      LODWORD(v11) = *(_DWORD *)(a1 + 32);
      HIDWORD(v11) = v11 - 1;
      *(_DWORD *)(a1 + 32) = v11 - 1;
    }
    while ( (_DWORD)v11 != 1 );
  }
  return v11;
}



static int ogquic_init_crypto(int a1, int a2, const void *a3) {
  EVP_CIPHER_CTX *v5; // r0
  int v7; // r0
  EVP_CIPHER_CTX *v8; // r6
  int v9; // r5
  const EVP_CIPHER *v10; // r0

  v5 = *(EVP_CIPHER_CTX **)(a1 + 120);
  if ( v5 != NULL )
    EVP_CIPHER_CTX_free(v5);
  crypto_wipe(a1, 368);
  v7 = 32;
  *(_DWORD *)(a1 + 4) = a2;
  if ( a2 == 4865 )
    v7 = 16;
  *(_DWORD *)(a1 + 116) = v7;
  memcpy((void *)(a1 + 8), a3, 0x20u);
  OGQUICHKDFExpandLabel(a3, "quic key", NULL, 0, (uint8_t *)(a1 + 40), *(_DWORD *)(a1 + 116));
  OGQUICHKDFExpandLabel(a3, "quic iv", NULL, 0, (uint8_t *)(a1 + 72), 0xCu);
  OGQUICHKDFExpandLabel(a3, "quic hp", NULL, 0, (uint8_t *)(a1 + 84), *(_DWORD *)(a1 + 116));
  if ( a2 != 4865 )
    goto LABEL_11;
  v8 = EVP_CIPHER_CTX_new();
  v9 = 0;
  *(_DWORD *)(a1 + 120) = v8;
  if ( v8 != NULL )
  {
    v10 = (const EVP_CIPHER *)EVP_aes_128_gcm();
    if ( EVP_CipherInit_ex(v8, v10, NULL, NULL, NULL, 1) == 1 )
    {
      v9 = 0;
      if ( EVP_CIPHER_CTX_ctrl(*(EVP_CIPHER_CTX **)(a1 + 120), 9, 12, NULL) == 1
        && EVP_CipherInit_ex(
             *(EVP_CIPHER_CTX **)(a1 + 120),
             NULL,
             NULL,
             (const uint8_t *)(a1 + 40),
             NULL,
             -1) == 1 )
      {
        AES_set_encrypt_key((const uint8_t *)(a1 + 84), 128, (AES_KEY *)(a1 + 124));
LABEL_11:
        v9 = 1;
        *(_DWORD *)a1 = 1;
      }
    }
  }
  return v9;
}



int ogquic_verify_certificate(int a1, X509 *a2) {
  void *v4; // r4
  X509_STORE *v5; // r11
  bool v6; // zf
  BIO *v7; // r4
  X509 *bio_X509; // r5
  int v9; // r4
  STACK *v10; // r10
  X509_STORE_CTX *v11; // r0
  X509 *v12; // r5
  int v13; // r8
  int v14; // r0
  void *v15; // r1
  unsigned int v16; // r2
  int v17; // r0
  size_t v18; // r0
  X509_STORE_CTX *ctx; // [sp+8h] [bp-34h]
  int v21; // [sp+Ch] [bp-30h] BYREF
  _BYTE v22[16]; // [sp+10h] [bp-2Ch] BYREF

  v4 = *(void **)(a1 + 64);
  v5 = X509_STORE_new();
  v6 = v5 == NULL;
  if ( v5 != NULL )
    v6 = v4 == NULL;
  if ( !v6 )
  {
    v7 = BIO_new_mem_buf(v4, -1);
    if ( v7 != NULL )
    {
      while ( 1 )
      {
        bio_X509 = PEM_read_bio_X509(v7, NULL, NULL, NULL);
        if ( bio_X509 == NULL )
          break;
        X509_STORE_add_cert(v5, bio_X509);
        X509_free(bio_X509);
      }
    }
    BIO_free(v7);
    ERR_clear_error();
  }
  v9 = 0;
  v10 = (STACK *)OPENSSL_sk_new_null();
  v11 = X509_STORE_CTX_new();
  if ( v10 != NULL )
  {
    if ( v5 != NULL )
    {
      ctx = v11;
      if ( v11 != NULL )
      {
        v12 = a2;
        if ( *(_DWORD *)(a1 + 720) >= 2u )
        {
          v13 = 0;
          do
          {
            v14 = a1 + 4 * v13;
            v21 = *(_DWORD *)(v14 + 660);
            v15 = d2i_X509(NULL, (const unsigned char **)&v21, *(_DWORD *)(v14 + 692));
            if ( v15 != NULL )
              OPENSSL_sk_push(v10, v15);
            v16 = v13 + 2;
            ++v13;
          }
          while ( v16 < *(_DWORD *)(a1 + 720) );
        }
        v9 = 0;
        if ( X509_STORE_CTX_init(ctx, v5, v12, v10) == 1 )
        {
          v9 = 0;
          if ( X509_verify_cert(ctx) == 1 )
          {
            if ( inet_pton(2, *(const char **)(a1 + 56), v22) == 1 || inet_pton(30, *(const char **)(a1 + 56), v22) == 1 )
            {
              v17 = X509_check_ip_asc(v12, *(_DWORD *)(a1 + 56), 0);
            }
            else
            {
              v18 = strlen(*(const char **)(a1 + 56));
              v17 = X509_check_host((int)v12, *(char **)(a1 + 56), v18, 4, 0);
            }
            v9 = v17;
            if ( v17 != 1 )
              v9 = 0;
          }
        }
      }
    }
    else
    {
      ctx = v11;
    }
  }
  else
  {
    ctx = v11;
  }
  if ( ctx != NULL )
    X509_STORE_CTX_free(ctx);
  if ( v10 != NULL )
    OPENSSL_sk_pop_free(v10, ogquic_x509_free);
  if ( v5 != NULL )
    X509_STORE_free(v5);
  ERR_clear_error();
  return v9;
}



OGQUICConnection *OGQUICConnectionCreate(const OGQUICConfig *a1, uint64_t a2) {
  unsigned int *v3; // r4
  void *result; // r0
  unsigned int v5; // r11
  int v6; // r5
  char v7; // r1
  char *v8; // r8
  size_t v9; // r10
  int v10; // r10
  unsigned int v11; // r0
  unsigned int v12; // r12
  unsigned int v13; // r2
  unsigned int v14; // r0
  bool v15; // cc
  int v16; // r3
  char v17; // r9
  _BOOL4 v18; // r3
  int v19; // r6
  unsigned int i; // r3
  int v21; // r4
  int v22; // r1
  char *v23; // r6
  unsigned int v24; // r3
  unsigned int v25; // r9
  size_t v26; // r2
  char v27; // r12
  _BYTE *v28; // r6
  int v29; // r0
  unsigned int j; // r5
  size_t v31; // r4
  int v32; // r1
  unsigned int v33; // r5
  unsigned int v34; // r1
  char *v35; // r0
  void *v36; // r0
  unsigned int *v37; // [sp+0h] [bp-16Ch]
  char *v39; // [sp+Ch] [bp-160h]
  void *__src; // [sp+10h] [bp-15Ch]
  _QWORD v41[6]; // [sp+14h] [bp-158h] BYREF
  int v42; // [sp+44h] [bp-128h]
  int v43; // [sp+48h] [bp-124h]
  uint32_t v44; // [sp+4Ch] [bp-120h] BYREF
  char v45; // [sp+50h] [bp-11Ch] BYREF
  char v46; // [sp+51h] [bp-11Bh]
  _BYTE v47[254]; // [sp+52h] [bp-11Ah]

  v3 = (unsigned int *)calloc(1u, 0xDA0u);
  result = NULL;
  if ( v3 != NULL )
  {
    memcpy(v3, a1, 0x48u);
    if ( *((_QWORD *)v3 + 3) == 0 )
    {
      v3[6] = 30000;
      v3[7] = 0;
    }
    v5 = *((_DWORD *)a1 + 17);
    v39 = (char *)a1;
    v6 = 0;
    v37 = v3 + 6;
    v7 = v5;
    if ( v5 != 0 )
      v7 = 1;
    if ( ((uint8_t)v7 & (v5 < 0x15)) == 0 )
      v5 = 8;
    __src = v3 + 61;
    v3[66] = v5;
    if ( v5 != 0 )
    {
      v8 = (char *)(v3 + 61);
      do
      {
        v9 = v5;
        v44 = arc4random();
        if ( v5 >= 4 )
          v9 = 4;
        memcpy(v8, &v44, v9);
        v5 -= v9;
        v8 += v9;
      }
      while ( v5 != 0 );
    }
    v10 = (int)v3;
    v3[67] = arc4random();
    v3[68] = arc4random();
    v3[72] = 8;
    v11 = v3[67];
    v3[74] = v3[68];
    v3[73] = v11;
    v3[800] = 0;
    v3[799] = 12000;
    v3[802] = 0xFFFFFFFF;
    v3[801] = 0xFFFFFFFF;
    v3[790] = 0;
    v3[789] = 333;
    v3[792] = 0;
    v3[791] = 166;
    v3[812] = 0;
    v3[811] = 0x1000000;
    v3[831] = 0;
    v3[830] = 25;
    v3[833] = 0;
    v3[832] = 3;
    *((_QWORD *)v3 + 433) = a2;
    *((_QWORD *)v3 + 434) = a2;
    v12 = *v37;
    v13 = v3[7];
    v14 = 1;
    v15 = *v37 > 0x3F;
    v45 = 1;
    if ( v15 )
      v6 = 1;
    if ( v13 != 0 )
      v16 = 1;
    else
      v16 = v6;
    if ( v16 != 0 )
    {
      if ( ((v12 >> 14) | (v13 << 18) | (v13 >> 14)) != 0 )
      {
        v18 = v12 < 0x40000000;
        if ( v13 != 0 )
          v18 = false;
        v14 = 8;
        v17 = -64;
        if ( v18 )
          v14 = 4;
        v46 = v14;
        if ( v18 )
          v17 = 0x80;
      }
      else
      {
        v14 = 2;
        v17 = 64;
        v46 = 2;
      }
    }
    else
    {
      v46 = 1;
      v17 = 0;
    }
    v19 = 8 * v14 - 8;
    for ( i = 0; i < v14; ++i )
    {
      v21 = (v12 >> v19) | (v13 << (32 - v19));
      v22 = v19 - 32;
      v19 -= 8;
      if ( v22 >= 0 )
        v21 = v13 >> v22;
      v47[i] = v21;
    }
    v23 = &v45 + v14;
    v47[0] |= v17;
    v23[2] = 3;
    v23[3] = 2;
    v24 = 1;
    v23[4] = 5;
    v23[5] = -36;
    v23[4] = *(&v45 + v14 + 4) | 0x40;
    v23[6] = 4;
    v23[7] = 4;
    v23[8] = 1;
    v23[9] = 0;
    v23[10] = 0;
    v23[11] = 0;
    v23[8] = *(&v45 + v14 + 8) | 0x80;
    v23[12] = 5;
    v23[13] = 4;
    v23[14] = 0;
    v23[15] = 32;
    *(&v45 + (v14 | 0x10)) = 0;
    v23[17] = 0;
    v23[14] = *(&v45 + v14 + 14) | 0x80;
    v23[18] = 6;
    v23[19] = 4;
    v23[20] = 0;
    v23[21] = 32;
    v23[22] = 0;
    v23[23] = 0;
    v23[20] = *(&v45 + v14 + 20) | 0x80;
    v23[24] = 7;
    v23[25] = 4;
    v23[26] = 0;
    v23[27] = 32;
    v23[28] = 0;
    v23[29] = 0;
    v23[26] = *(&v45 + v14 + 26) | 0x80;
    v23[30] = 8;
    v23[31] = 1;
    *(&v45 + (v14 | 0x20)) = 16;
    v23[33] = 9;
    v23[34] = 1;
    v23[35] = 16;
    v23[36] = 14;
    v23[37] = 1;
    v23[38] = 2;
    v25 = v14 + 40;
    v23[39] = 15;
    v26 = *(_DWORD *)(v10 + 264);
    if ( v26 >= 0x40 )
    {
      if ( v26 >= 0x4000 )
      {
        v27 = -64;
        v24 = 8;
        if ( v26 < 0x40000000 )
        {
          v27 = 0x80;
          v24 = 4;
        }
      }
      else
      {
        v24 = 2;
        v27 = 64;
      }
    }
    else
    {
      v27 = 0;
    }
    v28 = v23 + 40;
    v29 = 8 * v24 - 8;
    for ( j = 0; j < v24; ++j )
    {
      v31 = v26 >> v29;
      v32 = v29 - 32;
      v29 -= 8;
      if ( v32 >= 0 )
        LOBYTE(v31) = 0;
      v28[j] = v31;
    }
    v33 = v24 + v25;
    *(&v45 + v25) |= v27;
    memcpy(&v45 + v24 + v25, __src, v26);
    v34 = *(_DWORD *)(v10 + 264) + v33;
    if ( *((_DWORD *)v39 + 10) != 0 )
    {
      *(&v45 + v34) = 32;
      v35 = &v45 + v34;
      v34 += 6;
      v35[1] = 4;
      v35[2] = 0;
      v35[3] = 0;
      v35[4] = -1;
      v35[5] = -1;
      v35[2] |= 0x80u;
    }
    {
      OGQUICTLSConfig tls_config;
      const _DWORD *config_words = (const _DWORD *)v39;
      memset(&tls_config, 0, sizeof(tls_config));
      tls_config.server_name = (const char *)config_words[0];
      tls_config.alpn = (const char *)config_words[1];
      tls_config.skip_certificate_verification = (uint32_t)config_words[2];
      tls_config.certificate_sha256 = (const uint8_t *)config_words[3];
      tls_config.certificate_sha256_last = (const uint8_t *)config_words[4];
      tls_config.ca_pem = (const char *)config_words[5];
      tls_config.transport_parameters = (const uint8_t *)&v45;
      tls_config.transport_parameters_length = v34;
      tls_config.identity_key = (void *)config_words[11];
      tls_config.client_certificate = (const void *)config_words[12];
      tls_config.client_certificate_length = (uint32_t)config_words[13];
      tls_config.server_public_key = (const void *)config_words[14];
      tls_config.server_public_key_length = (uint32_t)config_words[15];
      tls_config.use_p256 = (uint32_t)config_words[16];
      v36 = (int)(uintptr_t)OGQUICTLSCreate(&tls_config);
    }
    *(_DWORD *)(v10 + 72) = v36;
    if ( v36 != NULL && ogquic_install_initial_keys(v10) != 0 && OGQUICTLSStart(*(void **)(v10 + 72)) != 0 )
    {
      ogquic_process_tls((int *)v10);
      *(_QWORD *)v10 = 0;
      *(_DWORD *)(v10 + 12) = 0;
      *(_DWORD *)(v10 + 20) = 0;
      *(_DWORD *)(v10 + 56) = 0;
      *(_DWORD *)(v10 + 44) = 0;
      *(_DWORD *)(v10 + 48) = 0;
      return (void *)v10;
    }
    else
    {
      OGQUICConnectionDestroy((void *)v10);
      return NULL;
    }
  }
  return result;
}



void OGQUICConnectionDestroy(OGQUICConnection *a1) {
  int v2; // r4
  char *v3; // r6
  EVP_CIPHER_CTX *v4; // r0
  EVP_CIPHER_CTX *v5; // r0
  _DWORD *v6; // r0
  _DWORD *v7; // r5
  int v8; // r6
  int v9; // r5
  int v10; // r6
  _DWORD *v11; // r0
  _DWORD *v12; // r4
  _DWORD *v13; // r0
  _DWORD *v14; // r4

  if ( a1 != NULL )
  {
    v2 = 0;
    do
    {
      v3 = (char *)a1 + 944 * v2;
      v4 = *((EVP_CIPHER_CTX **)v3 + 108);
      if ( v4 != NULL )
        EVP_CIPHER_CTX_free(v4);
      crypto_wipe(v3 + 312, 368);
      v5 = *((EVP_CIPHER_CTX **)v3 + 200);
      if ( v5 != NULL )
        EVP_CIPHER_CTX_free(v5);
      crypto_wipe(v3 + 680, 368);
      free(*((void **)v3 + 269));
      *((_DWORD *)v3 + 271) = 0;
      *((_DWORD *)v3 + 270) = 0;
      *((_DWORD *)v3 + 269) = 0;
      v6 = *((_DWORD **)v3 + 276);
      if ( v6 != NULL )
      {
        do
        {
          v7 = (_DWORD *)v6[175];
          free(v6);
          v6 = v7;
        }
        while ( v7 != NULL );
      }
      OGQUICBufferFree(v3 + 1140);
      free(*((void **)v3 + 292));
      *((_DWORD *)v3 + 294) = 0;
      *((_DWORD *)v3 + 293) = 0;
      *((_DWORD *)v3 + 292) = 0;
      free(*((void **)v3 + 295));
      *((_DWORD *)v3 + 297) = 0;
      *((_DWORD *)v3 + 296) = 0;
      *((_DWORD *)v3 + 295) = 0;
      OGQUICBufferFree(v3 + 1208);
      free(*((void **)v3 + 307));
      ++v2;
      *((_DWORD *)v3 + 309) = 0;
      *((_DWORD *)v3 + 308) = 0;
      *((_DWORD *)v3 + 307) = 0;
    }
    while ( v2 != 3 );
    v8 = *((_DWORD *)a1 + 837);
    if ( v8 != 0 )
    {
      do
      {
        v9 = *(_DWORD *)(v8 + 164);
        OGQUICBufferFree((void *)(v8 + 8));
        free(*(void **)(v8 + 36));
        *(_DWORD *)(v8 + 44) = 0;
        *(_DWORD *)(v8 + 40) = 0;
        *(_DWORD *)(v8 + 36) = 0;
        free(*(void **)(v8 + 48));
        *(_DWORD *)(v8 + 56) = 0;
        *(_DWORD *)(v8 + 52) = 0;
        *(_DWORD *)(v8 + 48) = 0;
        v10 = *((_DWORD *)a1 + 837);
        OGQUICBufferFree((void *)(v10 + 84));
        free(*(void **)(v10 + 104));
        *(_DWORD *)(v10 + 112) = 0;
        *(_DWORD *)(v10 + 108) = 0;
        *(_DWORD *)(v10 + 104) = 0;
        free(*((void **)a1 + 837));
        v8 = v9;
        *((_DWORD *)a1 + 837) = v9;
      }
      while ( v9 != 0 );
    }
    v11 = *((_DWORD **)a1 + 838);
    if ( v11 != NULL )
    {
      do
      {
        v12 = (_DWORD *)v11[1];
        free(v11);
        v11 = v12;
      }
      while ( v12 != NULL );
    }
    v13 = *((_DWORD **)a1 + 839);
    if ( v13 != NULL )
    {
      do
      {
        v14 = (_DWORD *)v13[1];
        free(v13);
        v13 = v14;
      }
      while ( v14 != NULL );
    }
    OGQUICTLSDestroy(*((void **)a1 + 18));
    free(*((void **)a1 + 76));
    free(a1);
  }
}



bool OGQUICConnectionReceive(OGQUICConnection *a1, const void *a2, size_t a3, uint64_t a4) {
  size_t v4; // r8
  _DWORD *v5; // r11
  int v7; // r6
  size_t v8; // r0
  _BYTE *v9; // r0
  const void *v10; // r1
  _BYTE *v11; // r4
  _BYTE *v12; // lr
  size_t v13; // r9
  size_t v14; // r5
  _BOOL4 v15; // r10
  unsigned int v16; // r8
  int v17; // r5
  unsigned int v18; // r5
  char v19; // r2
  uint8_t v20; // r4
  int v21; // r10
  uint8_t *v22; // r0
  unsigned int v23; // r3
  int v24; // r9
  char *v25; // r1
  int v26; // r2
  char *v27; // r4
  int v28; // r6
  char v29; // r12
  char v30; // t1
  char v31; // t1
  int v32; // r1
  int v33; // r11
  unsigned int v34; // r0
  unsigned int v35; // r12
  unsigned int v36; // r10
  int64_t v37; // kr00_8
  uint64_t v39; // kr08_8
  int v40; // r4
  _BOOL4 v41; // r4
  uint64_t v42; // kr10_8
  _BOOL4 v43; // r4
  unsigned int v44; // r6
  _BOOL4 v45; // r6
  unsigned int v46; // r8
  int v47; // r5
  unsigned int v48; // r4
  unsigned int v49; // r6
  unsigned int v50; // r0
  unsigned int v52; // r6
  char *v53; // r3
  int v54; // t1
  int64_t v55; // kr28_8
  unsigned int v57; // r3
  unsigned int v58; // r3
  unsigned int v59; // r4
  int64_t v60; // r0
  unsigned int v61; // r3
  char *v62; // r2
  int v63; // t1
  int64_t v64; // kr30_8
  unsigned int v66; // r12
  int v67; // r2
  unsigned int v68; // r4
  int v69; // r5
  EVP_CIPHER_CTX *v70; // r6
  const EVP_CIPHER *v71; // r0
  int v72; // r5
  size_t v73; // r0
  void *v74; // r0
  _DWORD *v75; // r4
  int v76; // r5
  unsigned int v77; // r6
  unsigned int v78; // r2
  _BOOL4 v79; // r3
  _DWORD *v80; // r0
  _DWORD *v81; // r4
  unsigned int v82; // r6
  unsigned int v83; // r0
  unsigned int v85; // r6
  char *v86; // r3
  int v87; // t1
  int64_t v88; // kr38_8
  EVP_CIPHER_CTX *v90; // r0
  EVP_CIPHER_CTX *v91; // r0
  size_t v92; // r2
  unsigned int v93; // r0
  unsigned int *v94; // r1
  unsigned int i; // r4
  unsigned int v96; // r5
  _BOOL4 v97; // r5
  unsigned int v98; // r5
  _BOOL4 v99; // r5
  unsigned int v100; // r3
  unsigned int v101; // r11
  uint8_t v102; // r0
  unsigned int v103; // r9
  unsigned int v104; // r10
  unsigned int v106; // r1
  char *v107; // r0
  int v108; // t1
  _BOOL4 v109; // r1
  _BOOL4 v110; // r1
  int64_t v111; // r4
  unsigned int v114; // r12
  unsigned int v115; // r0
  unsigned int v117; // r4
  unsigned int v118; // r5
  char *v119; // r6
  int v120; // t1
  unsigned int v123; // r2
  unsigned int v124; // r1
  unsigned int v126; // r12
  char *v127; // r0
  unsigned int v128; // r3
  int v129; // t1
  unsigned int v130; // lr
  unsigned int v131; // r8
  unsigned int v132; // r0
  int v133; // r6
  char *v134; // r5
  unsigned int v135; // r4
  int v136; // t1
  uint8_t v137; // r3
  unsigned int v138; // r10
  unsigned int v139; // r8
  char *v141; // r4
  unsigned int v142; // r3
  int v143; // t1
  uint8_t v144; // r3
  unsigned int v145; // r6
  unsigned int v146; // r8
  unsigned int v147; // r4
  unsigned int v148; // r0
  unsigned int v149; // r6
  char *v150; // r3
  int v151; // t1
  _BOOL4 v152; // r6
  unsigned int v153; // r0
  _BYTE *v154; // r9
  size_t v155; // r12
  unsigned int v156; // lr
  unsigned int v157; // r8
  unsigned int v158; // r0
  unsigned int v160; // r5
  char *v161; // r3
  unsigned int v162; // r6
  int v163; // t1
  unsigned int v164; // lr
  unsigned int v165; // r0
  unsigned int v167; // r4
  char *v168; // r3
  unsigned int v169; // r6
  int v170; // t1
  unsigned int v171; // r4
  int64_t v172; // kr70_8
  unsigned int v173; // r3
  unsigned int v174; // r2
  int64_t v175; // r0
  char *v176; // r6
  unsigned int v177; // r4
  int v178; // t1
  unsigned int v179; // r4
  unsigned int v180; // r2
  int v181; // r6
  unsigned int v182; // r4
  char *v183; // r3
  int v184; // t1
  _BOOL4 v185; // r4
  uint64_t v186; // kr50_8
  uint64_t v187; // kr58_8
  _BOOL4 v188; // r0
  unsigned int v189; // r4
  _BOOL4 v190; // r0
  unsigned int v191; // r0
  bool v192; // cf
  unsigned int v193; // r4
  unsigned int v194; // lr
  unsigned int v195; // r0
  unsigned int v197; // r4
  char *v198; // r3
  unsigned int v199; // r6
  int v200; // t1
  unsigned int v201; // lr
  unsigned int v202; // r0
  unsigned int v203; // r1
  unsigned int v204; // r2
  char *v205; // r6
  unsigned int v206; // r5
  int v207; // t1
  unsigned int v208; // r6
  unsigned int v209; // r8
  unsigned int v211; // r6
  char *v212; // r3
  int v213; // t1
  int v214; // r3
  _BOOL4 v215; // r3
  unsigned int v216; // r5
  unsigned int v217; // r2
  unsigned int v218; // r6
  _BOOL4 v219; // r2
  int64_t v220; // r0
  int64_t v221; // kr80_8
  unsigned int v222; // r6
  unsigned int v223; // r1
  unsigned int v225; // r6
  char *v226; // r3
  unsigned int v227; // r4
  int v228; // t1
  unsigned int v229; // lr
  unsigned int v230; // r4
  unsigned int v231; // r12
  unsigned int v232; // r3
  int v233; // r6
  unsigned int v234; // r4
  char *v235; // r5
  int v236; // t1
  int *v237; // r0
  unsigned int v238; // r6
  unsigned int v239; // r1
  unsigned int v240; // r0
  unsigned int v241; // r2
  unsigned int v242; // r6
  char *v243; // r3
  int v244; // t1
  unsigned int v245; // r6
  _BOOL4 v246; // r6
  unsigned int v247; // r3
  unsigned int v248; // r12
  unsigned int v249; // r6
  unsigned int v250; // r5
  char *v251; // r0
  unsigned int v252; // r4
  int v253; // t1
  int *k; // r0
  uint8_t v255; // r0
  unsigned int v256; // r3
  unsigned int v257; // r6
  char *v258; // r0
  unsigned int v259; // r2
  int v260; // t1
  unsigned int v261; // r4
  int v262; // r10
  unsigned int v263; // r0
  int64_t v264; // r2
  unsigned int v265; // r1
  _BOOL4 v266; // r2
  _BOOL4 v267; // r1
  _DWORD *v268; // r1
  int v269; // r11
  _DWORD *v270; // r8
  _DWORD *v271; // r10
  unsigned int v272; // r1
  _DWORD *v273; // r3
  unsigned int v274; // r6
  unsigned int v276; // r5
  _BOOL4 v277; // r5
  unsigned int v278; // r5
  _BOOL4 v279; // r5
  unsigned int j; // r6
  char *v281; // r0
  int v282; // r1
  _DWORD **v283; // r3
  _DWORD *v284; // r5
  _DWORD **v286; // r2
  unsigned int v287; // r2
  _BOOL4 v288; // r3
  int64_t v289; // kr88_8
  unsigned int v290; // r2
  unsigned int v291; // r0
  _BOOL4 v292; // r0
  unsigned int v294; // r1
  _BOOL4 v295; // r1
  uint64_t v296; // r0
  unsigned int v297; // r3
  unsigned int v298; // r12
  unsigned int v299; // r6
  int v300; // r5
  char *v301; // r0
  unsigned int v302; // r4
  int v303; // t1
  int *v304; // r0
  int v305; // r3
  _BOOL4 v306; // r3
  int v307; // r4
  unsigned int v309; // r6
  unsigned int v310; // r1
  int64_t v311; // r2
  unsigned int v312; // r6
  char *v313; // r0
  int v314; // t1
  int64_t *v315; // r5
  unsigned int v316; // r6
  _BOOL4 v317; // r6
  int v318; // r0
  unsigned int v319; // r2
  _BOOL4 v320; // r2
  unsigned int v321; // r2
  char *v322; // r0
  unsigned int v323; // r1
  int v324; // t1
  uint64_t v325; // r0
  _BOOL4 v326; // r0
  _BOOL4 v327; // r1
  _DWORD *v328; // r0
  unsigned int v329; // r1
  _BOOL4 v330; // r1
  _BOOL4 v331; // r1
  uint64_t v332; // r0
  int v333; // r2
  uint64_t v334; // r0
  int v335; // r0
  int v336; // r1
  bool v337; // zf
  uint64_t v338; // r0
  _DWORD *v341; // r0
  _DWORD *v342; // r1
  unsigned int v343; // r6
  _BOOL4 v344; // r5
  _DWORD *v345; // r4
  EVP_CIPHER_CTX *v346; // r0
  EVP_CIPHER_CTX *v347; // r0
  unsigned int v348; // r6
  _BOOL4 v349; // r6
  _DWORD *v350; // r6
  uint64_t v351; // kr98_8
  uint8_t v353; // r0
  unsigned int v354; // r2
  size_t v355; // r5
  int v356; // r1
  unsigned int v357; // r6
  unsigned int v358; // r2
  char *v359; // r0
  int v360; // t1
  _DWORD *v361; // r0
  unsigned int v362; // r0
  unsigned int v363; // r8
  unsigned int v364; // r10
  _BOOL4 v365; // r0
  unsigned int v366; // r1
  _BOOL4 v367; // r1
  unsigned int v368; // r3
  unsigned int v369; // r9
  _BOOL4 v371; // r2
  _BOOL4 v372; // r3
  _BOOL4 v373; // r2
  _BOOL4 v374; // r3
  unsigned int v375; // r2
  _BOOL4 v376; // r1
  _BOOL4 v378; // r5
  unsigned int v379; // r4
  unsigned int v380; // r12
  _BOOL4 v381; // r5
  unsigned int v382; // lr
  int64_t v383; // krA8_8
  _BOOL4 v384; // r6
  uint64_t v385; // r0
  _BOOL4 v386; // r6
  uint64_t v387; // krB8_8
  bool v388; // cf
  unsigned int v389; // r0
  bool v390; // cf
  _BOOL4 v391; // r6
  int v392; // r0
  int v393; // r2
  _BOOL4 v394; // r2
  _DWORD *v395; // r1
  size_t v396; // r0
  bool v397; // cc
  _DWORD *v398; // r6
  _DWORD *v399; // r1
  _DWORD *v400; // r0
  int v401; // r2
  const char *v402; // r0
  unsigned int v403; // r2
  unsigned int v404; // r1
  int64_t v405; // r4
  unsigned int v406; // r2
  char *v407; // r0
  int v408; // t1
  unsigned int v409; // r6
  unsigned int v410; // r9
  unsigned int v412; // r6
  char *v413; // r1
  int v414; // t1
  int v415; // r6
  _BOOL4 v416; // r6
  unsigned int *v418; // r4
  unsigned int v419; // r1
  unsigned int v420; // r1
  _BOOL4 v421; // r1
  int v422; // r0
  _DWORD *v423; // r0
  _DWORD *v424; // r1
  unsigned int v425; // r6
  _BOOL4 v426; // r5
  _DWORD *v427; // r4
  EVP_CIPHER_CTX *v428; // r0
  EVP_CIPHER_CTX *v429; // r0
  int v430; // r4
  _BYTE *v431; // r5
  _BYTE *v432; // r3
  unsigned int v433; // r0
  size_t v434; // r8
  _BYTE *v435; // r4
  int v436; // r5
  _BYTE *v437; // r8
  _DWORD *v438; // r8
  const uint8_t *v439; // r0
  unsigned int *v441; // [sp+30h] [bp-1B40h]
  _DWORD *v442; // [sp+34h] [bp-1B3Ch]
  _DWORD *v443; // [sp+38h] [bp-1B38h]
  void *v444; // [sp+3Ch] [bp-1B34h]
  _DWORD *v445; // [sp+40h] [bp-1B30h]
  int64_t *v446; // [sp+44h] [bp-1B2Ch]
  char *v447; // [sp+4Ch] [bp-1B24h]
  int v448; // [sp+54h] [bp-1B1Ch]
  size_t v450; // [sp+64h] [bp-1B0Ch]
  unsigned int v451; // [sp+68h] [bp-1B08h]
  _DWORD *v452; // [sp+6Ch] [bp-1B04h]
  unsigned int *v453; // [sp+70h] [bp-1B00h]
  unsigned int v454; // [sp+74h] [bp-1AFCh]
  void *__s2; // [sp+78h] [bp-1AF8h]
  _DWORD *v456; // [sp+7Ch] [bp-1AF4h]
  char *v457; // [sp+80h] [bp-1AF0h]
  char *v458; // [sp+84h] [bp-1AECh]
  int v459; // [sp+88h] [bp-1AE8h]
  void *v460; // [sp+8Ch] [bp-1AE4h]
  char *v461; // [sp+90h] [bp-1AE0h]
  unsigned int v462; // [sp+94h] [bp-1ADCh]
  _DWORD *v463; // [sp+98h] [bp-1AD8h]
  _DWORD *v464; // [sp+9Ch] [bp-1AD4h]
  _QWORD *v465; // [sp+A0h] [bp-1AD0h]
  _DWORD *v466; // [sp+A4h] [bp-1ACCh]
  uint64_t *v467; // [sp+A8h] [bp-1AC8h]
  _DWORD *v468; // [sp+ACh] [bp-1AC4h]
  int64_t *v469; // [sp+B0h] [bp-1AC0h]
  int64_t *v470; // [sp+B4h] [bp-1ABCh]
  _DWORD *v471; // [sp+B8h] [bp-1AB8h]
  _DWORD *v472; // [sp+BCh] [bp-1AB4h]
  _DWORD *v473; // [sp+C0h] [bp-1AB0h]
  _DWORD *v474; // [sp+C4h] [bp-1AACh]
  _DWORD *v475; // [sp+C8h] [bp-1AA8h]
  unsigned int *v476; // [sp+CCh] [bp-1AA4h]
  void **v477; // [sp+120h] [bp-1A50h]
  int v478; // [sp+128h] [bp-1A48h]
  int v479; // [sp+12Ch] [bp-1A44h]
  _DWORD *v480; // [sp+130h] [bp-1A40h]
  int v481; // [sp+134h] [bp-1A3Ch]
  int v482; // [sp+138h] [bp-1A38h]
  unsigned int v483; // [sp+13Ch] [bp-1A34h]
  unsigned int *v484; // [sp+140h] [bp-1A30h]
  uint64_t *v485; // [sp+144h] [bp-1A2Ch]
  _DWORD *v486; // [sp+148h] [bp-1A28h]
  _DWORD *v487; // [sp+14Ch] [bp-1A24h]
  unsigned int v488; // [sp+150h] [bp-1A20h]
  _DWORD *v489; // [sp+154h] [bp-1A1Ch]
  unsigned int v490; // [sp+158h] [bp-1A18h]
  unsigned int v491; // [sp+15Ch] [bp-1A14h]
  _DWORD *v492; // [sp+160h] [bp-1A10h]
  char *v493; // [sp+168h] [bp-1A08h]
  char **v494; // [sp+170h] [bp-1A00h]
  size_t v495; // [sp+174h] [bp-19FCh]
  _DWORD *v496; // [sp+178h] [bp-19F8h]
  size_t v497; // [sp+17Ch] [bp-19F4h]
  unsigned int v498; // [sp+17Ch] [bp-19F4h]
  unsigned int v499; // [sp+17Ch] [bp-19F4h]
  unsigned int v500; // [sp+17Ch] [bp-19F4h]
  unsigned int v501; // [sp+180h] [bp-19F0h]
  unsigned int v502; // [sp+180h] [bp-19F0h]
  size_t v503; // [sp+184h] [bp-19ECh]
  int v504; // [sp+188h] [bp-19E8h]
  _BYTE *v505; // [sp+18Ch] [bp-19E4h]
  _DWORD *v506; // [sp+190h] [bp-19E0h]
  _DWORD *v507; // [sp+194h] [bp-19DCh]
  _DWORD *v508; // [sp+198h] [bp-19D8h]
  int v509; // [sp+19Ch] [bp-19D4h]
  int v510; // [sp+19Ch] [bp-19D4h]
  char v511; // [sp+19Ch] [bp-19D4h]
  int v512; // [sp+19Ch] [bp-19D4h]
  uint64_t v513; // [sp+1A0h] [bp-19D0h]
  uint64_t v514; // [sp+1A0h] [bp-19D0h]
  int v515; // [sp+1A0h] [bp-19D0h]
  _BYTE *v516; // [sp+1A4h] [bp-19CCh]
  unsigned int v517; // [sp+1A8h] [bp-19C8h]
  int64_t v519; // [sp+1A8h] [bp-19C8h]
  size_t v520; // [sp+1A8h] [bp-19C8h]
  void *v521; // [sp+1A8h] [bp-19C8h]
  unsigned int v522; // [sp+1ACh] [bp-19C4h]
  unsigned int v523; // [sp+1ACh] [bp-19C4h]
  unsigned int v524; // [sp+1ACh] [bp-19C4h]
  unsigned int v525; // [sp+1ACh] [bp-19C4h]
  _BYTE *v526; // [sp+1ACh] [bp-19C4h]
  unsigned int *v528; // [sp+1B4h] [bp-19BCh]
  size_t __n; // [sp+1B8h] [bp-19B8h]
  size_t __na; // [sp+1B8h] [bp-19B8h]
  size_t __nb; // [sp+1B8h] [bp-19B8h]
  _DWORD *v532; // [sp+1BCh] [bp-19B4h]
  _BYTE __b[368]; // [sp+1C4h] [bp-19ACh] BYREF
  _BYTE __dst[8]; // [sp+334h] [bp-183Ch] BYREF
  EVP_CIPHER_CTX *v535[92]; // [sp+33Ch] [bp-1834h] BYREF
  int outl; // [sp+4ACh] [bp-16C4h] BYREF
  int64_t v537; // [sp+4B0h] [bp-16C0h] BYREF
  int v538; // [sp+4B8h] [bp-16B8h]
  uint8_t v539[136]; // [sp+4BCh] [bp-16B4h] BYREF
  uint8_t out[16]; // [sp+544h] [bp-162Ch] BYREF
  uint8_t in; // [sp+554h] [bp-161Ch] BYREF
  _BYTE v542[3]; // [sp+555h] [bp-161Bh] BYREF
  _BYTE v543[4104]; // [sp+B48h] [bp-1028h] BYREF
  uint64_t v544; // 0:r0.4,4:r2.4
  uint64_t v545; // 0:r0.4,4:r2.4
  int64_t v546; // 0:r1.4,4:r0.4
  uint64_t v547; // 0:r1.4,4:r0.4
  uint64_t v548; // 0:r1.4,4:r0.4
  int64_t v549; // 0:r1.4,4:r2.4
  int64_t v550; // 0:r1.4,4:r2.4
  int64_t v551; // 0:r1.4,4:r2.4
  int64_t v552; // 0:r1.4,4:r2.4
  int64_t v553; // 0:r1.4,4:r2.4
  int64_t v554; // 0:r1.4,4:r2.4
  uint64_t v555; // 0:r2.4,4:r0.4
  uint64_t v556; // 0:r3.4,4:lr.4
  uint64_t v557; // 0:r5.4,4:r0.4
  uint64_t v558; // 0:r5.4,4:r0.4
  uint64_t v559; // 0:r5.4,4:r8.4
  uint64_t v560; // 0:r6.4,4:r3.4
  uint64_t v561; // 0:r6.4,4:r5.4
  uint64_t v562; // 0:r11.4,4:^1A8.4
  int64_t v563; // 0:lr.4,4:r8.4

  v4 = a3;
  v5 = a1;
  v490 = a4;
  if ( *((_DWORD *)a1 + 19) != 2 || (v7 = 0, *((_DWORD *)a1 + 844) != 0) )
  {
    v8 = a3;
    if ( a3 == 0 )
      v8 = 1;
    v9 = malloc(v8);
    v7 = 0;
    if ( v9 != NULL )
    {
      v10 = a2;
      v11 = v9;
      v505 = v9;
      memcpy(v9, v10, v4);
      v12 = v11;
      v13 = 0;
      v448 = (int)&v11[v4 - 16];
      v461 = v11 + 2;
      v447 = v11 + 1;
      v458 = v11 + 8;
      v446 = (int64_t *)(v5 + 848);
      v445 = v5 + 845;
      v444 = v5 + 850;
      v457 = (char *)(v5 + 21);
      v476 = v5 + 807;
      v475 = v5 + 842;
      v489 = v5 + 840;
      v474 = v5 + 839;
      v473 = v5 + 516;
      v472 = v5 + 406;
      v471 = v5 + 314;
      v470 = (int64_t *)(v5 + 820);
      v469 = (int64_t *)(v5 + 818);
      v468 = v5 + 811;
      v467 = (uint64_t *)(v5 + 813);
      v532 = v5 + 837;
      v508 = v5 + 801;
      v507 = v5 + 799;
      v506 = v5 + 805;
      v466 = v5 + 830;
      v485 = (uint64_t *)(v5 + 791);
      v484 = v5 + 789;
      v492 = v5 + 795;
      v465 = v5 + 793;
      v464 = v5 + 832;
      v443 = v5 + 280;
      v442 = v5 + 170;
      v456 = v5 + 78;
      v441 = v5 + 866;
      v528 = v5 + 803;
      v460 = v5 + 67;
      __s2 = v5 + 61;
      while ( 1 )
      {
        if ( v13 >= v4 || v5[19] == 2 )
          goto LABEL_674;
        v430 = (char)v12[v13];
        v431 = v12;
        memset(v535, 0, sizeof(v535));
        v12 = v431;
        v66 = v4 - v13;
        v432 = &v431[v13];
        if ( v430 > -1 )
        {
          v436 = v5[66];
          v15 = true;
          if ( v436 + 21 > v66 )
            goto LABEL_673;
          v515 = v430;
          v488 = v4 - v13;
          v526 = v432;
          v437 = v12;
          v15 = true;
          if ( memcmp(v432 + 1, __s2, v5[66]) != 0 )
          {
            v12 = v437;
            goto LABEL_672;
          }
          v66 = v488;
          v59 = v436 + 1;
          v17 = 2;
          v516 = NULL;
          v12 = v437;
          __n = 0;
        }
        else
        {
          v15 = true;
          if ( v66 < 7 )
            goto LABEL_673;
          __nb = ((uint8_t)v430 >> 4) & 3;
          v515 = v430;
          v433 = __builtin_bswap32(*(_DWORD *)(v432 + 1));
          if ( v433 != 1 )
          {
            v15 = true;
            if ( v433 != 0 )
              goto LABEL_673;
            v5[19] = 2;
            v5[20] = "server does not support QUIC v1";
            goto LABEL_670;
          }
          v434 = (uint8_t)v431[v13 + 5];
          v15 = true;
          if ( v434 + 7 > v66 )
            goto LABEL_673;
          v520 = v434 + 7;
          v15 = true;
          v526 = &v431[v13];
          if ( v434 != v5[66] )
            goto LABEL_673;
          v488 = v66;
          v435 = v431;
          v15 = true;
          if ( memcmp(&v431[v13 + 6], __s2, v434) != 0 )
          {
            v12 = v431;
LABEL_672:
            v66 = v488;
            goto LABEL_673;
          }
          v66 = v488;
          v15 = true;
          v12 = v431;
          v57 = (uint8_t)v431[v13 + 6 + v434];
          if ( v57 > 0x14 )
            goto LABEL_673;
          v14 = v434;
          v15 = true;
          v16 = v57 + v520;
          if ( v57 + v520 > v488 )
            goto LABEL_673;
          v516 = &v435[v520 + v13];
          if ( __nb != 0 )
          {
            if ( __nb != 2 )
            {
              if ( __nb != 3 )
              {
                v15 = true;
                if ( v16 >= v488 )
                  goto LABEL_673;
                v82 = 1 << (v435[v16 + v13] >> 6);
                v83 = v82 + v16;
                if ( v82 + v16 > v488 )
                  goto LABEL_673;
                LODWORD(v550) = v435[v16 + v13] & 0x3F;
                HIDWORD(v550) = 0;
                if ( v82 >= 2 )
                {
                  v85 = v82 - 1;
                  v86 = &v458[v57 + v13 + v14];
                  do
                  {
                    v87 = (uint8_t)*v86++;
                    HIDWORD(v550) = v550 >> 24;
                    --v85;
                    LODWORD(v550) = v87 | ((_DWORD)v550 << 8);
                  }
                  while ( v85 != 0 );
                }
                v15 = true;
                v88 = v550 + v83;
                if ( HIDWORD(v88) != 0 || (unsigned int)v88 > v488 )
                  goto LABEL_673;
                v66 = v550 + v83;
LABEL_670:
                v15 = true;
                goto LABEL_673;
              }
              outl = 0;
              v15 = true;
              __na = v57;
              if ( v5[75] != 0 )
                goto LABEL_673;
              v15 = true;
              if ( v5[76] != 0 )
                goto LABEL_673;
              v15 = true;
              if ( v16 + 16 > v488 || v488 > 0x5DC )
                goto LABEL_673;
              v67 = v5[72];
              v503 = v13;
              in = v67;
              __memcpy_chk(v542, v460, v67, 1520);
              v68 = v488 - 16;
              v69 = v5[72] + 1;
              memcpy(&v542[v69 - 1], v526, v488 - 16);
              v15 = true;
              v70 = EVP_CIPHER_CTX_new();
              if ( v70 == NULL )
                goto LABEL_615;
              v71 = (const EVP_CIPHER *)EVP_aes_128_gcm();
              if ( EVP_EncryptInit_ex(v70, v71, NULL, NULL, NULL) == 1
                && EVP_CIPHER_CTX_ctrl(v70, 9, 12, NULL) == 1
                && EVP_EncryptInit_ex(v70, NULL, NULL, ogquic_initial_fixed_key, ogquic_initial_fixed_iv) == 1
                && EVP_EncryptUpdate(v70, NULL, &outl, &in, v69 + v68) == 1
                && EVP_EncryptFinal_ex(v70, out, &outl) == 1
                && EVP_CIPHER_CTX_ctrl(v70, 16, 16, out) == 1 )
              {
                v72 = crypto_verify16(out, v448);
                EVP_CIPHER_CTX_free(v70);
                v15 = true;
                if ( v72 != 0 )
                  goto LABEL_615;
                v5[77] = v68 - v16;
                v73 = v68 - v16;
                if ( v68 == v16 )
                  v73 = 1;
                v74 = malloc(v73);
                v15 = false;
                v5[76] = v74;
                if ( v74 == NULL )
                  goto LABEL_615;
                memcpy(v74, &v505[v13 + v16], v68 - v16);
                memcpy(v460, v516, __na);
                v5[72] = __na;
                v75 = (_DWORD *)v5[276];
                if ( v75 != NULL )
                {
                  do
                  {
                    if ( v75[6] != 0 )
                    {
                      v76 = (int)(v75 + 7);
                      v77 = 0;
                      do
                      {
                        ogquic_process_frame((unsigned int)v5, v456, v76);
                        v76 += 28;
                        ++v77;
                      }
                      while ( v77 < v75[6] );
                    }
                    if ( v75[5] != 0 )
                    {
                      v78 = v75[4];
                      v79 = *v528 < v78;
                      if ( v528[1] != 0 )
                        v79 = false;
                      if ( !v79 )
                        *(_QWORD *)v528 -= v78;
                    }
                    v75 = (_DWORD *)v75[175];
                  }
                  while ( v75 != NULL );
                  v80 = (_DWORD *)v5[276];
                  if ( v80 != NULL )
                  {
                    do
                    {
                      v81 = (_DWORD *)v80[175];
                      free(v80);
                      v80 = v81;
                    }
                    while ( v81 != NULL );
                  }
                }
                v5[276] = 0;
                v15 = ogquic_install_initial_keys((int)v5) != 0;
                v12 = v505;
LABEL_647:
                v13 = v503;
LABEL_648:
                v66 = v488;
                goto LABEL_673;
              }
              EVP_CIPHER_CTX_free(v70);
LABEL_111:
              v15 = true;
              v12 = v505;
              goto LABEL_647;
            }
            v17 = 1;
          }
          else
          {
            v48 = v57;
            v15 = true;
            if ( v16 >= v488 )
              goto LABEL_673;
            v49 = 1 << (v12[v16 + v13] >> 6);
            v50 = v49 + v16;
            if ( v49 + v16 > v488 )
              goto LABEL_673;
            LODWORD(v549) = v12[v16 + v13] & 0x3F;
            HIDWORD(v549) = 0;
            if ( v49 >= 2 )
            {
              v52 = v49 - 1;
              v53 = &v458[v13 + v57 + v14];
              do
              {
                v54 = (uint8_t)*v53++;
                HIDWORD(v549) = v549 >> 24;
                --v52;
                LODWORD(v549) = v54 | ((_DWORD)v549 << 8);
              }
              while ( v52 != 0 );
            }
            v15 = true;
            v55 = v549 + v50;
            if ( HIDWORD(v55) != 0 || (unsigned int)v55 > v488 )
              goto LABEL_673;
            v16 = v549 + v50;
            v17 = 0;
            v57 = v48;
          }
          v15 = true;
          if ( v16 >= v488 )
            goto LABEL_673;
          __n = v57;
          v58 = 1 << (v12[v16 + v13] >> 6);
          v59 = v58 + v16;
          if ( v58 + v16 > v488 )
            goto LABEL_673;
          v60 = v12[v16 + v13] & 0x3F;
          if ( v58 >= 2 )
          {
            v61 = v58 - 1;
            v62 = &v447[v16 + v13];
            do
            {
              v63 = (uint8_t)*v62++;
              HIDWORD(v60) = v60 >> 24;
              --v61;
              LODWORD(v60) = v63 | ((_DWORD)v60 << 8);
            }
            while ( v61 != 0 );
          }
          v15 = true;
          v64 = v60 + v59;
          if ( HIDWORD(v64) != 0 || (unsigned int)v64 > v488 )
            goto LABEL_673;
          v66 = v60 + v59;
        }
        v15 = true;
        v438 = &v5[236 * v17];
        v491 = v17;
        if ( v438[170] == 0 )
          goto LABEL_673;
        v15 = true;
        if ( v438[313] != 0 )
          goto LABEL_673;
        v15 = true;
        if ( v66 < v59 + 20 || v59 + 4 > 0x88 )
          goto LABEL_673;
        v521 = v438 + 170;
        v480 = v438 + 78;
        v439 = &v12[v59 + 4 + v13];
        v488 = v66;
        if ( v438[171] == 4867 )
        {
          v503 = v13;
          v18 = v59;
          crypto_chacha20_ietf(
            __dst,
            ogquic_zero5,
            5,
            v438 + 191,
            &v12[v13 + 8 + v59],
            *v439
          | ((uint8_t)v12[v13 + 5 + v59] << 8)
          | ((uint8_t)v12[v13 + 6 + v59] << 16)
          | ((uint8_t)v12[v13 + 7 + v59] << 24));
        }
        else
        {
          v18 = v59;
          v503 = v13;
          AES_encrypt(v439, out, (const AES_KEY *)(v438 + 201));
          memcpy(__dst, out, 5u);
        }
        v19 = 31;
        if ( v515 < 0 )
          v19 = 15;
        v20 = __dst[0] & v19 ^ *v526;
        v21 = (v20 & 3) + 1;
        v509 = 0;
        if ( v515 >= 0 )
          v509 = (v20 & 4) != 0;
        v454 = v18;
        v504 = v21 + v18;
        __memcpy_chk(v539, v526, v21 + v18, 136);
        v22 = &v539[v18];
        v539[0] = v20;
        v23 = 0;
        v497 = v503 + v18;
        v24 = 0;
        v25 = &v505[v503 + v18];
        v26 = v20 & 3;
        v27 = &__dst[1];
        v28 = v26 + 1;
        v459 = v26;
        do
        {
          v30 = *v25++;
          v29 = v30;
          v31 = *v27++;
          v24 = (v24 << 8) | HIBYTE(v23);
          --v28;
          *v22++ = v31 ^ v29;
          v23 = (uint8_t)(v31 ^ v29) | (v23 << 8);
        }
        while ( v28 != 0 );
        v32 = 8 * v21 - 32;
        v33 = 0;
        v34 = 1u >> (32 - 8 * v21);
        if ( v32 >= 0 )
          v34 = 1 << v32;
        v35 = 1 << (8 * v21);
        v36 = -v35;
        v501 = 0x40000000 - (v34 + (v35 != 0));
        v463 = v438;
        v37 = *(_QWORD *)(v438 + 265) + 1LL;
        if ( v438[264] == 0 )
          v37 = 0;
        HIDWORD(v556) = ((uint64_t)-__SPAIR64__(v34, v35) >> 32) & HIDWORD(v37) | v24;
        LODWORD(v556) = v23 | v37 & v36;
        v39 = v556 + __PAIR64__(v34 >> 1, (v35 >> 1) | ((v34 & 1) << 31));
        v40 = 0;
        if ( (v556 + __PAIR64__(v34 >> 1, (v35 >> 1) | ((v34 & 1) << 31))) >> 32 > HIDWORD(v37) )
          v33 = 1;
        if ( (unsigned int)v39 > (unsigned int)v37 )
          v40 = 1;
        if ( HIDWORD(v39) != HIDWORD(v37) )
          v40 = v33;
        v5 = a1;
        v452 = v438 + 264;
        v453 = v438 + 265;
        if ( v40 != 0 )
          goto LABEL_36;
        v41 = HIDWORD(v556) >= v501;
        if ( HIDWORD(v556) == v501 )
          v41 = (unsigned int)v556 >= v36;
        if ( v41 )
        {
LABEL_36:
          v43 = HIDWORD(v556) < v34;
          if ( HIDWORD(v556) == v34 )
            v43 = (unsigned int)v556 < v35;
          v44 = (v37 + __PAIR64__(v34 >> 1, (v35 >> 1) | ((v34 & 1) << 31))) >> 32;
          v337 = HIDWORD(v556) == v44;
          v45 = HIDWORD(v556) <= v44;
          if ( v337 )
            v45 = (unsigned int)v556 <= (unsigned int)v37 + ((v35 >> 1) | ((v34 & 1) << 31));
          v42 = v556 - __PAIR64__(v34, v35);
          if ( v45 || v43 )
            v42 = v556;
        }
        else
        {
          v42 = v556 + __PAIR64__(v34, v35);
        }
        v495 = v504 + v503;
        if ( v491 == 2 && v509 != *((_DWORD *)a1 + 786) )
        {
          v462 = HIDWORD(v42);
          v46 = v42;
          v15 = true;
          if ( ogquic_rotate_crypto((int)v535, (int)v521) == 0 )
            goto LABEL_615;
          v522 = v488 - v504;
          v47 = ogquic_decrypt_packet((int)v535, v42, SHIDWORD(v42), v539, v504, &v505[v504 + v503], v488 - v504);
          if ( v47 == 0 || (memset(__b, 0, sizeof(__b)), ogquic_rotate_crypto((int)__b, (int)v480) == 0) )
          {
            if ( v535[30] != NULL )
              EVP_CIPHER_CTX_free(v535[30]);
            crypto_wipe(v535, 368);
            goto LABEL_111;
          }
          v90 = *((EVP_CIPHER_CTX **)a1 + 672);
          if ( v90 != NULL )
            EVP_CIPHER_CTX_free(v90);
          crypto_wipe(v521, 368);
          v91 = *((EVP_CIPHER_CTX **)a1 + 580);
          if ( v91 != NULL )
            EVP_CIPHER_CTX_free(v91);
          crypto_wipe(v480, 368);
          memcpy(v521, v535, 0x170u);
          memcpy(v480, __b, 0x170u);
          *((_DWORD *)a1 + 786) = v509;
        }
        else
        {
          v46 = v42;
          v522 = v488 - v504;
          v462 = HIDWORD(v42);
          v47 = ogquic_decrypt_packet((int)v521, v42, SHIDWORD(v42), v539, v504, &v505[v504 + v503], v488 - v504);
        }
        v12 = v505;
        v15 = true;
        v13 = v503;
        v66 = v488;
        v92 = __n;
        if ( v47 == 0 )
          goto LABEL_673;
        v93 = v463[270];
        if ( v93 != 0 )
        {
          v94 = (unsigned int *)v463[269];
          for ( i = 0; i < v93; ++i )
          {
            v96 = v94[1];
            v337 = v96 == v462;
            v97 = v96 > v462;
            if ( v337 )
              v97 = *v94 > v46;
            if ( !v97 )
            {
              v15 = true;
              v98 = v94[3];
              v337 = v98 == v462;
              v99 = v98 > v462;
              if ( v337 )
                v99 = v94[2] > v46;
              if ( v99 )
                goto LABEL_673;
            }
            v94 += 4;
          }
        }
        v451 = v46;
        if ( v515 <= -1 && *((_DWORD *)a1 + 75) == 0 )
        {
          if ( __n != 0 )
          {
            memcpy(v460, v516, __n);
            v92 = __n;
          }
          v12 = v505;
          *((_DWORD *)a1 + 72) = v92;
          *((_DWORD *)a1 + 75) = 1;
        }
        *v441 = v490;
        v441[1] = HIDWORD(a4);
        v100 = v522 - 16;
        v502 = v522 - 16;
        v479 = 0;
        if ( v522 == 16 )
          goto LABEL_618;
        v101 = 0;
        v478 = (int)(v463 + 307);
        v496 = v463 + 305;
        v494 = (char **)(v463 + 302);
        v487 = v463 + 278;
        v486 = v463 + 277;
        v477 = (void **)(v463 + 276);
        v450 = v497 + v459;
        v493 = &v461[v497 + v459];
        v479 = 0;
        while ( 1 )
        {
          v102 = v12[v504 + v101 + v13];
          v103 = 1 << (v102 >> 6);
          v104 = v103 + v101;
          if ( v103 + v101 > v100 )
            goto LABEL_605;
          LODWORD(v560) = v102 & 0x3F;
          HIDWORD(v560) = 0;
          if ( v103 >= 2 )
          {
            v106 = v103 - 1;
            v107 = &v493[v101];
            do
            {
              v108 = (uint8_t)*v107++;
              HIDWORD(v560) = (HIDWORD(v560) << 8) | BYTE3(v560);
              --v106;
              LODWORD(v560) = v108 | ((_DWORD)v560 << 8);
            }
            while ( v106 != 0 );
          }
          v109 = HIDWORD(v560) != 0 || (unsigned int)v560 > 0x1D;
          if ( v109 || ((1 << v560) & 0x3000000D) == 0 )
            v479 = 1;
          if ( v491 != 2 )
          {
            v110 = HIDWORD(v560) != 0 || (unsigned int)v560 > 0x1C;
            if ( v110 || ((1 << v560) & 0x1000004F) == 0 )
              goto LABEL_605;
          }
          HIDWORD(v111) = HIDWORD(v560);
          if ( HIDWORD(v560) == 0 && (unsigned int)v560 <= 1 )
            goto LABEL_464;
          if ( (v560 - 2) >> 32 == 0 && (unsigned int)(v560 - 2) <= 1 )
          {
            v481 = HIDWORD(v560);
            v538 = 0;
            v510 = v560;
            v537 = 0;
            if ( v104 >= v502 )
              goto LABEL_605;
            v114 = 1 << (v505[v504 + v104 + v503] >> 6);
            v115 = v114 + v104;
            if ( v114 + v104 > v502 )
              goto LABEL_605;
            LODWORD(v551) = v505[v504 + v104 + v503] & 0x3F;
            HIDWORD(v551) = 0;
            if ( v114 < 2 )
            {
              v117 = v502;
            }
            else
            {
              v117 = v502;
              v118 = v114 - 1;
              v119 = &v493[v101 + v103];
              do
              {
                v120 = (uint8_t)*v119++;
                HIDWORD(v551) = v551 >> 24;
                --v118;
                LODWORD(v551) = v120 | ((_DWORD)v551 << 8);
              }
              while ( v118 != 0 );
            }
            if ( v115 >= v117 )
              goto LABEL_605;
            v130 = 1 << (v505[v504 + v115 + v503] >> 6);
            v131 = v130 + v115;
            if ( v130 + v115 > v502 )
              goto LABEL_605;
            v132 = v505[v504 + v115 + v503] & 0x3F;
            v133 = 0;
            if ( v130 >= 2 )
            {
              v134 = &v493[v101 + v114 + v103];
              v135 = v130 - 1;
              do
              {
                v136 = (uint8_t)*v134++;
                v133 = (v133 << 8) | HIBYTE(v132);
                --v135;
                v132 = v136 | (v132 << 8);
              }
              while ( v135 != 0 );
            }
            v482 = v133;
            v483 = v132;
            if ( v131 >= v502 )
              goto LABEL_605;
            v137 = v505[v504 + v131 + v503];
            v138 = 1 << (v137 >> 6);
            v139 = v131 + v138;
            if ( v139 > v502 )
              goto LABEL_605;
            HIDWORD(v557) = v137 & 0x3F;
            LODWORD(v557) = 0;
            if ( v138 >= 2 )
            {
              v141 = &v493[v101 + v130 + v114 + v103];
              v142 = v138 - 1;
              do
              {
                v143 = (uint8_t)*v141++;
                LODWORD(v557) = ((_DWORD)v557 << 8) | HIBYTE(HIDWORD(v557));
                --v142;
                HIDWORD(v557) = v143 | (HIDWORD(v557) << 8);
              }
              while ( v142 != 0 );
            }
            v513 = v557;
            if ( v139 >= v502 )
              goto LABEL_605;
            v144 = v505[v504 + v139 + v503];
            v145 = 1 << (v144 >> 6);
            v146 = v139 + v145;
            if ( v146 > v502 )
              goto LABEL_605;
            v147 = v144 & 0x3F;
            v148 = 0;
            if ( v145 >= 2 )
            {
              v149 = v145 - 1;
              v150 = &v493[v101 + v138 + v130 + v114 + v103];
              do
              {
                v151 = (uint8_t)*v150++;
                v148 = (v148 << 8) | HIBYTE(v147);
                --v149;
                v147 = v151 | (v147 << 8);
              }
              while ( v149 != 0 );
            }
            v152 = v148 > HIDWORD(v551);
            if ( v148 == HIDWORD(v551) )
              v152 = v147 > (unsigned int)v551;
            if ( v152 )
              goto LABEL_605;
            v517 = (v551 - __PAIR64__(v148, v147)) >> 32;
            v523 = v551 - v147;
            ogquic_range_add((void **)&v537, v551 - v147, v517, v551 + 1, (uint64_t)(v551 + 1) >> 32);
            if ( v513 != 0 )
            {
              v154 = v505;
              v155 = v503;
              v156 = v502;
              v172 = 0;
              while ( v146 < v156 )
              {
                v173 = 1 << (v154[v504 + v146 + v155] >> 6);
                v174 = v173 + v146;
                if ( v173 + v146 > v156 )
                  break;
                v175 = v154[v504 + v146 + v155] & 0x3F;
                if ( v173 >= 2 )
                {
                  v176 = &v493[v146];
                  v177 = v173 - 1;
                  do
                  {
                    v178 = (uint8_t)*v176++;
                    HIDWORD(v175) = v175 >> 24;
                    --v177;
                    LODWORD(v175) = v178 | ((_DWORD)v175 << 8);
                  }
                  while ( v177 != 0 );
                }
                if ( v174 >= v156 )
                  break;
                v179 = 1 << (v154[v504 + v174 + v155] >> 6);
                v498 = v174 + v179;
                if ( v174 + v179 > v156 )
                  break;
                v180 = v154[v504 + v174 + v155] & 0x3F;
                v181 = 0;
                if ( v179 >= 2 )
                {
                  v182 = v179 - 1;
                  v183 = &v493[v173 + v146];
                  do
                  {
                    v184 = (uint8_t)*v183++;
                    v181 = (v181 << 8) | HIBYTE(v180);
                    --v182;
                    v180 = v184 | (v180 << 8);
                  }
                  while ( v182 != 0 );
                }
                v185 = v517 >= (uint64_t)(v175 + 2) >> 32;
                if ( v517 == (uint64_t)(v175 + 2) >> 32 )
                  v185 = v523 >= (int)v175 + 2;
                if ( !v185 )
                  break;
                v186 = __PAIR64__(v517, v523) - v175;
                v187 = __PAIR64__(v517, v523) - v175 - 2;
                v188 = v180 <= v523 - (unsigned int)v175 - 2;
                if ( v181 != (v186 - 2) >> 32 )
                  v188 = v181 <= (v186 - 2) >> 32;
                if ( !v188 )
                  goto LABEL_583;
                v517 = (v187 - __PAIR64__(v181, v180)) >> 32;
                v523 = v187 - v180;
                v189 = v156;
                ogquic_range_add((void **)&v537, v187 - v180, v517, v186 - 1, (v186 - 1) >> 32);
                ++v172;
                v156 = v189;
                v190 = HIDWORD(v172) < (unsigned int)v557;
                if ( HIDWORD(v172) == (_DWORD)v557 )
                  v190 = (unsigned int)v172 < HIDWORD(v513);
                v154 = v505;
                v337 = !v190;
                v153 = v498;
                v155 = v503;
                v146 = v498;
                if ( v337 )
                  goto LABEL_238;
              }
LABEL_582:
              v503 = v155;
LABEL_583:
              free((void *)v537);
              v538 = 0;
              v537 = 0;
              goto LABEL_605;
            }
            v153 = v146;
            v154 = v505;
            v155 = v503;
            v156 = v502;
LABEL_238:
            if ( (v510 ^ 3 | v481) != 0 )
            {
              v193 = v153;
            }
            else
            {
              if ( v153 >= v156 )
                goto LABEL_582;
              v191 = (1 << (v154[v495 + v153] >> 6)) + v153;
              v192 = v191 >= v156;
              if ( v191 < v156 )
              {
                v191 += 1 << (v154[v495 + v191] >> 6);
                v192 = v191 >= v156;
              }
              if ( v192 )
                goto LABEL_582;
              v193 = (1 << (v154[v495 + v191] >> 6)) + v191;
              if ( v193 > v156 )
                goto LABEL_582;
            }
            v263 = HIDWORD(v537);
            v264 = *(_QWORD *)(v537 + 16 * HIDWORD(v537) - 8) - 1LL;
            v514 = __PAIR64__(v264, HIDWORD(v264));
            v265 = v463[263];
            v266 = (unsigned int)v264 >= v463[262];
            v337 = HIDWORD(v264) == v265;
            v267 = HIDWORD(v264) >= v265;
            if ( v337 )
              v267 = v266;
            if ( v267 )
              goto LABEL_583;
            v519 = 0;
            v268 = *v477;
            v269 = 0;
            v270 = v463 + 276;
            v500 = v193;
            v512 = 0;
            if ( *v477 != NULL )
            {
              while ( 1 )
              {
                v271 = v268;
                v337 = v263 == 0;
                v272 = v263;
                v263 = 0;
                if ( !v337 )
                  break;
LABEL_365:
                v268 = (_DWORD *)v271[175];
                v270 = v271 + 175;
                if ( v268 == NULL )
                  goto LABEL_419;
              }
              while ( 1 )
              {
                v273 = (_DWORD *)v537;
                v274 = 0;
                HIDWORD(v555) = *v271;
                LODWORD(v555) = v271[1];
                while ( 1 )
                {
                  v276 = v273[1];
                  v337 = v276 == (_DWORD)v555;
                  v277 = v276 > (unsigned int)v555;
                  if ( v337 )
                    v277 = *v273 > HIDWORD(v555);
                  if ( !v277 )
                  {
                    v278 = v273[3];
                    v337 = v278 == (_DWORD)v555;
                    v279 = v278 > (unsigned int)v555;
                    if ( v337 )
                      v279 = v273[2] > HIDWORD(v555);
                    if ( v279 )
                      break;
                  }
                  ++v274;
                  v273 += 4;
                  if ( v274 >= v272 )
                  {
                    v263 = v272;
                    goto LABEL_365;
                  }
                }
                *v270 = v271[175];
                if ( v514 == v555 )
                {
                  v519 = *((_QWORD *)v271 + 1);
                  v512 = v271[5];
                }
                for ( j = 0; j < v271[6]; ++j )
                {
                  v281 = (char *)&v271[7 * j];
                  v282 = (uint8_t)v281[28];
                  switch ( v282 )
                  {
                    case 5:
                      v546 = *((_QWORD *)v281 + 4);
                      v286 = (_DWORD **)v532;
                      while ( 1 )
                      {
                        v284 = *v286;
                        if ( *v286 == NULL )
                          break;
                        v286 = (_DWORD **)(v284 + 41);
                        if ( *(_QWORD *)v284 == v546 )
                        {
                          if ( v284[36] == 3 )
                          {
                            v284[36] = 0;
                            v284[17] = 1;
                            v284[15] = 1;
                            OGQUICBufferFree(v284 + 2);
LABEL_345:
                            ogquic_release_stream((int)a1, v284);
                          }
                          goto LABEL_348;
                        }
                      }
                      break;
                    case 2:
                      v283 = (_DWORD **)v532;
                      while ( 1 )
                      {
                        v284 = *v283;
                        if ( *v283 == NULL )
                          break;
                        v283 = (_DWORD **)(v284 + 41);
                        if ( *(_QWORD *)v284 == *((_QWORD *)v281 + 4) )
                        {
                          ogquic_consume_ranges(
                            (int)(v284 + 2),
                            *((_DWORD *)v281 + 10),
                            *((_DWORD *)v281 + 11),
                            *((_DWORD *)v281 + 12),
                            *((_DWORD *)v281 + 13),
                            (uint8_t)v281[29]);
                          goto LABEL_345;
                        }
                      }
                      break;
                    case 1:
                      ogquic_consume_ranges(
                        (int)(v463 + 285),
                        *((_DWORD *)v281 + 10),
                        *((_DWORD *)v281 + 11),
                        *((_DWORD *)v281 + 12),
                        *((_DWORD *)v281 + 13),
                        0);
                      break;
                    default:
                      break;
                  }
LABEL_348:
                  ;
                }
                if ( v271[5] != 0 )
                {
                  v287 = v271[4];
                  v288 = *v528 < v287;
                  if ( v528[1] != 0 )
                    v288 = false;
                  v289 = *(_QWORD *)v528 - v287;
                  if ( v288 )
                    v289 = 0;
                  *(_QWORD *)v528 = v289;
                  v290 = v271[3];
                  v291 = v506[1];
                  v337 = v290 == v291;
                  v292 = v290 <= v291;
                  if ( v337 )
                    v292 = v271[2] <= *v506;
                  if ( !v292 )
                  {
                    v561 = *(_QWORD *)v507;
                    v294 = v508[1];
                    v337 = v507[1] == v294;
                    v295 = v507[1] >= v294;
                    if ( v337 )
                      v295 = *v507 >= *v508;
                    if ( v295 )
                      v296 = (unsigned int)(1200 * v271[4]) / v561 + v561;
                    else
                      v296 = __PAIR64__(HIDWORD(v561), v271[4]) + (unsigned int)v561;
                    *(_QWORD *)v507 = v296;
                  }
                }
                free(v271);
                v271 = (_DWORD *)*v270;
                v269 = 1;
                if ( *v270 == 0 )
                  break;
                v263 = 0;
                v269 = 1;
                v272 = HIDWORD(v537);
                if ( HIDWORD(v537) == 0 )
                  goto LABEL_365;
              }
            }
LABEL_419:
            free((void *)v537);
            v538 = 0;
            v537 = 0;
            if ( *v486 == 0 )
              goto LABEL_423;
            v329 = v463[279];
            v337 = (_DWORD)v514 == v329;
            v330 = (unsigned int)v514 <= v329;
            if ( v337 )
              v330 = HIDWORD(v514) <= *v487;
            if ( !v330 )
            {
LABEL_423:
              *v486 = 1;
              *v487 = HIDWORD(v514);
              v463[279] = v514;
            }
            if ( v512 != 0 )
            {
              v331 = HIDWORD(v519) > HIDWORD(a4);
              if ( HIDWORD(v519) == HIDWORD(a4) )
                v331 = (unsigned int)v519 > v490;
              if ( !v331 )
              {
                if ( v491 == 2 )
                {
                  HIDWORD(v332) = (v482 << *v464) | (v483 >> (32 - *v464));
                  v333 = *v464 - 32;
                  if ( v333 >= 0 )
                    HIDWORD(v332) = v483 << v333;
                  LODWORD(v332) = v483 << *v464;
                  v334 = v332 / 0x3E8;
                }
                else
                {
                  v334 = 0;
                }
                v351 = __PAIR64__(HIDWORD(a4), v490) - v519;
                *v465 = __PAIR64__(HIDWORD(a4), v490) - v519;
                if ( *((_DWORD *)a1 + 797) != 0 )
                {
                  v563 = *(_QWORD *)v492;
                  v378 = v492[1] <= HIDWORD(v351);
                  if ( v492[1] == HIDWORD(v351) )
                    v378 = *v492 <= (unsigned int)v351;
                  if ( !v378 )
                  {
                    *(_QWORD *)v492 = v351;
                    v563 = __PAIR64__(HIDWORD(a4), v490) - v519;
                  }
                  v379 = v466[1];
                  v525 = v484[1];
                  v380 = *v484;
                  v381 = v379 < HIDWORD(v334);
                  if ( v379 == HIDWORD(v334) )
                    v381 = *v466 < (unsigned int)v334;
                  if ( v381 )
                    v334 = *(_QWORD *)v466;
                  v383 = v334 + v563;
                  v382 = (v334 + v563) >> 32;
                  v384 = (unsigned int)v383 > (unsigned int)v351;
                  if ( v382 != HIDWORD(v351) )
                    v384 = v382 > HIDWORD(v351);
                  v385 = v351 - v334;
                  if ( v384 )
                    v385 = v351;
                  v386 = v525 > HIDWORD(v385);
                  if ( v525 == HIDWORD(v385) )
                    v386 = v380 > (unsigned int)v385;
                  v387 = __PAIR64__(v525, v380) - v385;
                  if ( !v386 )
                    v387 = v385 - __PAIR64__(v525, v380);
                  *v485 = (v387 + 3 * *v485) >> 2;
                  *(_QWORD *)v484 = (7 * __PAIR64__(v525, v380) + v385) >> 3;
                }
                else
                {
                  *((_DWORD *)a1 + 797) = 1;
                  *(_QWORD *)v492 = v351;
                  *(_QWORD *)v484 = v351;
                  *v485 = v351 >> 1;
                }
              }
            }
            if ( v269 != 0 )
            {
              *((_DWORD *)a1 + 798) = 0;
              ogquic_process_ack((int)a1, v480, v490, HIDWORD(a4));
            }
            v101 = v500;
            goto LABEL_580;
          }
          if ( (v560 - 4) >> 32 == 0 && (unsigned int)(v560 - 4) <= 3 )
          {
            switch ( (int)v560 )
            {
              case 4:
                if ( v104 >= v502 )
                  goto LABEL_605;
                v157 = 1 << (v505[v504 + v104 + v503] >> 6);
                v158 = v157 + v104;
                if ( v157 + v104 > v502 )
                  goto LABEL_605;
                LODWORD(v552) = v505[v504 + v104 + v503] & 0x3F;
                HIDWORD(v552) = 0;
                if ( v157 < 2 )
                {
                  v160 = v502;
                }
                else
                {
                  v160 = v502;
                  v161 = &v493[v101 + v103];
                  v162 = v157 - 1;
                  do
                  {
                    v163 = (uint8_t)*v161++;
                    HIDWORD(v552) = v552 >> 24;
                    --v162;
                    LODWORD(v552) = v163 | ((_DWORD)v552 << 8);
                  }
                  while ( v162 != 0 );
                }
                v229 = v160;
                if ( v158 >= v160 )
                  goto LABEL_605;
                v230 = 1 << (v505[v504 + v158 + v503] >> 6);
                v231 = v230 + v158;
                if ( v230 + v158 > v160 )
                  goto LABEL_605;
                v232 = v505[v504 + v158 + v503] & 0x3F;
                v233 = 0;
                if ( v230 >= 2 )
                {
                  v234 = v230 - 1;
                  v235 = &v493[v101 + v157 + v103];
                  do
                  {
                    v236 = (uint8_t)*v235++;
                    v233 = (v233 << 8) | HIBYTE(v232);
                    --v234;
                    v232 = v236 | (v232 << 8);
                  }
                  while ( v234 != 0 );
                }
                if ( v231 >= v229 )
                  goto LABEL_605;
                v101 = (1 << (v505[v495 + v231] >> 6)) + v231;
                v237 = v532;
                if ( v101 > v502 )
                  goto LABEL_605;
                while ( 2 )
                {
                  v307 = *v237;
                  if ( *v237 != 0 )
                  {
                    if ( *(_QWORD *)v307 != v552 )
                    {
                      v237 = (int *)(v307 + 164);
                      continue;
                    }
                    if ( *(_DWORD *)(v307 + 140) == 0 )
                    {
                      *(_DWORD *)(v307 + 140) = 1;
                      *(_DWORD *)(v307 + 152) = v232;
                      *(_DWORD *)(v307 + 156) = v233;
                      OGQUICBufferFree((void *)(v307 + 84));
                      free(*(void **)(v307 + 104));
                      *(_DWORD *)(v307 + 112) = 0;
                      *(_DWORD *)(v307 + 108) = 0;
                      *(_DWORD *)(v307 + 104) = 0;
                    }
                  }
                  break;
                }
                goto LABEL_580;
              case 5:
                if ( v104 >= v502 )
                  goto LABEL_605;
                v194 = 1 << (v505[v504 + v104 + v503] >> 6);
                v195 = v194 + v104;
                if ( v194 + v104 > v502 )
                  goto LABEL_605;
                LODWORD(v554) = v505[v504 + v104 + v503] & 0x3F;
                HIDWORD(v554) = 0;
                if ( v194 < 2 )
                {
                  v197 = v502;
                }
                else
                {
                  v197 = v502;
                  v198 = &v493[v101 + v103];
                  v199 = v194 - 1;
                  do
                  {
                    v200 = (uint8_t)*v198++;
                    HIDWORD(v554) = v554 >> 24;
                    --v199;
                    LODWORD(v554) = v200 | ((_DWORD)v554 << 8);
                  }
                  while ( v199 != 0 );
                }
                if ( v195 >= v197 )
                  goto LABEL_605;
                v297 = 1 << (v505[v504 + v195 + v503] >> 6);
                v298 = v297 + v195;
                if ( v297 + v195 > v502 )
                  goto LABEL_605;
                v299 = v505[v504 + v195 + v503] & 0x3F;
                v300 = 0;
                if ( v297 >= 2 )
                {
                  v301 = &v493[v101 + v194 + v103];
                  v302 = v297 - 1;
                  do
                  {
                    v303 = (uint8_t)*v301++;
                    v300 = (v300 << 8) | HIBYTE(v299);
                    --v302;
                    v299 = v303 | (v299 << 8);
                  }
                  while ( v302 != 0 );
                }
                v304 = v532;
                while ( 2 )
                {
                  v335 = *v304;
                  if ( v335 != 0 )
                  {
                    if ( *(_QWORD *)v335 != v554 )
                    {
                      v304 = (int *)(v335 + 164);
                      continue;
                    }
                    if ( *(_DWORD *)(v335 + 144) != 0 )
                    {
                      v101 = v298;
                    }
                    else
                    {
                      v336 = *(_DWORD *)(v335 + 60);
                      v337 = v336 == 0;
                      if ( v336 != 0 )
                        v337 = *(_DWORD *)(v335 + 68) == 0;
                      v101 = v298;
                      if ( v337 )
                      {
                        *(_DWORD *)(v335 + 144) = 1;
                        *(_DWORD *)(v335 + 152) = v299;
                        *(_DWORD *)(v335 + 156) = v300;
                      }
                    }
                  }
                  else
                  {
                    v101 = v298;
                  }
                  break;
                }
                goto LABEL_580;
              case 6:
                if ( v104 >= v502 )
                  goto LABEL_605;
                v201 = 1 << (v505[v504 + v104 + v503] >> 6);
                v202 = v201 + v104;
                if ( v201 + v104 > v502 )
                  goto LABEL_605;
                v203 = v505[v504 + v104 + v503] & 0x3F;
                v204 = 0;
                if ( v201 >= 2 )
                {
                  v205 = &v493[v101 + v103];
                  v206 = v201 - 1;
                  do
                  {
                    v207 = (uint8_t)*v205++;
                    v204 = __SPAIR64__(v204, v203) >> 24;
                    --v206;
                    v203 = v207 | (v203 << 8);
                  }
                  while ( v206 != 0 );
                }
                if ( v202 >= v502 )
                  goto LABEL_605;
                v208 = 1 << (v505[v504 + v202 + v503] >> 6);
                v209 = v208 + v202;
                if ( v208 + v202 > v502 )
                  goto LABEL_605;
                LODWORD(v558) = v505[v504 + v202 + v503] & 0x3F;
                HIDWORD(v558) = 0;
                if ( v208 >= 2 )
                {
                  v211 = v208 - 1;
                  v212 = &v493[v101 + v201 + v103];
                  do
                  {
                    v213 = (uint8_t)*v212++;
                    HIDWORD(v558) = (HIDWORD(v558) << 8) | BYTE3(v558);
                    --v211;
                    LODWORD(v558) = v213 | ((_DWORD)v558 << 8);
                  }
                  while ( v211 != 0 );
                }
                v214 = (v558 + v209) >> 32;
                v337 = v214 == 0;
                v215 = v214 != 0;
                if ( v337 )
                  v215 = (unsigned int)v558 + v209 > v502;
                if ( v215 || ogquic_receive_stream(v494, v203, v204, &v505[v495 + v209], v558) == 0 )
                  goto LABEL_605;
                v5 = a1;
                v499 = v558 + v209;
                break;
              case 7:
                if ( v104 >= v502 )
                  goto LABEL_605;
                v222 = 1 << (v505[v504 + v104 + v503] >> 6);
                v223 = v222 + v104;
                if ( v222 + v104 > v502 )
                  goto LABEL_605;
                LODWORD(v544) = v505[v504 + v104 + v503] & 0x3F;
                HIDWORD(v544) = 0;
                if ( v222 < 2 )
                {
                  v227 = v502;
                }
                else
                {
                  v225 = v222 - 1;
                  v226 = &v493[v101 + v103];
                  v227 = v502;
                  do
                  {
                    v228 = (uint8_t)*v226++;
                    HIDWORD(v544) = (HIDWORD(v544) << 8) | BYTE3(v544);
                    --v225;
                    LODWORD(v544) = v228 | ((_DWORD)v544 << 8);
                  }
                  while ( v225 != 0 );
                }
                v305 = (v544 + v223) >> 32;
                v337 = v305 == 0;
                v306 = v305 != 0;
                if ( v337 )
                  v306 = (unsigned int)v544 + v223 > v227;
                if ( v306 )
                  goto LABEL_605;
                v101 = v544 + v223;
                goto LABEL_580;
              default:
                abort();
            }
            while ( 1 )
            {
              v216 = 0;
              if ( v463[308] != 0 )
              {
                v217 = v463[306];
                v218 = *(_DWORD *)(*(_DWORD *)v478 + 4);
                v337 = v218 == v217;
                v219 = v218 > v217;
                if ( v337 )
                  v219 = **(_DWORD **)v478 > *v496;
                if ( !v219 )
                  v216 = *(_DWORD *)(*(_DWORD *)v478 + 8) - *v496;
              }
              if ( v216 > 0x1000 )
                v216 = 4096;
              if ( v216 == 0 )
                break;
              __memcpy_chk(v543, *v494, v216, 4096);
              OGQUICBufferConsume(v494, v216);
              v220 = *(_QWORD *)v496;
              *v496 += v216;
              v221 = v220 + v216;
              v463[306] = HIDWORD(v221);
              ogquic_range_remove(v478, 0, 0, v221, HIDWORD(v221));
              if ( OGQUICTLSReceive(*((void **)a1 + 18), v491, v543, v216) == 0 )
              {
                v402 = OGQUICTLSError(*((void **)a1 + 18));
                if ( v402 == NULL )
                  v402 = "handshake failed";
                __snprintf_chk(v457, 0xA0u, 0, 0xFFFFFFFF, "TLS: %s", v402);
                v15 = true;
                if ( *((_DWORD *)a1 + 19) != 2 )
                {
                  *((_DWORD *)a1 + 19) = 2;
                  *((_DWORD *)a1 + 20) = v457;
                  goto LABEL_617;
                }
LABEL_615:
                v12 = v505;
                goto LABEL_647;
              }
            }
            ogquic_process_tls((int *)a1);
            v101 = v499;
            if ( *((_DWORD *)a1 + 19) == 2 )
              goto LABEL_617;
            goto LABEL_580;
          }
          if ( (v560 - 8) >> 32 == 0 && (unsigned int)(v560 - 8) <= 7 )
          {
            v511 = v560;
            if ( v104 >= v502 )
              goto LABEL_605;
            v123 = 1 << (v505[v504 + v104 + v503] >> 6);
            v124 = v123 + v104;
            if ( v123 + v104 > v502 )
              goto LABEL_605;
            LODWORD(v559) = v505[v504 + v104 + v503] & 0x3F;
            HIDWORD(v559) = 0;
            if ( v123 < 2 )
            {
              v126 = v502;
            }
            else
            {
              v126 = v502;
              v127 = &v493[v101 + v103];
              v128 = v123 - 1;
              do
              {
                v129 = (uint8_t)*v127++;
                HIDWORD(v559) = (HIDWORD(v559) << 8) | BYTE3(v559);
                --v128;
                LODWORD(v559) = v129 | ((_DWORD)v559 << 8);
              }
              while ( v128 != 0 );
            }
            if ( (v560 & 4) != 0 )
            {
              if ( v124 >= v126 )
                goto LABEL_605;
              v255 = v505[v504 + v124 + v503];
              v256 = 1 << (v255 >> 6);
              v124 += v256;
              if ( v124 > v126 )
                goto LABEL_605;
              v257 = v101;
              LODWORD(v562) = v255 & 0x3F;
              v171 = 0;
              if ( v256 >= 2 )
              {
                v258 = &v493[v257 + v123 + v103];
                v259 = v256 - 1;
                do
                {
                  v260 = (uint8_t)*v258++;
                  v171 = (v171 << 8) | BYTE3(v562);
                  --v259;
                  LODWORD(v562) = v260 | ((_DWORD)v562 << 8);
                }
                while ( v259 != 0 );
              }
            }
            else
            {
              LODWORD(v562) = 0;
              v171 = 0;
            }
            HIDWORD(v562) = v171;
            if ( (v511 & 2) != 0 )
            {
              if ( v124 >= v126 )
                goto LABEL_605;
              v321 = 1 << (v505[v504 + v124 + v503] >> 6);
              v524 = v321 + v124;
              if ( v321 + v124 > v126 )
                goto LABEL_605;
              v261 = v505[v504 + v124 + v503] & 0x3F;
              v262 = 0;
              if ( v321 >= 2 )
              {
                v322 = &v493[v124];
                v323 = v321 - 1;
                do
                {
                  v324 = (uint8_t)*v322++;
                  v262 = (v262 << 8) | HIBYTE(v261);
                  --v323;
                  v261 = v324 | (v261 << 8);
                }
                while ( v323 != 0 );
              }
              v325 = __PAIR64__(v262, v524) + v261;
              v326 = (unsigned int)v325 > v126;
              v337 = HIDWORD(v325) == 0;
              v327 = HIDWORD(v325) != 0;
              if ( v337 )
                v327 = v326;
              if ( v327 )
                goto LABEL_605;
            }
            else
            {
              v261 = v126 - v124;
              v262 = 0;
              v524 = v124;
            }
            v328 = v532;
            if ( (v559 & 2) == 0 || (v328 = v532, (v559 & 1) == 1) )
            {
              while ( 1 )
              {
                v350 = (_DWORD *)*v328;
                if ( *v328 == 0 )
                  break;
                if ( *(_QWORD *)v350 == v559 )
                  goto LABEL_500;
                v328 = v350 + 41;
              }
              if ( (v559 & 1) != 0 )
              {
                v361 = calloc(1u, 0xA8u);
                v350 = v361;
                if ( v361 == NULL )
                  goto LABEL_605;
                *(_QWORD *)v361 = v559;
                v361[33] = 0;
                v361[32] = 0x200000;
                v361[20] = 0;
                v361[19] = 0;
                v361[40] = !(v559 & 1);
                v361[41] = *v532;
                *v532 = v361;
LABEL_500:
                if ( v350[35] == 0 )
                {
                  v362 = v350[33];
                  v363 = (__PAIR64__(v262, v261) + v562) >> 32;
                  v364 = v261 + v562;
                  v337 = v363 == v362;
                  v365 = v363 > v362;
                  if ( v337 )
                    v365 = v261 + (unsigned int)v562 > v350[32];
                  if ( v365 )
                    goto LABEL_605;
                  if ( v350[31] != 0 )
                  {
                    v366 = v350[30];
                    v337 = v363 == v366;
                    v367 = v363 > v366;
                    if ( v337 )
                      v367 = v364 > v350[29];
                    if ( v367 )
                      goto LABEL_605;
                  }
                  v368 = v350[24];
                  v369 = v350[25];
                  v547 = __PAIR64__(v369, v350[22]) + v368;
                  v371 = v363 <= HIDWORD(v547);
                  if ( v363 == HIDWORD(v547) )
                    v371 = v364 <= (unsigned int)v547;
                  if ( !v371 )
                  {
                    v372 = v364 <= v368;
                    v373 = v363 <= v369;
                    if ( v363 == v369 )
                      v373 = v372;
                    if ( !v373 )
                    {
                      v374 = HIDWORD(v547) > HIDWORD(v562);
                      if ( HIDWORD(v547) == HIDWORD(v562) )
                        v374 = (unsigned int)v547 > (unsigned int)v562;
                      if ( !v374 )
                        v547 = v562;
                      v548 = __PAIR64__(v363, v364) - v547 + *v467;
                      *v467 = v548;
                      v375 = v468[1];
                      v376 = (unsigned int)v548 > *v468;
                      if ( HIDWORD(v548) != v375 )
                        v376 = HIDWORD(v548) > v375;
                      if ( v376 )
                        goto LABEL_605;
                    }
                  }
                  if ( ogquic_receive_stream((char **)v350 + 21, v562, HIDWORD(v562), &v505[v495 + v524], v261) == 0 )
                    goto LABEL_605;
                  if ( (v511 & 1) != 0 )
                  {
                    v350[29] = v364;
                    v350[30] = v363;
                    v350[31] = 1;
                  }
                }
              }
              v101 = v261 + v524;
              goto LABEL_580;
            }
LABEL_605:
            v5 = a1;
            v15 = false;
            if ( *((_DWORD *)a1 + 19) == 2 )
              goto LABEL_615;
            memcpy(v444, "protocol violation", 0x12u);
            *((_BYTE *)a1 + 3418) = 0;
            *v445 = 10;
            v445[1] = 0;
            *((_DWORD *)a1 + 844) = 1;
            *((_DWORD *)a1 + 19) = 2;
            if ( *((_DWORD *)a1 + 20) == 0 )
              *((_DWORD *)a1 + 20) = "connection closed";
            v15 = false;
            v12 = v505;
            *((_DWORD *)a1 + 20) = "server violated the QUIC protocol";
            goto LABEL_647;
          }
          if ( ((unsigned int)v560 ^ 0x11 | HIDWORD(v560)) == 0 )
          {
            if ( v104 >= v502 )
              goto LABEL_605;
            v164 = 1 << (v505[v504 + v104 + v503] >> 6);
            v165 = v164 + v104;
            if ( v164 + v104 > v502 )
              goto LABEL_605;
            LODWORD(v553) = v505[v504 + v104 + v503] & 0x3F;
            HIDWORD(v553) = 0;
            if ( v164 < 2 )
            {
              v167 = v502;
            }
            else
            {
              v167 = v502;
              v168 = &v493[v101 + v103];
              v169 = v164 - 1;
              do
              {
                v170 = (uint8_t)*v168++;
                HIDWORD(v553) = v553 >> 24;
                --v169;
                LODWORD(v553) = v170 | ((_DWORD)v553 << 8);
              }
              while ( v169 != 0 );
            }
            if ( v165 >= v167 )
              goto LABEL_605;
            v247 = 1 << (v505[v504 + v165 + v503] >> 6);
            v248 = v247 + v165;
            if ( v247 + v165 > v502 )
              goto LABEL_605;
            v249 = v505[v504 + v165 + v503] & 0x3F;
            v250 = 0;
            if ( v247 >= 2 )
            {
              v251 = &v493[v101 + v164 + v103];
              v252 = v247 - 1;
              do
              {
                v253 = (uint8_t)*v251++;
                v250 = (v250 << 8) | HIBYTE(v249);
                --v252;
                v249 = v253 | (v249 << 8);
              }
              while ( v252 != 0 );
            }
            for ( k = v532; ; k = (int *)(v318 + 164) )
            {
              v318 = *k;
              if ( v318 == 0 )
              {
                v101 = v248;
                goto LABEL_580;
              }
              if ( *(_QWORD *)v318 == v553 )
                break;
            }
            v319 = *(_DWORD *)(v318 + 80);
            v337 = v250 == v319;
            v320 = v250 <= v319;
            if ( v337 )
              v320 = v249 <= *(_DWORD *)(v318 + 76);
            if ( v320 )
            {
              v101 = v248;
            }
            else
            {
              *(_DWORD *)(v318 + 76) = v249;
              v101 = v248;
              *(_DWORD *)(v318 + 80) = v250;
            }
            goto LABEL_580;
          }
          if ( ((unsigned int)v560 ^ 0x10 | HIDWORD(v560)) == 0 )
          {
            if ( v104 >= v502 )
              goto LABEL_605;
            v238 = 1 << (v505[v504 + v104 + v503] >> 6);
            v239 = v238 + v104;
            if ( v238 + v104 > v502 )
              goto LABEL_605;
            v240 = v505[v504 + v104 + v503] & 0x3F;
            v241 = 0;
            if ( v238 >= 2 )
            {
              v242 = v238 - 1;
              v243 = &v493[v101 + v103];
              do
              {
                v244 = (uint8_t)*v243++;
                v241 = (v241 << 8) | HIBYTE(v240);
                --v242;
                v240 = v244 | (v240 << 8);
              }
              while ( v242 != 0 );
            }
            v245 = v476[1];
            v337 = v241 == v245;
            v246 = v241 <= v245;
            if ( v337 )
              v246 = v240 <= *v476;
            if ( !v246 )
            {
              *v476 = v240;
              v476[1] = v241;
            }
            v101 = v239;
            goto LABEL_580;
          }
          if ( (v560 - 18) >> 32 == 0 && (unsigned int)(v560 - 18) <= 1 )
          {
            LODWORD(v111) = v560;
            if ( v104 >= v502 )
              goto LABEL_605;
            v309 = 1 << (v505[v504 + v104 + v503] >> 6);
            v310 = v309 + v104;
            if ( v309 + v104 > v502 )
              goto LABEL_605;
            v311 = v505[v504 + v104 + v503] & 0x3F;
            if ( v309 >= 2 )
            {
              v312 = v309 - 1;
              v313 = &v493[v101 + v103];
              do
              {
                v314 = (uint8_t)*v313++;
                HIDWORD(v311) = v311 >> 24;
                --v312;
                LODWORD(v311) = v314 | ((_DWORD)v311 << 8);
              }
              while ( v312 != 0 );
            }
            if ( v111 != 19 )
            {
              if ( v111 != 18 )
              {
                v101 = v310;
                goto LABEL_580;
              }
              v315 = v469;
              v348 = *((_DWORD *)v469 + 1);
              v337 = HIDWORD(v311) == v348;
              v349 = HIDWORD(v311) <= v348;
              if ( v337 )
                v349 = (unsigned int)v311 <= *(_DWORD *)v469;
              if ( v349 )
              {
                v101 = v310;
                goto LABEL_580;
              }
LABEL_469:
              *v315 = v311;
              v101 = v310;
              goto LABEL_580;
            }
            v315 = v470;
            v316 = *((_DWORD *)v470 + 1);
            v337 = HIDWORD(v311) == v316;
            v317 = HIDWORD(v311) <= v316;
            if ( v337 )
              v317 = (unsigned int)v311 <= *(_DWORD *)v470;
            if ( !v317 )
              goto LABEL_469;
            v101 = v310;
            goto LABEL_580;
          }
          v338 = v560 - 20;
          if ( (v560 - 20) >> 32 == 0 && (unsigned int)(v560 - 20) <= 7 )
          {
            switch ( (int)v560 )
            {
              case 20:
              case 22:
              case 23:
              case 25:
                if ( v104 >= v502 )
                  goto LABEL_605;
                v101 = (1 << (v505[v495 + v104] >> 6)) + v104;
                goto LABEL_549;
              case 21:
                v388 = v104 >= v502;
                if ( v104 < v502 )
                {
                  LODWORD(v338) = (1 << (v505[v495 + v104] >> 6)) + v104;
                  v388 = (unsigned int)v338 >= v502;
                }
                if ( v388 )
                  goto LABEL_605;
                v101 = (1 << (v505[v495 + (_DWORD)v338] >> 6)) + v338;
LABEL_549:
                if ( v101 > v502 )
                  goto LABEL_605;
                goto LABEL_580;
              case 24:
                if ( v104 >= v502 )
                  goto LABEL_605;
                v389 = (1 << (v505[v495 + v104] >> 6)) + v104;
                v390 = v389 >= v502;
                if ( v389 < v502 )
                {
                  v389 += 1 << (v505[v495 + v389] >> 6);
                  v390 = v389 >= v502;
                }
                if ( v390 )
                  goto LABEL_605;
                v391 = v389 + 1 + (uint8_t)v505[v495 + v389] + 16 > v502;
                if ( (v389 + 1 + (uint64_t)(uint8_t)v505[v495 + v389] + 16) >> 32 != 0 )
                  v391 = true;
                if ( v391 )
                  goto LABEL_605;
                v101 = v389 + (uint8_t)v505[v495 + v389] + 17;
                goto LABEL_580;
              case 26:
                v101 = v104 + 8;
                if ( v104 + 8 > v502 )
                  goto LABEL_605;
                v392 = *(_DWORD *)&v505[v495 + v104];
                v475[1] = *(_DWORD *)&v505[v495 + 4 + v104];
                *v475 = v392;
                *((_DWORD *)a1 + 841) = 1;
                goto LABEL_580;
              case 27:
                v101 = v104 + 8;
                if ( v104 + 8 > v502 )
                  goto LABEL_605;
                goto LABEL_580;
              default:
                abort();
            }
          }
          if ( (v560 - 28) >> 32 == 0 && (unsigned int)(v560 - 28) <= 1 )
            break;
          if ( ((unsigned int)v560 ^ 0x1E | HIDWORD(v560)) == 0 )
          {
            *((_DWORD *)a1 + 787) = 1;
            if ( *((_DWORD *)a1 + 549) == 0 )
            {
              v341 = *((_DWORD **)a1 + 512);
              v342 = v341;
              if ( v341 != NULL )
              {
                do
                {
                  if ( v342[5] != 0 )
                  {
                    v343 = v342[4];
                    v344 = *v528 < v343;
                    if ( v528[1] != 0 )
                      v344 = false;
                    if ( !v344 )
                      *(_QWORD *)v528 -= v343;
                  }
                  v342 = (_DWORD *)v342[175];
                }
                while ( v342 != NULL );
                do
                {
                  v345 = (_DWORD *)v341[175];
                  free(v341);
                  v341 = v345;
                }
                while ( v345 != NULL );
              }
              *((_DWORD *)a1 + 512) = 0;
              v346 = *((EVP_CIPHER_CTX **)a1 + 344);
              if ( v346 != NULL )
                EVP_CIPHER_CTX_free(v346);
              crypto_wipe(v471, 368);
              v347 = *((EVP_CIPHER_CTX **)a1 + 436);
              if ( v347 != NULL )
                EVP_CIPHER_CTX_free(v347);
              crypto_wipe(v472, 368);
              *((_DWORD *)a1 + 508) = 0;
              *((_DWORD *)a1 + 549) = 1;
              *v473 = 0;
              v473[1] = 0;
              *((_DWORD *)a1 + 798) = 0;
            }
LABEL_464:
            v101 += v103;
            goto LABEL_580;
          }
          if ( (v560 - 48) >> 32 != 0 || (unsigned int)(v560 - 48) > 1 )
            goto LABEL_605;
          if ( ((unsigned int)v560 ^ 0x31 | HIDWORD(v560)) != 0 )
          {
            v356 = 0;
            v355 = v502 - v104;
          }
          else
          {
            if ( v104 >= v502 )
              goto LABEL_605;
            v353 = v505[v504 + v104 + v503];
            v354 = 1 << (v353 >> 6);
            v104 += v354;
            if ( v104 > v502 )
              goto LABEL_605;
            v355 = v353 & 0x3F;
            v356 = 0;
            if ( v354 < 2 )
            {
              v357 = v502;
            }
            else
            {
              v357 = v502;
              v358 = v354 - 1;
              v359 = &v493[v101 + v103];
              do
              {
                v360 = (uint8_t)*v359++;
                v356 = (v356 << 8) | HIBYTE(v355);
                --v358;
                v355 = v360 | (v355 << 8);
              }
              while ( v358 != 0 );
            }
            v393 = (__PAIR64__(v356, v355) + v104) >> 32;
            v337 = v393 == 0;
            v394 = v393 != 0;
            if ( v337 )
              v394 = v355 + v104 > v357;
            if ( v394 )
              goto LABEL_605;
          }
          if ( *((_DWORD *)a1 + 10) == 0 )
            goto LABEL_605;
          v337 = (v355 | v356) == 0;
          v395 = v489;
          v396 = 0;
          if ( !v337 )
          {
            v397 = v489 != NULL;
            if ( v489 != NULL )
              v397 = *v489 > 0xFFu;
            if ( !v397 )
            {
              v398 = malloc(v355 + 12);
              if ( v398 == NULL )
                goto LABEL_605;
              *v398 = v355;
              v398[1] = 0;
              memcpy(v398 + 2, &v505[v495 + v104], v355);
              v399 = v474;
              do
              {
                v400 = v399;
                v401 = *v399;
                v399 = (_DWORD *)(*v399 + 4);
              }
              while ( v401 != 0 );
              v395 = v489;
              *v400 = v398;
              if ( v489 != NULL )
                ++*v489;
            }
            v396 = v355;
          }
          v489 = v395;
          v101 = v396 + v104;
LABEL_580:
          v100 = v502;
          v12 = v505;
          v13 = v503;
          if ( v101 >= v502 )
            goto LABEL_618;
        }
        if ( v104 >= v502 )
          goto LABEL_605;
        v403 = 1 << (v505[v504 + v104 + v503] >> 6);
        v404 = v403 + v104;
        if ( v403 + v104 > v502 )
          goto LABEL_605;
        v405 = v505[v504 + v104 + v503] & 0x3F;
        if ( v403 >= 2 )
        {
          v406 = v403 - 1;
          v407 = &v461[v450 + v101 + v103];
          do
          {
            v408 = (uint8_t)*v407++;
            HIDWORD(v405) = v405 >> 24;
            --v406;
            LODWORD(v405) = v408 | ((_DWORD)v405 << 8);
          }
          while ( v406 != 0 );
        }
        if ( ((unsigned int)v560 ^ 0x1C | HIDWORD(v560)) == 0 )
        {
          if ( v404 >= v502 )
            goto LABEL_605;
          v404 += 1 << (v505[v495 + v404] >> 6);
          if ( v404 > v502 )
            goto LABEL_605;
        }
        if ( v404 >= v502 )
          goto LABEL_605;
        v409 = 1 << (v505[v504 + v404 + v503] >> 6);
        v410 = v409 + v404;
        if ( v409 + v404 > v502 )
          goto LABEL_605;
        LODWORD(v545) = v505[v504 + v404 + v503] & 0x3F;
        HIDWORD(v545) = 0;
        if ( v409 >= 2 )
        {
          v412 = v409 - 1;
          v413 = &v461[v404 + v503 + v454 + v459];
          do
          {
            v414 = (uint8_t)*v413++;
            HIDWORD(v545) = (HIDWORD(v545) << 8) | BYTE3(v545);
            --v412;
            LODWORD(v545) = v414 | ((_DWORD)v545 << 8);
          }
          while ( v412 != 0 );
        }
        v415 = (v545 + v410) >> 32;
        v337 = v415 == 0;
        v416 = v415 != 0;
        if ( v337 )
          v416 = (unsigned int)v545 + v410 > v502;
        if ( v416 )
          goto LABEL_605;
        if ( HIDWORD(v545) != 0 || (unsigned int)v545 > 0x64 )
          LODWORD(v545) = 100;
        __snprintf_chk(v457, 0xA0u, 0, 0xFFFFFFFF, "closed by server: 0x%llx %.*s", v405, (int)v545, &v505[v495 + v410]);
        v5 = a1;
        v15 = true;
        *((_DWORD *)a1 + 847) = 1;
        *v446 = v405;
        if ( *((_DWORD *)a1 + 19) == 2 )
          goto LABEL_615;
        *((_DWORD *)a1 + 19) = 2;
        *((_DWORD *)a1 + 20) = v457;
LABEL_617:
        v12 = v505;
        v13 = v503;
LABEL_618:
        v5 = a1;
        v15 = true;
        if ( *((_DWORD *)a1 + 19) == 2 )
          goto LABEL_648;
        v503 = v13;
        v418 = v463 + 270;
        ogquic_range_add((void **)v463 + 269, v451, v462, v451 + 1, (__PAIR64__(v462, v451) + 1) >> 32);
        v419 = v463[270];
        if ( v419 >= 0x21 )
        {
          do
          {
            memmove((void *)v463[269], (const void *)(v463[269] + 16), 16 * v419 - 16);
            v419 = *v418 - 1;
            *v418 = v419;
          }
          while ( v419 > 0x20 );
        }
        v12 = v505;
        v66 = v488;
        if ( *v452 == 0 )
          goto LABEL_625;
        v420 = v453[1];
        v337 = v420 == v462;
        v421 = v420 >= v462;
        if ( v337 )
          v421 = *v453 >= v451;
        if ( !v421 )
        {
LABEL_625:
          *v452 = 1;
          *v453 = v451;
          v453[1] = v462;
          v463[267] = v490;
          v463[268] = HIDWORD(a4);
        }
        if ( v479 == 0 )
          goto LABEL_632;
        if ( v463[272] == 0 )
        {
          v463[274] = v490 + 25;
          v463[275] = __CFADD__(v490, 25) + HIDWORD(a4);
        }
        v463[272] = 1;
        if ( v491 != 2 || (v422 = *((_DWORD *)a1 + 871), v15 = true, *((_DWORD *)a1 + 871) = v422 + 1, v422 >= 1) )
        {
          v463[273] = 1;
LABEL_632:
          v15 = true;
          if ( v491 == 1 )
          {
            v15 = true;
            if ( *((_DWORD *)a1 + 313) == 0 )
            {
              v423 = *((_DWORD **)a1 + 276);
              v424 = v423;
              if ( v423 != NULL )
              {
                do
                {
                  if ( v424[5] != 0 )
                  {
                    v425 = v424[4];
                    v426 = *v528 < v425;
                    if ( v528[1] != 0 )
                      v426 = false;
                    if ( !v426 )
                      *(_QWORD *)v528 -= v425;
                  }
                  v424 = (_DWORD *)v424[175];
                }
                while ( v424 != NULL );
                do
                {
                  v427 = (_DWORD *)v423[175];
                  free(v423);
                  v423 = v427;
                }
                while ( v427 != NULL );
              }
              *((_DWORD *)a1 + 276) = 0;
              v428 = *((EVP_CIPHER_CTX **)a1 + 108);
              if ( v428 != NULL )
                EVP_CIPHER_CTX_free(v428);
              crypto_wipe(v456, 368);
              v429 = *((EVP_CIPHER_CTX **)a1 + 200);
              if ( v429 != NULL )
                EVP_CIPHER_CTX_free(v429);
              crypto_wipe(v442, 368);
              v15 = true;
              v12 = v505;
              *((_DWORD *)a1 + 272) = 0;
              *((_DWORD *)a1 + 313) = 1;
              *v443 = 0;
              v443[1] = 0;
              *((_DWORD *)a1 + 798) = 0;
              goto LABEL_647;
            }
          }
        }
LABEL_673:
        v4 = a3;
        if ( v15 )
        {
          v13 += v66;
          if ( v66 != 0 )
            continue;
        }
LABEL_674:
        free(v12);
        return v5[19] != 2;
      }
    }
  }
  return v7;
}



int OGQUICConnectionTimeout(OGQUICConnection *a1) {
  int v1; // r12
  unsigned int v2; // r11
  int v3; // r9
  unsigned int v4; // r1
  unsigned int v6; // r2
  unsigned int v7; // r6
  unsigned int v8; // r4
  _BOOL4 v9; // r3
  int v10; // r5
  bool v11; // zf
  int v12; // r3
  unsigned int v13; // r1
  uint64_t v14; // kr00_8
  _BOOL4 v15; // r3
  char *v16; // r6
  int64_t v17; // r4
  _BOOL4 v18; // r3
  int v19; // r2
  unsigned int v20; // r3
  _BOOL4 v21; // r4
  int *v22; // r2
  int v23; // r2
  int v24; // r3
  unsigned int v25; // r10
  int v26; // r12
  unsigned int v27; // r6
  int64_t v28; // r4
  int v29; // r3
  uint64_t v30; // r4
  int v31; // r3
  uint64_t v32; // r2
  _BOOL4 v33; // r5
  int64_t *v35; // [sp+4h] [bp-24h]
  _QWORD *v36; // [sp+Ch] [bp-1Ch]
  int64_t v37; // 0:r8.4,4:lr.4

  v1 = *((_DWORD *)a1 + 19);
  if ( v1 == 2 )
  {
    v2 = 0;
    if ( *((_DWORD *)a1 + 844) == 0 )
      return -1;
  }
  else
  {
    v3 = 0;
    v4 = *((_DWORD *)a1 + 7);
    v37 = *((_QWORD *)a1 + 4);
    v6 = *((_DWORD *)a1 + 6);
    v7 = *((_DWORD *)a1 + 835);
    v8 = *((_DWORD *)a1 + 836);
    v9 = v8 < v4;
    if ( v8 == v4 )
      v9 = v7 < v6;
    v10 = v7 | v8;
    if ( (v7 | v8) != 0 )
      v10 = 1;
    v11 = (v9 & v10) == 0;
    v12 = *((_DWORD *)a1 + 866);
    if ( !v11 )
    {
      v4 = *((_DWORD *)a1 + 836);
      v6 = *((_DWORD *)a1 + 835);
    }
    v2 = v12 + v6;
    v13 = *((_DWORD *)a1 + 867) + __CFADD__(v12, v6) + v4;
    v36 = (char *)a1 + 3472;
    if ( ((unsigned int)v37 | HIDWORD(v37)) != 0 && v1 == 1 )
    {
      v14 = *v36 + v37;
      v15 = HIDWORD(v14) < v13;
      if ( HIDWORD(v14) == v13 )
        v15 = (unsigned int)v14 < v2;
      if ( v15 )
      {
        v13 = (uint64_t)(*v36 + v37) >> 32;
        v2 = *(_DWORD *)v36 + v37;
      }
    }
    v35 = (int64_t *)((char *)a1 + 3164);
    do
    {
      v16 = (char *)a1 + 944 * v3;
      if ( *((_DWORD *)v16 + 313) == 0 )
      {
        v17 = *((_QWORD *)v16 + 140);
        v18 = HIDWORD(v17) < v13;
        if ( HIDWORD(v17) == v13 )
          v18 = (unsigned int)v17 < v2;
        v19 = v17 | HIDWORD(v17);
        if ( v17 != 0 )
          v19 = 1;
        if ( (v19 & v18) != 0 )
        {
          v13 = *((_DWORD *)v16 + 281);
          v2 = *((_DWORD *)v16 + 280);
        }
        if ( *((_DWORD *)v16 + 272) != 0 )
        {
          v20 = *((_DWORD *)v16 + 275);
          v21 = v20 < v13;
          if ( v20 == v13 )
            v21 = *((_DWORD *)v16 + 274) < v2;
          if ( v21 )
          {
            v13 = *((_DWORD *)v16 + 275);
            v2 = *((_DWORD *)v16 + 274);
          }
        }
        v22 = (int *)(v16 + 1104);
        while ( 1 )
        {
          v23 = *v22;
          if ( v23 == 0 )
            break;
          v24 = *(_DWORD *)(v23 + 20);
          v22 = (int *)(v23 + 700);
          if ( v24 != 0 )
            goto LABEL_37;
        }
        if ( v3 == 2 )
          return v2;
        if ( *((_DWORD *)a1 + 788) == 0 && *((_DWORD *)v16 + 78) != 0 )
        {
LABEL_37:
          v25 = *((_DWORD *)v16 + 282);
          v26 = 0;
          v27 = *((_DWORD *)v16 + 283);
          if ( (v25 | v27) == 0 )
          {
            v25 = *(_DWORD *)v36;
            v27 = *((_DWORD *)a1 + 869);
          }
          v28 = *v35;
          HIDWORD(v28) = 1;
          if ( (unsigned int)(4 * *(_DWORD *)v35) > 1 )
            v26 = 1;
          if ( (unsigned int)(*v35 >> 30) != 0 )
            v29 = 1;
          else
            v29 = v26;
          if ( v29 != 0 )
          {
            v29 = *v35 >> 30;
            HIDWORD(v28) = 4 * v28;
          }
          v30 = __PAIR64__(v29, HIDWORD(v28)) + *(_QWORD *)((char *)a1 + 3156);
          if ( v3 == 2 )
            v30 += *((_QWORD *)a1 + 415);
          v31 = *((_DWORD *)a1 + 798);
          if ( v31 > 8 )
            v31 = 8;
          HIDWORD(v30) = ((unsigned int)v30 >> (32 - v31)) | (HIDWORD(v30) << v31);
          if ( v31 - 32 >= 0 )
            HIDWORD(v30) = (_DWORD)v30 << (v31 - 32);
          v32 = __PAIR64__(HIDWORD(v30), (_DWORD)v30 << v31) + __PAIR64__(v27, v25);
          v33 = (unsigned int)v32 < v2;
          if ( HIDWORD(v32) != v13 )
            v33 = HIDWORD(v32) < v13;
          if ( v33 )
          {
            v13 = HIDWORD(v32);
            v2 = v32;
          }
        }
      }
      ++v3;
    }
    while ( v3 != 3 );
  }
  return v2;
}



const char *OGQUICConnectionHandleTimeout(OGQUICConnection *a1, uint64_t a2) {
  char *v2; // r8
  void *v3; // r10
  int v4; // r9
  unsigned int v5; // r11
  unsigned int v6; // r3
  unsigned int v7; // r2
  unsigned int v8; // r6
  _BOOL4 v9; // r1
  unsigned int v10; // r5
  _BOOL4 v11; // r4
  int v12; // r0
  uint64_t v13; // kr08_8
  int64_t v14; // kr10_8
  _BOOL4 v15; // r0
  int v16; // r4
  char *v17; // r6
  void **v18; // r5
  int64_t v19; // r0
  bool v20; // zf
  void *v21; // r1
  _BOOL4 v22; // r1
  void **v23; // r0
  int v24; // r1
  unsigned int v26; // r6
  int v27; // r0
  uint64_t v28; // r2
  int v29; // r6
  unsigned int v30; // r0
  int64_t v31; // kr18_8
  _BOOL4 v32; // r2
  _DWORD *v33; // r11
  _DWORD *v34; // r6
  int v35; // r4
  unsigned int v36; // r10
  unsigned int v37; // r2
  _BOOL4 v38; // r3
  const char *v39; // r1
  unsigned int *v41; // [sp+4h] [bp-3Ch]
  _QWORD *v43; // [sp+14h] [bp-2Ch]
  char *v44; // [sp+18h] [bp-28h]
  int v45; // [sp+1Ch] [bp-24h]
  _DWORD *v46; // [sp+20h] [bp-20h]
  unsigned int *v47; // [sp+24h] [bp-1Ch]
  int64_t v48; // 0:r9.4,4:r12.4

  v2 = (char *)a1;
  v3 = (void *)HIDWORD(a2);
  v4 = *((_DWORD *)a1 + 19);
  v5 = a2;
  if ( v4 != 2 )
  {
    v6 = *((_DWORD *)a1 + 6);
    v7 = *((_DWORD *)a1 + 7);
    v8 = *((_DWORD *)a1 + 835);
    v9 = false;
    v10 = *((_DWORD *)a1 + 836);
    v11 = v10 < v7;
    if ( v10 == v7 )
      v11 = v8 < v6;
    v12 = v8 | v10;
    if ( (v8 | v10) != 0 )
      v12 = 1;
    if ( (v12 & v11) != 0 )
    {
      v7 = *((_DWORD *)v2 + 836);
      v6 = *((_DWORD *)v2 + 835);
    }
    v13 = *((_QWORD *)v2 + 433) + __PAIR64__(v7, v6);
    if ( (unsigned int)v13 > v5 )
      v9 = true;
    if ( (void *)HIDWORD(v13) != v3 )
      v9 = HIDWORD(v13) > (unsigned int)v3;
    if ( v9 )
    {
      v43 = v2 + 3472;
      if ( *((_QWORD *)v2 + 4) != 0 && v4 == 1 )
      {
        v14 = *v43 + *((_QWORD *)v2 + 4);
        v15 = HIDWORD(v14) > (unsigned int)v3;
        if ( (void *)HIDWORD(v14) == v3 )
          v15 = (unsigned int)v14 > v5;
        if ( !v15 )
          *((_DWORD *)v2 + 870) = 1;
      }
      v47 = (unsigned int *)(v2 + 3212);
      v16 = 0;
      v41 = (unsigned int *)(v2 + 3164);
      do
      {
        v17 = &v2[944 * v16];
        a1 = *((void **)v17 + 313);
        if ( a1 == NULL )
        {
          HIDWORD(v19) = *((_DWORD *)v17 + 280);
          v18 = (void **)(v17 + 312);
          LODWORD(v19) = *((_DWORD *)v17 + 281);
          if ( v19 != 0 )
          {
            HIDWORD(v19) = HIDWORD(v19) > v5;
            v20 = (_DWORD)v19 == (_DWORD)v3;
            LODWORD(v19) = (unsigned int)v19 > (unsigned int)v3;
            if ( v20 )
              LODWORD(v19) = HIDWORD(v19);
            if ( (_DWORD)v19 == 0 )
              ogquic_process_ack((int)v2, (_DWORD *)v17 + 78, v5, (unsigned int)v3);
          }
          if ( *((_DWORD *)v17 + 272) != 0 )
          {
            v21 = *((void **)v17 + 275);
            v20 = v21 == v3;
            v22 = v21 > v3;
            if ( v20 )
              v22 = *((_DWORD *)v17 + 274) > v5;
            if ( !v22 )
              *((_DWORD *)v17 + 273) = 1;
          }
          v23 = (void **)(v17 + 1104);
          v46 = v17 + 1104;
          while ( 1 )
          {
            a1 = *v23;
            if ( a1 == NULL )
              break;
            v24 = *((_DWORD *)a1 + 5);
            v23 = (void **)((char *)a1 + 700);
            if ( v24 != 0 )
              goto LABEL_38;
          }
          if ( v16 == 2 )
            return (const char *)a1;
          a1 = *((void **)v2 + 788);
          if ( a1 == NULL )
          {
            a1 = *v18;
            if ( *v18 != NULL )
            {
LABEL_38:
              v48 = *((_QWORD *)v17 + 141);
              v44 = &v2[944 * v16];
              if ( v48 == 0 )
              {
                LODWORD(v48) = *(_DWORD *)v43;
                HIDWORD(v48) = *((_DWORD *)v2 + 869);
              }
              v26 = !is_mul_ok(4u, *v41) || 4 * *v41 > 1;
              v27 = 1;
              if ( v26 != 0 )
              {
                v26 = *(_QWORD *)v41 >> 30;
                v27 = 4 * *v41;
              }
              v28 = __PAIR64__(v26, v27) + *(_QWORD *)(v2 + 3156);
              if ( v16 == 2 )
                v28 += *((_QWORD *)v2 + 415);
              v29 = *((_DWORD *)v2 + 798);
              if ( v29 > 8 )
                v29 = 8;
              v30 = (HIDWORD(v28) << v29) | ((unsigned int)v28 >> (32 - v29));
              if ( v29 - 32 >= 0 )
                v30 = (_DWORD)v28 << (v29 - 32);
              v31 = __PAIR64__(v30, (_DWORD)v28 << v29) + v48;
              a1 = (void *)((__PAIR64__(v30, (_DWORD)v28 << v29) + v48) >> 32);
              v32 = (unsigned int)v31 > v5;
              if ( a1 != v3 )
                v32 = a1 > v3;
              if ( !v32 )
              {
                v45 = v16;
                v33 = (_DWORD *)*v46;
                while ( v33 != NULL )
                {
                  v34 = v33;
                  v33 = (_DWORD *)v33[175];
                  if ( v34[6] != 0 )
                  {
                    v35 = (int)(v34 + 7);
                    v36 = 0;
                    do
                    {
                      ogquic_process_frame((unsigned int)v2, v18, v35);
                      v35 += 28;
                      ++v36;
                    }
                    while ( v36 < v34[6] );
                  }
                  if ( v34[5] != 0 )
                  {
                    v37 = v34[4];
                    v38 = *v47 < v37;
                    if ( *((_DWORD *)v2 + 804) != 0 )
                      v38 = false;
                    if ( !v38 )
                      *(_QWORD *)v47 -= v37;
                  }
                  free(v34);
                }
                v3 = (void *)HIDWORD(a2);
                v5 = a2;
                *v46 = 0;
                *((_DWORD *)v44 + 284) = 1;
                *((_QWORD *)v44 + 141) = a2;
                v16 = v45;
                a1 = (void *)(*((_DWORD *)v2 + 798) + 1);
                *((_DWORD *)v2 + 798) = a1;
              }
            }
          }
        }
        ++v16;
      }
      while ( v16 != 3 );
    }
    else
    {
      a1 = "QUIC handshake timed out";
      v39 = "QUIC connection idle timeout";
      if ( v4 == 0 )
        v39 = "QUIC handshake timed out";
      *((_DWORD *)v2 + 19) = 2;
      *((_DWORD *)v2 + 20) = v39;
    }
  }
  return (const char *)a1;
}



int OGQUICConnectionSend(OGQUICConnection *a1, void *a2, uint32_t a3, uint64_t a4) {
  char *v4; // r4
  unsigned int v5; // r0
  int64_t v6; // kr08_8
  _BOOL4 v7; // r1
  int64_t v8; // r0
  int64_t v9; // r2
  _BOOL4 v10; // r6
  char *v11; // r0
  int v12; // r1
  bool v13; // zf
  int64_t v14; // kr18_8
  unsigned int v15; // r1
  _BOOL4 v16; // r1
  int64_t v17; // r2
  _BOOL4 v19; // r4
  int v20; // r0
  unsigned int v21; // r1
  unsigned int v22; // r3
  _BOOL4 v23; // r6
  unsigned int v24; // r1
  int v25; // r2
  int v26; // r1
  int64_t v27; // r2
  int64_t v28; // kr30_8
  unsigned int v29; // r6
  unsigned int v30; // r1
  _BOOL4 v31; // r9
  int64_t v32; // kr38_8
  _BOOL4 v33; // r5
  _BOOL4 v34; // r1
  _QWORD *v36; // [sp+Ch] [bp-48h]
  _DWORD *v37; // [sp+10h] [bp-44h]
  _DWORD *v38; // [sp+14h] [bp-40h]
  _DWORD *v39; // [sp+18h] [bp-3Ch]
  unsigned int v40; // [sp+1Ch] [bp-38h]
  unsigned int v42; // [sp+24h] [bp-30h]
  unsigned int v43; // [sp+28h] [bp-2Ch]
  int v44; // [sp+2Ch] [bp-28h]
  unsigned int v45; // [sp+30h] [bp-24h]
  int v46; // [sp+34h] [bp-20h]
  uint64_t v48; // 0:r6.4,4:r1.4

  v4 = (char *)a1;
  v40 = a4;
  if ( a3 > 0x4B0 )
    a3 = 1200;
  v42 = a3;
  if ( *((_DWORD *)a1 + 19) != 2 || (v43 = 0, *((_DWORD *)a1 + 844) != 0) )
  {
    if ( *((_DWORD *)a1 + 78) != 0 && *((_DWORD *)a1 + 313) == 0 )
    {
      if ( *((_DWORD *)a1 + 273) != 0 || *((_DWORD *)a1 + 284) != 0 || *((_DWORD *)a1 + 844) != 0 )
        goto LABEL_23;
      v5 = *((_DWORD *)a1 + 800);
      v6 = *(_QWORD *)(v4 + 3212) + 1200LL;
      v7 = HIDWORD(v6) > v5;
      if ( HIDWORD(v6) == v5 )
        v7 = (unsigned int)v6 > *((_DWORD *)v4 + 799);
      if ( !v7 )
      {
        if ( *((_DWORD *)v4 + 296) != 0 )
          goto LABEL_23;
        HIDWORD(v8) = *((_DWORD *)v4 + 290);
        LODWORD(v8) = *((_DWORD *)v4 + 291);
        LODWORD(v9) = (*((_QWORD *)v4 + 144) + (uint64_t)*((unsigned int *)v4 + 286)) >> 32;
        HIDWORD(v9) = *((_DWORD *)v4 + 288) + *((_DWORD *)v4 + 286);
        v10 = (unsigned int)v8 >= (unsigned int)v9;
        if ( (_DWORD)v8 == (_DWORD)v9 )
          v10 = HIDWORD(v8) >= HIDWORD(v9);
        if ( !v10 && (HIDWORD(v8) & (unsigned int)v8) != 0xFFFFFFFF
          || *((_DWORD *)v4 + 298) != 0
          && *((_DWORD *)v4 + 300) == 0
          && (*((_DWORD *)v4 + 299) == 0 || *((_DWORD *)v4 + 301) != 0)
          && v8 == v9 )
        {
LABEL_23:
          v43 = ogquic_build_packets((size_t *)v4, 0, (char *)a2, v42, 0x4B0u, __SPAIR64__(HIDWORD(a4), v40));
          if ( *((_DWORD *)v4 + 844) != 0 )
            *((_DWORD *)v4 + 844) = 0;
          return v43;
        }
      }
    }
    v39 = v4 + 3236;
    v38 = v4 + 3228;
    v37 = v4 + 3196;
    v36 = v4 + 3212;
    v44 = 1;
    v43 = 0;
    while ( 1 )
    {
      v11 = &v4[944 * v44];
      if ( *((_DWORD *)v11 + 78) != 0 && *((_DWORD *)v11 + 313) == 0 )
      {
        v12 = *((_DWORD *)v11 + 273);
        v13 = v12 == 0;
        if ( v12 == 0 )
          v13 = *((_DWORD *)v11 + 284) == 0;
        if ( !v13 || *((_DWORD *)a1 + 844) != 0 )
          goto LABEL_85;
        v14 = *v36 + 1200LL;
        v15 = v37[1];
        v13 = HIDWORD(v14) == v15;
        v16 = HIDWORD(v14) > v15;
        if ( v13 )
          v16 = (unsigned int)v14 > *v37;
        if ( v16 )
        {
          v4 = (char *)a1;
        }
        else
        {
          if ( *((_DWORD *)v11 + 296) != 0 )
            goto LABEL_85;
          LODWORD(v17) = *((_DWORD *)v11 + 290);
          HIDWORD(v48) = *((_DWORD *)v11 + 291);
          HIDWORD(v17) = (*((_QWORD *)v11 + 144) + (uint64_t)*((unsigned int *)v11 + 286)) >> 32;
          LODWORD(v48) = *((_DWORD *)v11 + 288) + *((_DWORD *)v11 + 286);
          v19 = HIDWORD(v48) >= HIDWORD(v17);
          if ( HIDWORD(v48) == HIDWORD(v17) )
            v19 = (unsigned int)v17 >= (unsigned int)v48;
          if ( !v19 && ((unsigned int)v17 & HIDWORD(v48)) != 0xFFFFFFFF
            || *((_DWORD *)v11 + 298) != 0
            && *((_DWORD *)v11 + 300) == 0
            && (*((_DWORD *)v11 + 299) == 0 || *((_DWORD *)v11 + 301) != 0)
            && v17 == v48 )
          {
            goto LABEL_85;
          }
          if ( v44 == 2 )
          {
            v4 = (char *)a1;
            if ( *((_DWORD *)a1 + 19) != 1 )
              goto LABEL_87;
            if ( *((_DWORD *)a1 + 870) != 0
              || *((_DWORD *)a1 + 841) != 0
              || *((_DWORD *)a1 + 817) != 0
              || *((_DWORD *)a1 + 838) != 0 )
            {
              goto LABEL_85;
            }
            v4 = (char *)a1;
            v20 = *((_DWORD *)a1 + 837);
            if ( v20 != 0 )
            {
              v21 = v39[1];
              v22 = v38[1];
              v23 = v22 > v21;
              if ( v22 == v21 )
                v23 = *v38 > *v39;
              v24 = (*(_QWORD *)v38 - *(_QWORD *)v39) >> 32;
              v25 = *v38 - *v39;
              if ( !v23 )
                v24 = 0;
              v45 = v24;
              if ( !v23 )
                v25 = 0;
              v46 = v25;
              while ( *(_DWORD *)(v20 + 136) == 0 )
              {
                v26 = *(_DWORD *)(v20 + 144);
                if ( v26 == 1 || *(_DWORD *)(v20 + 148) != 0 )
                  break;
                if ( v26 == 0 )
                {
                  v27 = *(_QWORD *)(v20 + 28);
                  v28 = v27 + __PAIR64__(v45, v46);
                  if ( *(_DWORD *)(v20 + 52) != 0 )
                    break;
                  v29 = *(_DWORD *)(v20 + 76);
                  v30 = *(_DWORD *)(v20 + 80);
                  v31 = HIDWORD(v28) < v30;
                  if ( HIDWORD(v28) == v30 )
                    v31 = (unsigned int)v28 < v29;
                  if ( v31 )
                  {
                    v30 = (v27 + __PAIR64__(v45, v46)) >> 32;
                    v29 = v27 + v46;
                  }
                  v32 = *(_QWORD *)(v20 + 20) + *(unsigned int *)(v20 + 12);
                  v33 = HIDWORD(v27) >= HIDWORD(v32);
                  if ( HIDWORD(v27) == HIDWORD(v32) )
                    v33 = (unsigned int)v27 >= (unsigned int)v32;
                  if ( !v33 )
                  {
                    v13 = HIDWORD(v27) == v30;
                    v34 = HIDWORD(v27) < v30;
                    if ( v13 )
                      v34 = (unsigned int)v27 < v29;
                    if ( v34 )
                      break;
                  }
                  if ( *(_DWORD *)(v20 + 60) != 0
                    && *(_DWORD *)(v20 + 68) == 0
                    && (*(_DWORD *)(v20 + 64) == 0 || *(_DWORD *)(v20 + 72) != 0) )
                  {
                    HIDWORD(v27) ^= HIDWORD(v32);
                    if ( v27 == (unsigned int)v32 )
                      break;
                  }
                }
                v20 = *(_DWORD *)(v20 + 164);
                if ( v20 == 0 )
                {
                  v4 = (char *)a1;
                  goto LABEL_86;
                }
              }
LABEL_85:
              v4 = (char *)a1;
              v43 += ogquic_build_packets((size_t *)a1, v44, (char *)a2 + v43, v42 - v43, 0, __SPAIR64__(HIDWORD(a4), v40));
              if ( v44 == 2 )
                goto LABEL_87;
            }
          }
          else
          {
            v4 = (char *)a1;
          }
        }
      }
LABEL_86:
      if ( ++v44 >= 3 )
      {
LABEL_87:
        if ( *((_DWORD *)v4 + 844) != 0 && v43 != 0 )
          *((_DWORD *)v4 + 844) = 0;
        return v43;
      }
    }
  }
  return v43;
}



int OGQUICConnectionState(OGQUICConnection *a1) {
  return *((_DWORD *)a1 + 19);
}



const char *OGQUICConnectionError(OGQUICConnection *a1) {
  return *((const char **)a1 + 20);
}



int OGQUICConnectionPeerCloseError(OGQUICConnection *a1, uint64_t *a2) {
  int result; // r0
  int v4; // r3

  result = 0;
  if ( *((_DWORD *)a1 + 847) != 0 )
  {
    v4 = *((_DWORD *)a1 + 849);
    *(_DWORD *)a2 = *((_DWORD *)a1 + 848);
    *((_DWORD *)a2 + 1) = v4;
    return 1;
  }
  return result;
}



bool OGQUICConnectionPeerCertificateHash(OGQUICConnection *a1, uint8_t *a2) {
  int result; // r0

  result = 0;
  if ( a1 != NULL )
    return OGQUICTLSPeerCertificateHash(*((void **)a1 + 18), a2) != 0;
  return result;
}



bool OGQUICConnectionCertificateChanged(OGQUICConnection *a1) {
  int result; // r0

  result = 0;
  if ( a1 != NULL )
    return OGQUICTLSCertificateChanged(*((void **)a1 + 18)) != 0;
  return result;
}



const char *OGQUICConnectionClose(OGQUICConnection *a1, uint32_t a2, uint32_t a3, const char *a4) {
  size_t v8; // r6
  const char *result; // r0

  v8 = 0;
  if ( a4 != NULL )
    v8 = strlen(a4);
  result = *((const char **)a1 + 19);
  if ( result != (const char *)2 )
  {
    if ( v8 > 0x3F )
      v8 = 63;
    if ( v8 != 0 )
      memcpy((char *)a1 + 3400, a4, v8);
    *((_BYTE *)a1 + v8 + 3400) = 0;
    *((_DWORD *)a1 + 844) = 1;
    *((_DWORD *)a1 + 845) = a2;
    *((_DWORD *)a1 + 846) = a3;
    *((_DWORD *)a1 + 19) = 2;
    result = *((const char **)a1 + 20);
    if ( result == NULL )
    {
      *((_DWORD *)a1 + 20) = "connection closed";
      return "connection closed";
    }
  }
  return result;
}



uint64_t OGQUICStreamOpen(OGQUICConnection *a1, int a2) {
  int v4; // r0
  char *v5; // r6
  char *v6; // r0
  unsigned int v7; // r5
  unsigned int v8; // r10
  int64_t v9; // r2
  _BOOL4 v10; // r0
  _DWORD *v11; // r2
  uint64_t result; // r0
  char *v13; // r3
  int v14; // r5

  v4 = *((_DWORD *)a1 + 19);
  v5 = (char *)a1 + 3296;
  if ( a2 != 0 )
    v5 = (char *)a1 + 3288;
  if ( v4 != 1 )
    return -1;
  v6 = (char *)a1 + 3280;
  v7 = *(_DWORD *)v5;
  v8 = *((_DWORD *)v5 + 1);
  if ( a2 != 0 )
    v6 = (char *)a1 + 3272;
  v9 = *(_QWORD *)v6;
  v10 = v8 >= *((_DWORD *)v6 + 1);
  if ( v8 == HIDWORD(v9) )
    v10 = v7 >= (unsigned int)v9;
  if ( v10 )
    return -1;
  v11 = calloc(1u, 0xA8u);
  LODWORD(result) = (4 * v7) | 2;
  if ( a2 != 0 )
    LODWORD(result) = 4 * v7;
  if ( v11 == NULL )
    return -1;
  HIDWORD(result) = (4 * v8) | (v7 >> 30);
  *(_QWORD *)v11 = result;
  v11[33] = 0;
  v11[32] = 0x200000;
  v13 = (char *)a1 + 3312;
  if ( a2 != 0 )
    v13 = (char *)a1 + 3304;
  v14 = *(_DWORD *)v13;
  v11[20] = *((_DWORD *)v13 + 1);
  v11[19] = v14;
  v11[40] = 1;
  v11[41] = *((_DWORD *)a1 + 837);
  *((_DWORD *)a1 + 837) = v11;
  ++*(_QWORD *)v5;
  return result;
}



int64_t OGQUICStreamAccept(OGQUICConnection *a1) {
  int *v1; // r1
  int v2; // r0

  v1 = (int *)((char *)a1 + 3348);
  while ( 1 )
  {
    v2 = *v1;
    if ( *v1 == 0 )
      break;
    v1 = (int *)(v2 + 164);
    if ( *(_DWORD *)(v2 + 160) == 0 )
    {
      *(_DWORD *)(v2 + 160) = 1;
      return *(_QWORD *)v2;
    }
  }
  return -1;
}



int OGQUICStreamWrite(OGQUICConnection *a1, uint64_t a2, const void *a3, uint32_t a4, int a5) {
  int *v5; // r9
  _QWORD **v6; // r4
  _QWORD *v7; // r6
  _QWORD *v8; // r11
  int v9; // r6
  unsigned int v10; // r4
  unsigned int v11; // r1
  unsigned int v12; // r0
  int result; // r0
  int v14; // r1

  v5 = (int *)((char *)a1 + 3348);
  v6 = (_QWORD **)((char *)a1 + 3348);
  do
  {
    v7 = *v6;
    v8 = NULL;
    if ( *v6 == NULL )
      break;
    v8 = *v6;
    v6 = (_QWORD **)v7 + 41;
  }
  while ( *v7 != a2 );
  while ( 1 )
  {
    v9 = *v5;
    v10 = 0;
    if ( *v5 == 0 )
      break;
    v5 = (int *)(v9 + 164);
    if ( *(_QWORD *)v9 == a2 )
    {
      v10 = 0;
      if ( *(_DWORD *)(v9 + 144) == 0 )
      {
        v10 = 0;
        if ( *(_DWORD *)(v9 + 60) == 0 )
        {
          v10 = 0;
          if ( *((_DWORD *)a1 + 19) == 1 )
          {
            v11 = *(_DWORD *)(v9 + 12);
            v12 = 0x80000 - v11;
            if ( v11 >> 19 != 0 )
              v12 = 0;
            v10 = v12;
          }
        }
      }
      break;
    }
  }
  result = 0;
  if ( v8 != NULL )
  {
    if ( v10 != 0 || (result = 0, a4 == 0) )
    {
      result = 0;
      if ( *((_DWORD *)v8 + 15) == 0 )
      {
        result = 0;
        if ( *((_DWORD *)v8 + 36) == 0 )
        {
          if ( v10 >= a4 )
            v10 = a4;
          if ( v10 == 0 || (v14 = OGQUICBufferAppend((void **)v8 + 2, a3, v10), result = 0, v14 != 0) )
          {
            if ( a5 != 0 )
            {
              result = v10;
              if ( v10 == a4 )
              {
                *((_DWORD *)v8 + 15) = 1;
                return a4;
              }
            }
            else
            {
              return v10;
            }
          }
        }
      }
    }
  }
  return result;
}



size_t OGQUICStreamRead(OGQUICConnection *a1, uint64_t a2, void *a3, size_t a4, int *a5) {
  int *v6; // r6
  int v7; // r5
  unsigned int v8; // r6
  size_t v10; // r4
  unsigned int *v11; // r2
  unsigned int v12; // r1
  unsigned int v13; // r12
  unsigned int v14; // r0
  bool v15; // zf
  _BOOL4 v16; // r0
  unsigned int v17; // r1
  _QWORD *v18; // r11
  unsigned int v19; // r0
  uint64_t v20; // kr08_8
  unsigned int v21; // r1
  unsigned int v22; // kr00_4
  uint64_t v23; // r0

  v6 = (int *)((char *)a1 + 3348);
  do
  {
    v7 = *v6;
    if ( *v6 == 0 )
    {
      v8 = 0;
      *a5 = 1;
      return v8;
    }
    v6 = (int *)(v7 + 164);
  }
  while ( *(_QWORD *)v7 != a2 );
  *a5 = 0;
  if ( *(_DWORD *)(v7 + 140) != 0 )
  {
    *a5 = 1;
    *(_DWORD *)(v7 + 140) = 2;
    ogquic_release_stream((int)a1, (_DWORD *)v7);
    return 0;
  }
  else
  {
    v10 = 0;
    if ( *(_DWORD *)(v7 + 108) != 0 )
    {
      v11 = *(unsigned int **)(v7 + 104);
      v12 = *(_DWORD *)(v7 + 96);
      v13 = *(_DWORD *)(v7 + 100);
      v14 = v11[1];
      v15 = v14 == v13;
      v16 = v14 > v13;
      if ( v15 )
        v16 = *v11 > v12;
      if ( !v16 )
        v10 = v11[2] - v12;
    }
    v8 = 0;
    if ( v10 > a4 )
      v10 = a4;
    if ( v10 != 0 )
    {
      if ( a3 != NULL )
        memcpy(a3, *(const void **)(v7 + 84), v10);
      OGQUICBufferConsume((void *)(v7 + 84), v10);
      v18 = (_QWORD *)(v7 + 96);
      v17 = *(_DWORD *)(v7 + 96);
      v19 = *(_DWORD *)(v7 + 100);
      *(_DWORD *)(v7 + 96) = v17 + v10;
      v20 = __PAIR64__(v19, v17) + v10;
      *(_DWORD *)(v7 + 100) = HIDWORD(v20);
      ogquic_range_remove(v7 + 104, 0, 0, v20, HIDWORD(v20));
      v21 = *((_DWORD *)a1 + 816);
      v22 = *((_DWORD *)a1 + 815);
      *((_DWORD *)a1 + 815) = v22 + v10;
      v23 = __PAIR64__(v21, v22) + v10;
      *((_DWORD *)a1 + 816) = HIDWORD(v23);
      if ( (*(_QWORD *)((char *)a1 + 3244) - v23) >> 23 == 0 )
      {
        *(_QWORD *)((char *)a1 + 3244) = v23 + 0x1000000;
        *((_DWORD *)a1 + 817) = 1;
      }
      if ( *(_DWORD *)(v7 + 124) == 0 && (*(_QWORD *)(v7 + 128) - *v18) >> 20 == 0 )
      {
        *(_QWORD *)(v7 + 128) = *v18 + 0x200000LL;
        *(_DWORD *)(v7 + 136) = 1;
      }
      v8 = v10;
    }
    if ( *(_DWORD *)(v7 + 124) != 0 && *(_QWORD *)(v7 + 96) == *(_QWORD *)(v7 + 116) )
    {
      *a5 = 1;
      ogquic_release_stream((int)a1, (_DWORD *)v7);
    }
  }
  return v8;
}



int OGQUICStreamReset(OGQUICConnection *a1, uint64_t a2, uint32_t a3, uint32_t a4) {
  void *v4; // r4
  int *v5; // r6
  int v6; // r5
  int v7; // r6
  int v8; // r0
  bool v9; // zf

  v4 = a1;
  v5 = (int *)((char *)a1 + 3348);
  while ( 1 )
  {
    v6 = *v5;
    if ( *v5 == 0 )
      return 0;
    a1 = (void *)(*(_DWORD *)(v6 + 4) ^ HIDWORD(a2) | *(_DWORD *)v6 ^ a2);
    v5 = (int *)(v6 + 164);
    if ( *(_QWORD *)v6 == a2 )
    {
      v7 = a2 & 3;
      if ( v7 == 3 )
        goto LABEL_14;
      if ( *(_DWORD *)(v6 + 144) == 0 )
      {
        v8 = *(_DWORD *)(v6 + 60);
        v9 = v8 == 0;
        if ( v8 != 0 )
          v9 = *(_DWORD *)(v6 + 68) == 0;
        if ( v9 )
        {
          *(_DWORD *)(v6 + 144) = 1;
          *(_DWORD *)(v6 + 152) = a3;
          *(_DWORD *)(v6 + 156) = a4;
          free(*(void **)(v6 + 48));
          *(_DWORD *)(v6 + 56) = 0;
          *(_DWORD *)(v6 + 52) = 0;
          *(_DWORD *)(v6 + 48) = 0;
        }
      }
      if ( v7 != 2 )
      {
LABEL_14:
        if ( *(_DWORD *)(v6 + 140) == 0 && (*(_DWORD *)(v6 + 124) == 0 || *(_QWORD *)(v6 + 96) != *(_QWORD *)(v6 + 116)) )
        {
          *(_DWORD *)(v6 + 148) = 1;
          *(_DWORD *)(v6 + 140) = 2;
          OGQUICBufferFree((void *)(v6 + 84));
          free(*(void **)(v6 + 104));
          *(_DWORD *)(v6 + 112) = 0;
          *(_DWORD *)(v6 + 108) = 0;
          *(_DWORD *)(v6 + 104) = 0;
        }
      }
      ogquic_release_stream((int)v4, (_DWORD *)v6);
      return 0;
    }
  }
}



bool OGQUICStreamExists(OGQUICConnection *a1, uint64_t a2) {
  _QWORD **v2; // r9
  _QWORD *v3; // r3
  _QWORD *v4; // r0

  v2 = (_QWORD **)((char *)a1 + 3348);
  do
  {
    v3 = *v2;
    v4 = NULL;
    if ( *v2 == NULL )
      break;
    v2 = (_QWORD **)v3 + 41;
    v4 = v3;
  }
  while ( *v3 != a2 );
  return v4 != NULL;
}



uint32_t OGQUICDatagramMaximum(OGQUICConnection *a1) {
  unsigned int result; // r0
  unsigned int v3; // r2

  result = 0;
  if ( *((_DWORD *)a1 + 10) != 0 )
  {
    v3 = *((_DWORD *)a1 + 834);
    result = 0;
    if ( v3 != 0 )
    {
      result = 1176 - *((_DWORD *)a1 + 72);
      if ( v3 < result )
        return *((_DWORD *)a1 + 834);
    }
  }
  return result;
}



int OGQUICDatagramSend(OGQUICConnection *a1, const void *a2, size_t a3) {
  int v5; // r1
  int result; // r0
  unsigned int v8; // r1
  unsigned int v9; // r0
  int v10; // r0
  unsigned int v11; // r1
  _DWORD *v12; // r6
  _DWORD *v13; // r5

  v5 = *((_DWORD *)a1 + 19);
  result = 0;
  if ( v5 == 1 && a3 != 0 )
  {
    v8 = 0;
    if ( *((_DWORD *)a1 + 10) != 0 )
    {
      v9 = *((_DWORD *)a1 + 834);
      v8 = 0;
      if ( v9 != 0 )
      {
        v8 = 1176 - *((_DWORD *)a1 + 72);
        if ( v9 < v8 )
          v8 = *((_DWORD *)a1 + 834);
      }
    }
    result = 0;
    if ( v8 >= a3 )
    {
      v10 = *((_DWORD *)a1 + 838);
      if ( v10 == 0 )
        goto LABEL_12;
      v11 = 0;
      do
      {
        v10 = *(_DWORD *)(v10 + 4);
        ++v11;
      }
      while ( v10 != 0 );
      result = 0;
      if ( v11 <= 0xFF )
      {
LABEL_12:
        v12 = malloc(a3 + 12);
        result = 0;
        if ( v12 != NULL )
        {
          *v12 = a3;
          v12[1] = 0;
          v13 = (char *)a1 + 3352;
          memcpy(v12 + 2, a2, a3);
          while ( *v13 != 0 )
            v13 = (_DWORD *)(*v13 + 4);
          *v13 = v12;
          return 1;
        }
      }
    }
  }
  return result;
}



size_t OGQUICDatagramReceive(OGQUICConnection *a1, void *a2, size_t a3) {
  unsigned int *v3; // r5
  unsigned int v5; // r2

  v3 = *((unsigned int **)a1 + 839);
  v5 = 0;
  if ( v3 != NULL )
  {
    *((_DWORD *)a1 + 839) = v3[1];
    --*((_DWORD *)a1 + 840);
    if ( *v3 < a3 )
      a3 = *v3;
    memcpy(a2, v3 + 2, a3);
    free(v3);
    return a3;
  }
  return v5;
}



int OGQUICBufferAppend(OGQUICBuffer *buffer, const void *a2, size_t a3) {
    void **a1 = (void **)buffer;

  int v6; // r1
  char *v7; // r2
  unsigned int v8; // r1
  void *v9; // r6
  bool v10; // cf
  void *v11; // r0

  v6 = 1;
  if ( a3 != 0 )
  {
    v7 = (char *)a1[1];
    v8 = (unsigned int)a1[2];
    if ( (unsigned int)&v7[a3] <= v8 )
    {
      v11 = *a1;
      goto LABEL_10;
    }
    if ( v8 == 0 )
      v8 = 1024;
    do
    {
      v9 = (void *)v8;
      v10 = v8 >= (unsigned int)&v7[a3];
      v8 *= 2;
    }
    while ( !v10 );
    v11 = realloc(*a1, (size_t)v9);
    v6 = 0;
    if ( v11 != NULL )
    {
      *a1 = v11;
      a1[2] = v9;
      v7 = (char *)a1[1];
LABEL_10:
      memcpy(&v7[(_DWORD)v11], a2, a3);
      v6 = 1;
      a1[1] = (char *)a1[1] + a3;
    }
  }
  return v6;
}



uint32_t OGQUICBufferConsume(OGQUICBuffer *a1, uint32_t a2) {
  unsigned int v4; // r1
  unsigned int result; // r0

  v4 = *((_DWORD *)a1 + 1);
  result = 0;
  if ( v4 > a2 )
  {
    memmove(*(void **)a1, (const void *)(*(_DWORD *)a1 + a2), v4 - a2);
    result = *((_DWORD *)a1 + 1) - a2;
  }
  *((_DWORD *)a1 + 1) = result;
  return result;
}



int OGQUICBufferFree(OGQUICBuffer *a1) {
  free(*(void **)a1);
  *((_DWORD *)a1 + 2) = 0;
  *((_DWORD *)a1 + 1) = 0;
  *(_DWORD *)a1 = 0;
  return 0;
}



uint8_t *OGQUICHKDFExtract(const void *a1, int a2, const uint8_t *a3, size_t a4, uint8_t *a5) {
  const EVP_MD *v9; // r0
  size_t n; // r6
  const uint8_t *v11; // r3
  unsigned int md_len; // [sp+Ch] [bp-18h] BYREF

  md_len = 32;
  v9 = (const EVP_MD *)EVP_sha256();
  n = a4;
  v11 = (const uint8_t *)ogquic_zero32;
  if ( a4 == 0 )
    n = 32;
  if ( a2 == 0 )
    a1 = ogquic_zero32;
  if ( a4 != 0 )
    v11 = a3;
  if ( a2 == 0 )
    a2 = 32;
  return HMAC(v9, a1, a2, v11, n, a5, &md_len);
}



int OGQUICHKDFExpandLabel(const void *a1, const char *a2, const void *a3, size_t a4, uint8_t *a5, uint32_t a6) {
  size_t v9; // r5
  _BYTE *v10; // r0
  size_t v11; // r5
  unsigned int v12; // r8
  uint8_t v13; // r10
  int v14; // r4
  void *v15; // r0
  size_t v16; // r4
  const EVP_MD *v17; // r0
  size_t v18; // r4
  size_t __n; // [sp+14h] [bp-470h]
  unsigned int md_len; // [sp+1Ch] [bp-468h] BYREF
  uint8_t __dst[548]; // [sp+20h] [bp-464h] BYREF
  uint8_t __src[32]; // [sp+244h] [bp-240h] BYREF
  _BYTE v25[3]; // [sp+264h] [bp-220h] BYREF
  _BYTE v26[6]; // [sp+267h] [bp-21Dh] BYREF
  _BYTE v27[3]; // [sp+26Dh] [bp-217h] BYREF

  v9 = strlen(a2);
  v25[0] = BYTE1(a6);
  v25[1] = a6;
  v25[2] = v9 + 6;
  memcpy(v26, "tls13 ", sizeof(v26));
  __memcpy_chk(v27, a2, v9, 506);
  v10 = &v25[v9];
  v11 = v9 + 10;
  v10[9] = a4;
  if ( a4 != 0 )
    memcpy(&v25[v11], a3, a4);
  if ( a6 != 0 )
  {
    v12 = 0;
    v13 = 1;
    __n = v11 + a4;
    do
    {
      v14 = 0;
      md_len = 32;
      if ( v13 >= 2u )
      {
        v14 = 32;
        memcpy(__dst, __src, 0x20u);
      }
      v15 = memcpy(&__dst[v14], v25, __n);
      v16 = v14 + __n;
      __dst[v16] = v13;
      v17 = (const EVP_MD *)EVP_sha256();
      HMAC(v17, a1, 32, __dst, v16 + 1, __src, &md_len);
      v18 = a6 - v12;
      if ( a6 - v12 >= 0x20 )
        v18 = 32;
      memcpy(&a5[v12], __src, v18);
      v12 += v18;
      ++v13;
    }
    while ( v12 < a6 );
  }
  return 0;
}



