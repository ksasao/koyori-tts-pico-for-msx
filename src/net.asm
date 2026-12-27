; SPDX-License-Identifier: Apache-2.0
; ============================================================================
;  ニューラルネット推論。重みは4bitのまま、入力値ごとに16通りの積を表にして足す
; ============================================================================
; DE=x (16bit) -> TT[w] = (w-8)*x
MKTAB:  ld l,e
        ld h,d
        add hl,hl
        add hl,hl
        add hl,hl
        xor a
        sub l
        ld l,a
        sbc a,a
        sub h
        ld h,a
        ld (TT),hl
        add hl,de
        ld (TT+2),hl
        add hl,de
        ld (TT+4),hl
        add hl,de
        ld (TT+6),hl
        add hl,de
        ld (TT+8),hl
        add hl,de
        ld (TT+10),hl
        add hl,de
        ld (TT+12),hl
        add hl,de
        ld (TT+14),hl
        add hl,de
        ld (TT+16),hl
        add hl,de
        ld (TT+18),hl
        add hl,de
        ld (TT+20),hl
        add hl,de
        ld (TT+22),hl
        add hl,de
        ld (TT+24),hl
        add hl,de
        ld (TT+26),hl
        add hl,de
        ld (TT+28),hl
        add hl,de
        ld (TT+30),hl
        ret

; 1列分の積和: HL=累算器(ページ内) DE=重み B=TT/256。入口で行数が決まる
COL24:
        rept 8
        ld a,(de)
        inc de
        ld c,a
        ld a,(bc)
        add a,(hl)
        ld (hl),a
        inc l
        inc c
        ld a,(bc)
        adc a,(hl)
        ld (hl),a
        inc l
        endm
COL16:
        rept 10
        ld a,(de)
        inc de
        ld c,a
        ld a,(bc)
        add a,(hl)
        ld (hl),a
        inc l
        inc c
        ld a,(bc)
        adc a,(hl)
        ld (hl),a
        inc l
        endm
COL6:
        rept 4
        ld a,(de)
        inc de
        ld c,a
        ld a,(bc)
        add a,(hl)
        ld (hl),a
        inc l
        inc c
        ld a,(bc)
        adc a,(hl)
        ld (hl),a
        inc l
        endm
COL2:
        rept 2
        ld a,(de)
        inc de
        ld c,a
        ld a,(bc)
        add a,(hl)
        ld (hl),a
        inc l
        inc c
        ld a,(bc)
        adc a,(hl)
        ld (hl),a
        inc l
        endm
        ret

; A列の積和: IX=入力ベクトル (WPTR)=重み (APTR)=累算器 IY=COLn
MATCOL: push af
        ld e,(ix+0)
        ld d,(ix+1)
        inc ix
        inc ix
        call MKTAB
        ld de,(WPTR)
        call COLGO
        ld (WPTR),de
        pop af
        dec a
        jr nz,MATCOL
        ret
COLGO:  ld hl,(APTR)
        ld b,TT/256
        jp (iy)

; HL=累算器 -> A=tanh表[HL>>5]  (C=表のページ)。HL破壊
TANH:   ld a,h
        add a,16
        cp 32
        jr nc,.sat
        add hl,hl
        add hl,hl
        add hl,hl
        ld l,h
        ld h,c
        ld a,(hl)
        ret
.sat:   ld a,h
        rlca
        sbc a,a
        xor 7Fh
        ld l,a
        ld h,c
        ld a,(hl)
        ret

; 表の先頭 HL から PHS 番目 (B=0) / 63-PHS 番目の16bit値 -> DE
WTABH:  ld a,(PHS)
        xor 63
        jr WT1
WTAB:   ld a,(PHS)
WT1:    add a,a
        ld e,a
        ld d,0
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        ret

; 位相 (PHS) での推論 -> ACC[0..23]
NET:    ld hl,SACC
        ld de,ACC
        ld bc,32
        ldir
        ; 前後の音素埋め込みを位相に応じて混ぜる
        ld hl,TKL
        call WTAB
        call MKTAB
        ld hl,(EPL)
        ld de,CTX
        call CTX6
        push de
        ld hl,TKL
        call WTABH
        call MKTAB
        pop de
        ld hl,(EPR)
        call CTX6
        ld hl,TAL
        call WTAB
        ld hl,(EPL)
        call EMBCOL
        ld hl,TAL
        call WTABH
        ld hl,(EPR)
        call EMBCOL
        ld hl,TA0
        call WTAB
        ld hl,(EPM)
        call EMBCOL
        ; 第1層
        ld hl,ACC
        ld (APTR),hl
        ld hl,WW
        ld (WPTR),hl
        ld ix,CTX
        ld iy,COL16
        ld a,12
        call MATCOL
        ld a,(PHS)              ; 位相 Q7 = (2p-63)*2
        add a,a
        sub 63
        ld l,a
        rla
        sbc a,a
        ld h,a
        add hl,hl
        ex de,hl
        call COL1
        ld a,(PHS)
        call LCOL
        ld a,(PHS)
        xor 63
        call LCOL
        ld hl,ACC
        ld de,U
        ld b,16
