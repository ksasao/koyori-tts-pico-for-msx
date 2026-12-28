; SPDX-License-Identifier: Apache-2.0
; ============================================================================
;  発声器。帯域レベル -> 32分割スペクトル -> 余弦変換でパルス応答 -> 重畳加算
;  振幅は1オクターブ=16の対数で持ち、掛け算を足し算と指数表に置き換える
; ============================================================================
        include "spect.asm"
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
        include "lerp.asm"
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

        include "cossum.asm"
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
