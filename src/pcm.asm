; SPDX-License-Identifier: Apache-2.0
; ============================================================================
;  4bit適応差分での一時保存と、PSG 3音量を使った8kHz再生
; ============================================================================
ENCODE: ld a,(RBASE)
        ld e,a
        xor 128
        ld (RBASE),a
        ld d,RING/256
        ld hl,(PRED)            ; L=PRED H=STAT
        ld b,h
        ld c,l
        ld ix,(AP)
        ld iyl,64
.l:     call .one
        ld iyh,a
        call .one
        add a,a
        add a,a
        add a,a
        add a,a
        or iyh
        ld (ix+0),a
        inc ix
        dec iyl
        jr nz,.l
        ld l,c
        ld h,b
        ld (PRED),hl
        ld (AP),ix
        ret
; B=状態 C=予測値 (DE)=標本 -> A=符号4bit
.one:   ex de,hl                ; 16bit(小数4bit) -> 0..255 に丸めて制限
        ld e,(hl)
        ld (hl),0
        inc h
        ld d,(hl)
        ld (hl),0
        dec h
        inc l
        ex de,hl
        ld a,l
        add a,8
        ld l,a
        ld a,h
        adc a,8
        cp 16
        jr c,.in
        rlca                    ; 範囲外: 負なら0, 正なら255
        ccf
        sbc a,a
        jr .cl
.in:    ld h,a
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld a,h
.cl:    sub c
        ld l,b
        jr c,.neg
        ld h,THR/256
        call .find
        ld h,DELP/256
.pl:    ld a,c
        add a,(hl)
        jr nc,.done
        ld a,l                  ; あふれるなら小さい符号へ
        and 7
        jr z,.nl                ; 最小でもあふれるなら逆向き
        dec l
        jr .pl
.done:  ld c,a
        ld h,NEXT/256
        ld b,(hl)
        ld a,l
        and 7
        ret
.neg:   neg
        ld h,THR/256
        call .find
        ld h,DELP/256
.nl:    ld a,c
        sub (hl)
        jr nc,.nd
        ld a,l
        and 7
        jr z,.pl
        dec l
        jr .nl
.nd:    ld c,a
        ld h,NEXT/256
        ld b,(hl)
        ld a,l
        and 7
        or 8
        ret
.find:
        rept 7
        inc l
        cp (hl)
        jr c,.fd
        endm
        ret
.fd:    dec l
        ret

; AST..AP を再生。割り込みは止める。1標本=447クロック (約8kHz)。
; 標本の間に中点を補い、約16kHzで出力して階段状の波形による高域の雑音を減らす
; (速さのため PSG3 の中身を4か所に展開してある)
; 表: DE=データ B=状態 C=予測値 IX=残り / 裏: C=0A1h
; 3つの音量は先にレジスタへ読み、続けて書いて途中の組合せが鳴る時間を短くする
PLAY:   ld hl,(AP)
        ld de,(AST)
        or a
        sbc hl,de
        ret z
        push hl
        pop ix
        di
        ld a,7
        out (0A0h),a
        ld a,0BFh               ; トーンもノイズも止め、音量だけで波形を作る
        out (0A1h),a
        exx
        ld c,0A1h
        exx
        ld bc,8000h             ; 無音の基準電圧まで静かに上げる
.up:    call RAMP
        inc c
        djnz .up                ; 終わると B=0 (状態) C=128 (予測値)
.loop:  ld a,(de)               ; --- 下位ニブル ---
        and 15
        or b
        ld l,a
        ld h,DECL/256
        ld a,(hl)
        inc h
        ld b,(hl)
        add a,c
        ld l,a
        add a,c
        rra                     ; 前の値との中点
        ld c,l
        exx
        ld l,a
        ld h,VOLA/256
        ld d,(hl)
        inc h
        ld e,(hl)
        inc h
        ld h,(hl)
        ld a,8
        out (0A0h),a
        out (c),d
        inc a
        out (0A0h),a
        out (c),e
        inc a
        out (0A0h),a
        out (c),h
        exx
        rept 2                  ; 時間合わせ
        ld a,(hl)
        endm
        rept 7
        nop
        endm
        ld a,c
        exx
        ld l,a
        ld h,VOLA/256
        ld d,(hl)
        inc h
        ld e,(hl)
        inc h
        ld h,(hl)
        ld a,8
        out (0A0h),a
        out (c),d
        inc a
        out (0A0h),a
        out (c),e
        inc a
        out (0A0h),a
        out (c),h
        exx
        ld a,(de)               ; --- 上位ニブル ---
        and 0F0h
        or b
        ld l,a
        ld h,DECH/256
        ld a,(hl)
        inc h
        ld b,(hl)
        add a,c
        ld l,a
        add a,c
        rra
        ld c,l
        exx
        ld l,a
        ld h,VOLA/256
        ld d,(hl)
        inc h
        ld e,(hl)
        inc h
        ld h,(hl)
        ld a,8
        out (0A0h),a
        out (c),d
        inc a
        out (0A0h),a
        out (c),e
        inc a
        out (0A0h),a
        out (c),h
        exx
        inc de
        dec ix
        ld a,ixl
        or ixh
        jp z,.dn
        ld a,c
        exx
        ld l,a
        ld h,VOLA/256
        ld d,(hl)
        inc h
        ld e,(hl)
        inc h
        ld h,(hl)
        ld a,8
        out (0A0h),a
        out (c),d
        inc a
        out (0A0h),a
        out (c),e
        inc a
        out (0A0h),a
        out (c),h
        exx
        jp .loop
.dn:    call RAMP
        ld a,c
        or a
        jr z,.e
        dec c
        jr .dn
.e:     ei
PSGOFF: ld hl,0800h
        ld b,3
.o:     ld a,h
        call PSGW
        inc h
        djnz .o
        ld a,7
        ld l,0B8h
PSGW:   di
        out (0A0h),a
        ld a,l
        out (0A1h),a
        ei
        ret
; A=出力値
PSG3:   exx
        ld l,a
        ld h,VOLA/256
        ld d,(hl)
        inc h
        ld e,(hl)
        inc h
        ld h,(hl)
        ld a,8
        out (0A0h),a
        out (c),d
        inc a
        out (0A0h),a
        out (c),e
        inc a
        out (0A0h),a
        out (c),h
        exx
        ret
RAMP:   ld a,c
        call PSG3
        ld a,30
.r:     dec a
        jr nz,.r
        ret