.t1:    push bc
        ld c,(hl)
        inc l
        ld b,(hl)
        inc l
        push hl
        ld l,c
        ld h,b
        ld c,TANH1/256
        call TANH
        ld (de),a
        inc e
        rla
        sbc a,a
        ld (de),a
        inc e
        pop hl
        pop bc
        djnz .t1
        ; 同じ重みの残差層を4回
        ld b,4
.pass:  push bc
        ld hl,CC
        ld de,ACC
        ld bc,32
        ldir
        ld hl,WR
        ld (WPTR),hl
        ld ix,U
        ld a,16
        call MATCOL
        ld hl,ACC
        ld de,U
        ld b,16
.t2:    push bc
        ld c,(hl)
        inc l
        ld b,(hl)
        inc l
        push hl
        ld l,c
        ld h,b
        ld c,TANH2/256
        call TANH
        ld c,a
        rla
        sbc a,a
        ld b,a
        ld a,(de)
        add a,c
        ld (de),a
        inc e
        ld a,(de)
        adc a,b
        ld (de),a
        inc e
        pop hl
        pop bc
        djnz .t2
        pop bc
        djnz .pass
        ; 出力層
        ld hl,CZ
        ld de,ACC
        ld bc,48
        ldir
        ld hl,WO
        ld (WPTR),hl
        ld ix,U
        ld iy,COL24
        ld a,16
        call MATCOL
        ; 韻律 (長さ・高さ) の補正
        ld hl,SPAC
        ld de,PAC
        ld bc,12
        ldir
        ld a,(PHS)              ; 位相 Q8
        add a,a
        sub 63
        ld l,a
        rla
        sbc a,a
        ld h,a
        add hl,hl
        add hl,hl
        ex de,hl
        call MKTAB
        ld de,WP+23*6
        ld hl,PAC
        ld b,TT/256
        call COL6
        ld hl,WT
        ld (WPTR),hl
        ld hl,PAC
        ld iy,COL2
        ld b,6
.p:     push bc
        ld e,(hl)
        inc l
        ld d,(hl)
        inc l
        push hl
        ex de,hl
        ld c,TANHP/256
        call TANH
        ld l,a                  ; x TMUL (=11)
        rla
        sbc a,a
        ld h,a
        ld e,l
        ld d,h
        add hl,hl
        add hl,hl
        add hl,de
        add hl,hl
        add hl,de
        ex de,hl
        call COL1
        pop hl
        pop bc
        djnz .p
        ret

LCOL:   ld l,a
        ld h,0
        ld de,TL
        add hl,de
        ld e,(hl)
        ld d,0
COL1:   call MKTAB              ; 1列だけ
        ld de,(WPTR)
        call COLGO
        ld (WPTR),de
        ret
EMBCOL: push hl
        call MKTAB
        pop de
        ld hl,ACC
        ld b,TT/256
        jp COL16
; 埋め込み6個 x 係数 (TT) >> 4 -> (DE)
CTX6:   ld b,6
.l:     push bc
        ld c,(hl)
        inc hl
        push hl
        ld h,TT/256
        ld l,c
        ld a,(hl)
        inc l
        ld h,(hl)
        ld l,a
        rept 4
        sra h
        rr l
        endm
        ex de,hl
        ld (hl),e
        inc l
        ld (hl),d
        inc l
        ex de,hl
        pop hl
        pop bc
        djnz .l
        ret

; ---------------------------------------- 音素 (PIDX) の文脈特徴を用意する ----
SETPH:  ld a,(PIDX)
        ld l,a
        ld h,PH/256
        ld c,(hl)               ; C=自分
        ld b,pPAU
        or a
        jr z,.l0
        dec l
        ld b,(hl)               ; B=左
        inc l
.l0:    ld d,pPAU
        inc a
        push hl
        ld hl,NPH
        cp (hl)
        pop hl
        jr nc,.r0
        inc l
        ld d,(hl)               ; D=右
