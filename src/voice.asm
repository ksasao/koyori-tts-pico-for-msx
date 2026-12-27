; SPDX-License-Identifier: Apache-2.0
; ============================================================================
;  発声器。帯域レベル -> 32分割スペクトル -> 余弦変換でパルス応答 -> 重畳加算
;  振幅は1オクターブ=16の対数で持ち、掛け算を足し算と指数表に置き換える
; ============================================================================
LOFS    equ 85                  ; レベルの基準 (音量)

SPECT:  ; --- 高さ: 前フレームとの平均 ---
        ld hl,(ACC+2)
        ld de,(F0S)
        sra h
        rr l
        sra d
        rr e
        add hl,de
        ld (F0S),hl
        ; --- 有声度 0..64 ---
        ld hl,ACC+4
        ld de,G0
        ld b,3
.g:     push bc
        ld c,(hl)
        inc l
        ld b,(hl)
        inc l
        push hl
        push de
        ld l,c
        ld h,b
        ld d,b
        ld e,c
        sra d
        rr e
        sra d
        rr e
        sra d
        rr e
        sra d
        rr e
        add hl,de
        ld de,2048
        add hl,de
        xor a
        bit 7,h
        jr nz,.g1
        add hl,hl
        add hl,hl
        ld a,h
        cp 64
        jr c,.g1
        ld a,64
.g1:    pop de
        ld (de),a
        inc de
        pop hl
        pop bc
        djnz .g
        ; --- 帯域レベル: 隣と 4:11:4 で混ぜて対数単位へ ---
        ld hl,ACC+10
        ld de,LEV
        ld b,19
.v:     push bc
        push de
        push hl
        ld e,(hl)
        inc l
        ld d,(hl)               ; DE=中央
        inc l
        ld a,b
        cp 1
        jr nz,.v1
        dec l
        dec l                   ; 上端は自分で代用
.v1:    ld c,(hl)
        inc l
        ld b,(hl)               ; BC=右
        pop hl
        push hl
        ld a,l
        cp (ACC+10)&255
        jr z,.v2
        dec l
        dec l
.v2:    ld a,(hl)
        inc l
        ld h,(hl)
        ld l,a
        add hl,bc
        push hl                 ; 左+右
        sra d
        rr e
        sra d
        rr e
        ld l,e
        ld h,d
        add hl,hl
        add hl,hl
        add hl,de
        add hl,hl
        add hl,de               ; x11/4
        pop bc
        add hl,bc
        sra h
        rr l
        ld e,l
        ld d,h
        sra d
        rr e
        sra d
        rr e
        add hl,de
        sra d
        rr e
        sra d
        rr e
        add hl,de               ; x1.3125
        add hl,hl               ; Cy=符号, H=値
        ld a,h
        jr c,.vn
        add a,LOFS
        jr nc,.vh
        ld a,250
        jr .vh
.vn:    add a,LOFS
        jr c,.vh
        xor a
.vh:    pop hl
        inc l
        inc l
        pop de
        ld (de),a
        inc e
        pop bc
        djnz .v
        ld a,(G0)               ; 有声時は基音付近を少し持ち上げる
        cp 32
        jr c,.nb
        ld hl,LEV
        ld de,BOOST
        ld b,4
.b:     ld a,(de)
        add a,(hl)
        ld (hl),a
        inc hl
        inc de
        djnz .b
.nb:    ; --- 32ビンへ補間し、有声/無声に振り分ける ---
        ld ix,BINT
        ld b,32
.k:     push bc
        ld a,(ix+0)
        add a,LEV&255
        ld l,a
        ld h,LEV/256
        ld c,(hl)
        inc l
        ld e,(hl)
        ld a,(ix+1)
        call LERP
        push af
        ld a,(ix+2)
        ld hl,G0
        add a,l
        ld l,a
        ld a,0
        adc a,h
        ld h,a
        ld c,(hl)
        inc hl
        ld e,(hl)
        ld a,(ix+3)
        call LERP               ; A=有声度
        ld e,a
        ld d,0
        ld hl,LGT
        add hl,de
        ld b,(hl)               ; -log(g)
        ld a,64
        sub e
        ld e,a
        ld hl,LGT
        add hl,de
        ld c,(hl)               ; -log(1-g)
        pop de                  ; D=レベル
        ld a,(ix+4)
        add a,SPV&255
        ld l,a
        ld h,SPV/256
        ld a,d
        sub b
        jr nc,.k1
        xor a
