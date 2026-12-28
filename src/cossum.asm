; SPDX-License-Identifier: Apache-2.0
; 余弦変換の部品: 対数の足し算と指数表で 振幅 x cos の和を求める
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