.r0:    push de
        push bc
        ld a,b
        call EADR
        ld (EPL),hl
        pop bc
        push bc
        ld a,c
        call EADR
        ld (EPM),hl
        pop bc
        pop de
        push de
        push bc
        ld a,d
        call EADR
        ld (EPR),hl
        ld de,FEAT
        ld hl,(EPL)
        call EF3
        ld hl,(EPM)
        call EF3
        ld hl,(EPR)
        call EF3
        push de
        pop ix                  ; IX=特徴の書込先
        ; 前後の無音までの距離
        ld a,(PIDX)
        ld l,a
        ld h,PH/256
        ld b,0
.a:     inc b
        ld a,l
        or a
        jr z,.a1
        dec l
        ld a,(hl)
        cp pPAU
        jr nz,.a
.a1:    ld a,(PIDX)
        ld l,a
        ld a,(NPH)
        ld e,a
        ld c,0
.b:     inc c
        inc l
        ld a,l
        cp e
        jr nc,.b1
        ld a,(hl)
        cp pPAU
        jr nz,.b
.b1:    push bc
        ld a,b
        add a,c
        ld c,a
        ld h,b
        call FRAC               ; 句の中の位置
        ld a,(NPH)
        ld c,a
        ld a,(PIDX)
        ld h,a
        call FRAC               ; 文の中の位置
        pop bc
        ld a,b
        call EDGE
        ld a,c
        call EDGE
        ld a,(PIDX)
        ld l,a
        ld h,FL/256
        ld c,(hl)
        ld b,6
.fl:    srl c
        call FBIT
        djnz .fl
        pop bc                  ; B=左 C=自分
        pop de                  ; D=右
        ld a,c
        call ISVOW
        push af
        call FBIT               ; 母音か
        ld a,c
        cp pI
        jr z,.dv
        cp pU
        jr nz,.nd
.dv:    ld a,b
        call ISVL
        jr nc,.nd
        ld a,d
        call ISVL
.nd2:   call FBIT               ; 無声化
        jr .q
.nd:    or a
        jr .nd2
.q:     pop af
        jr nc,.nv
        ld a,b
        cp c
        scf
        jr z,.e1
        or a
.e1:    call FBIT
        ld a,d
        cp c
        scf
        jr z,.e2
        or a
.e2:    call FBIT
        jr .st
.nv:    call FBIT
        or a
        call FBIT
.st:    ; 位相によらない部分和を先に計算
        ld hl,CQ
        ld de,SPAC
        ld bc,12
        ldir
        ld hl,SPAC
        ld (APTR),hl
        ld hl,WP
        ld (WPTR),hl
        ld ix,FEAT
        ld iy,COL6
        ld a,23
        call MATCOL
        ld hl,CB
        ld de,SACC
        ld bc,32
        ldir
        ld de,128
        call MKTAB
        ld a,(FEAT+19*2+1)
        ld de,WW+15*16
        call .add
        ld a,(FEAT+20*2+1)
        ld de,WW+16*16
        call .add
        ld a,(FEAT+13*2+1)
        ld de,WW+17*16
.add:   or a
        ret z
        ld hl,SACC
        ld b,TT/256
        jp COL16

EADR:   ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,EMB
        add hl,de
        ret
EF3:    ld b,3
.l:     push hl
        ld l,(hl)
        ld h,0
        ld a,EF&255
        add a,l
        ld l,a
        ld a,EF/256
        adc a,h
        ld h,a
        ld a,(hl)
        ld (de),a
        inc hl
        inc de
        ld a,(hl)
        ld (de),a
        inc de
        pop hl
        inc hl
        djnz .l
        ret
; 512*H/C-256
FRAC:   ld l,0
        call DIV8
        add hl,hl
        dec h
FPUT:   ld (ix+0),l
        ld (ix+1),h
        inc ix
        inc ix
        ret
; 端からの距離 A (1..): max(0,1-(A-1)/5)
EDGE:   ld hl,0
        cp 6
        jr nc,FPUT
        push de
        ld e,a
        ld d,0
        ld hl,EDGT-1
        add hl,de
        ld e,(hl)
        ex de,hl
        ld h,0
        pop de
        cp 1
        jr nz,FPUT
        inc h                   ; 256
        jr FPUT
EDGT:   db 0,205,154,102,51
FBIT:   ld hl,0
        jr nc,FPUT
        inc h
        jr FPUT
ISVOW:  cp pA
        jr z,.y
        cp pI
        jr z,.y
        cp pU
        jr z,.y
        cp pE
        jr z,.y
        cp pO
        jr z,.y
        or a
        ret
.y:     scf
        ret
; 無声子音または無音か
ISVL:   push hl
        push bc
        ld hl,VLTAB
        ld bc,14
        cpir
        pop bc
        pop hl
        scf
        ret z
        or a
        ret
VLTAB:  db 1,5,8,11,12,15,16,22,23,24,27,28,29,30