.k1:    ld (hl),a
        ld a,l
        add a,32
        ld l,a
        ld a,d
        sub c
        jr nc,.k2
        xor a
.k2:    sub 14                  ; 雑音源の相対音量
        jr nc,.k3
        xor a
.k3:    ld (hl),a
        ld de,5
        add ix,de
        pop bc
        djnz .k
        ; 125Hzは弱め、4kHzは半分
        ld hl,SPV
        ld c,11
        call LSUB
        ld hl,SPV+31
        ld c,16
        call LSUB
        ld hl,SPU
        ld c,11
        call LSUB
        ld hl,SPU+31
        ld c,16
        call LSUB
        ; --- 余弦変換 ---
        xor a
        ld (MAXL),a
        ld hl,SPV
        inc a
        ld (NSTEP),a
        call RESP
        ld (VOK),a
        or a
        jr z,.u
        ld hl,WAVV              ; 整数位相: rb[|2(i-28)|]
        ld a,56
        call MKWAV
        ld hl,WAVH              ; 半サンプル遅れ: rb[|2(i-28)-1|]
        ld a,57
        call MKWAV
.u:     ld hl,SPU
        ld a,2
        ld (NSTEP),a
        call RESP
        ld (UOK),a
        or a
        ret z
        ld hl,WAVU
        ld a,56
; HL=出力 A=最初の番号: 番号を2ずつ減らし、折り返して57個
MKWAV:  ld b,57
        ld d,RB/256
.l:     push af
        bit 7,a
        jr z,.p
        neg
.p:     cp 57
        jr c,.r
        xor a                   ; 範囲外は0
        ld (hl),a
        inc h
        ld (hl),a
        jr .z
.r:     add a,RB&255
        ld e,a
        ld a,(de)
        ld (hl),a
        inc d
        inc h
        ld a,(de)
        ld (hl),a
        dec d
.z:     dec h
        inc l
        pop af
        sub 2
        djnz .l
        ret
BOOST:  db 2,5,4,1
LSUB:   ld a,(hl)
        sub c
        jr nc,.s
        xor a
.s:     ld (hl),a
        ret
; A = (C*(16-A) + E*A) / 16
LERP:   ld b,a
        ld a,e
        sub c
        ld e,a
        sbc a,a
        ld d,a                  ; DE=差
        ld h,c
        ld l,0
        srl h
        rr l
        srl h
        rr l
        srl h
        rr l
        srl h
        rr l                    ; HL=C*16
        bit 0,b
        jr z,.a
        add hl,de
.a:     sla e
        rl d
        bit 1,b
        jr z,.b
        add hl,de
.b:     sla e
        rl d
        bit 2,b
        jr z,.c
        add hl,de
.c:     sla e
        rl d
        bit 3,b
        jr z,.d
        add hl,de
.d:     add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld a,h
        ret

; HL=スペクトル(32) -> RB[0..56] (半サンプル刻みの片側応答)。A=0なら無音
RESP:   ld (SRCP),hl
        ld b,32
        xor a
.m:     cp (hl)
        jr nc,.m1
        ld a,(hl)
.m1:    inc l
        djnz .m
        ld c,a                  ; 有声成分より24dB以上小さい雑音は省く
        ld a,(MAXL)
        sub 64
        jr c,.m2
        cp c
        ld a,0
        ret nc
