; SPDX-License-Identifier: Apache-2.0
; スペクトル計算の補助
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

