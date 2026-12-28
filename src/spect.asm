; SPDX-License-Identifier: Apache-2.0
; 推論結果 -> 有声/無声の対数スペクトル (SPV, SPU)。末尾は呼出元のコードへ続く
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