.m2:    ld a,c
        ld (MAXL),a
        rrca                    ; 正規化: 最大のオクターブを一番上へ
        rrca
        rrca
        rrca
        and 15
        ld c,a
        ld a,15
        sub c
        ld (SHFT),a
        cp 14
        ld a,0
        ret nc
        ld a,(SHFT)
        add a,a
        add a,a
        add a,a
        add a,a
        ld c,a
        ld hl,(SRCP)
        ld b,32
.a:     ld a,(hl)
        add a,c
        ld (hl),a
        inc l
        djnz .a
        exx
        ld b,0
        exx
        ; 段A: n=0..8  Q(8,16,24,32) ± P(4,12,20,28)
        xor a
.sa:    ld (NCNT),a
        add a,a
        add a,a
        ld l,a                  ; 4n
        add a,a
        ld (DSTP),a             ; 8n
        ld ixl,a
        ld a,(SRCP)
        add a,24
        ld e,a
        call SUM4
        push hl
        ld a,(DSTP)
        ld l,a
        ld ixl,a
        ld a,(SRCP)
        add a,28
        ld e,a
        call SUM4
        pop de
        ld a,(NCNT)             ; EB[n]=Q+P  EB[16-n]=Q-P
        ld c,16
        call BUTTER
        ld a,(NSTEP)
        ld c,a
        ld a,(NCNT)
        add a,c
        cp 9
        jr c,.sa
        ; 段B: n=0..16  (2,6,..30)
        xor a
.sb:    ld (NCNT),a
        add a,a
        ld l,a
        add a,a
        ld ixl,a
        ld a,(SRCP)
        add a,16
        ld e,a
        call SUM8
        ex de,hl
        ld a,(NCNT)
        call GETEB
        ld a,(NCNT)
        ld c,32
        call BUTTER
        ld a,(NSTEP)
        ld c,a
        ld a,(NCNT)
        add a,c
        cp 17
        jr c,.sb
        ; 段C: n=0..32  奇数ビン
        xor a
.sc:    ld (NCNT),a
        ld l,a
        add a,a
        ld ixl,a
        ld a,(SRCP)
        ld e,a
        call SUM16
        ex de,hl
        ld a,(NCNT)
        call GETEB              ; HL=偶 DE=奇
        push hl
        push de
        add hl,de
        ld a,(NCNT)
        call PUTRB
        pop de
        pop hl
        or a
        sbc hl,de
        ld a,(NCNT)
        neg
        add a,64
        cp 57
        call c,PUTRB
        ld a,(NSTEP)
        ld c,a
        ld a,(NCNT)
        add a,c
        cp 33
        jr c,.sc
        ld a,1
        ret

GETEB:  add a,a
        add a,EB&255
        ld l,a
        ld h,EB/256
        ld a,(hl)
        inc l
        ld h,(hl)
        ld l,a
        ret
; HL=S DE=D: EB[A]=S+D, EB[C-A]=S-D
BUTTER: push hl
        push de
        push af
        add hl,de
        call .put
        pop af
        neg
        add a,c
        pop de
        pop hl
        or a
        sbc hl,de
.put:   ex de,hl
        add a,a
        add a,EB&255
        ld l,a
        ld h,EB/256
        ld (hl),e
        inc l
        ld (hl),d
        ret
; RB[A] = HL >> (SHFT-4)、端は半分に
PUTRB:  ld c,a
        ld a,(SHFT)
        sub 4
        jr z,.ok
        jr c,.up
        ld b,a
.s:     sra h
        rr l
        djnz .s
        jr .ok
.up:    add hl,hl
        inc a
        jr nz,.up
.ok:    ld a,c
        cp 48
        jr c,.w
        sra h
        rr l
.w:     ex de,hl
        add a,RB&255
        ld l,a
        ld h,RB/256
        ld (hl),e
        inc h
        ld (hl),d
        ret

; スペクトル位置E から, 角度L, 角度増分IXL で n個の Σ 振幅*cos -> HL
SUM16:  exx
        ld hl,0-128*16
        exx
        ld d,SPV/256
        ld h,LCOS/256
        rept 8
        ld a,(de)
        inc e
        add a,(hl)
        jr c,$+3
        xor a
        ld c,a
        inc h
        ld b,(hl)
        dec h
        ld a,(bc)
        exx
        ld c,a
        add hl,bc
        exx
        ld a,l
        add a,ixl
        ld l,a
        endm
        jr SUM8B
SUM8:   exx
        ld hl,0-128*8
        exx
        ld d,SPV/256
        ld h,LCOS/256
SUM8B:
        rept 4
        ld a,(de)
        inc e
        add a,(hl)
        jr c,$+3
        xor a
        ld c,a
        inc h
        ld b,(hl)
        dec h
        ld a,(bc)
        exx
        ld c,a
        add hl,bc
        exx
        ld a,l
        add a,ixl
        ld l,a
        endm
        jr SUM4B
SUM4:   exx
        ld hl,0-128*4
        exx
        ld d,SPV/256
        ld h,LCOS/256
SUM4B:
        rept 4
        ld a,(de)
        inc e
        add a,(hl)
        jr c,$+3
        xor a
        ld c,a
        inc h
        ld b,(hl)
        dec h
        ld a,(bc)
        exx
        ld c,a
        add hl,bc
        exx
        ld a,l
        add a,ixl
        ld l,a
        endm
        exx
        push hl
        exx
        pop hl
        ret

; ------------------------------------ 1フレーム(128サンプル)分の重畳加算 ----
OLA:    ; 周期を引く
        ld hl,(F0S)             ; >>7
        add hl,hl
        ld c,h
        ld a,(F0S+1)
        rla
        sbc a,a
        ld b,a
        ld hl,0-PMIN
        add hl,bc
        bit 7,h
        jr z,.p1
        ld hl,0
.p1:    ld de,PMAX-PMIN
        push hl
        or a
        sbc hl,de
        pop hl
        jr c,.p2
        ex de,hl
.p2:    add hl,hl
        ld de,PERT
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)               ; DE=周期 Q8
        ld hl,(PPH)
.v:     bit 7,h
        jr nz,.vd
        push hl
        push de
        ld a,(VOK)
        or a
        jr z,.vs
        ld de,64                ; 半サンプル単位に丸める
        add hl,de
        ld de,WAVV
        bit 7,l
        jr z,.v0
        ld de,WAVH
.v0:    ld a,(RBASE)
        add a,h
        ld l,a
        call ADDW
.vs:    pop de
        pop hl
        add hl,de
        jr .v
.vd:    res 7,h
        ld (PPH),hl
        ; 無声: 8サンプルに1本、位置と符号が乱数のパルス
        ld a,(UOK)
        or a
        ret z
        ld b,16
        ld a,(RBASE)
        ld c,a
.n:     push bc
        ld hl,(RNG)             ; xorshift
        ld a,h
        rra
        ld a,l
        rra
        xor h
        ld h,a
        ld a,l
        rra
        ld a,h
        rra
        xor l
        ld l,a
        xor h
        ld h,a
        ld (RNG),hl
        ld de,WAVU
        ld a,h
        and 7
        add a,c
        bit 5,h
        ld l,a
        push af
        call z,ADDW
        pop af
        call nz,SUBW
        pop bc
        ld a,c
        add a,8
        ld c,a
        djnz .n
        ret

; RING[L..] += (DE) 57個 (16bit)
ADDW:   ld h,RING/256
        ld b,57
.l:     ld a,(de)
        add a,(hl)
        ld (hl),a
        inc d
        inc h
        ld a,(de)
        adc a,(hl)
        ld (hl),a
        dec d
        dec h
        inc e
        inc l
        djnz .l
        ret
SUBW:   ld h,RING/256
        ld b,57
.l:     ld a,(de)
        ld c,a
        ld a,(hl)
        sub c
        ld (hl),a
        inc d
        inc h
        ld a,(de)
        ld c,a
        ld a,(hl)
        sbc a,c
        ld (hl),a
        dec d
        dec h
        inc e
        inc l
        djnz .l
        ret
