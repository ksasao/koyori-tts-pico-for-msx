; SPDX-License-Identifier: Apache-2.0
; ============================================================================
;  KOYORI-TTS Pico for MSX    CALL SAY("...")   16KB ROMカートリッジ
;  Koyori-TTS Pico (Apache-2.0, Copyright 2026 yossy and contributors) の
;  推論・発声処理をZ80固定小数点に作り直したもの。変更点は README.md を参照。
; ============================================================================
CALBAS  equ 0159h
BREAKX  equ 00B7h
FRMEVL  equ 4C64h
FRESTR  equ 67D0h
ERRHND  equ 406Fh
VALTYP  equ 0F663h
STREND  equ 0F6C6h
PROCNM  equ 0FD89h

; ---- ワークエリア (BASICの空き領域を CALL SAY の間だけ借りる) ----
WORK    equ 0D000h
PH      equ WORK            ; 音素番号
FL      equ WORK+100h       ; アクセント等のフラグ
DU      equ WORK+200h       ; 音素長 (5.33ms単位)
RING    equ WORK+300h       ; 波形重畳用リングバッファ 256 x 16bit (下位/上位ページ, 小数4bit)
TT      equ WORK+500h       ; 4bit重み x 値 の積テーブル
ACC     equ TT+32           ; 出力層 24 x 16bit
U       equ ACC+48          ; 隠れ層 16 x 16bit
CTX     equ U+32            ; 文脈入力 12 x 16bit
PAC     equ CTX+24          ; 韻律 6 x 16bit
LEV     equ PAC+12          ; 帯域レベル 19
SPV     equ LEV+20          ; 有声スペクトル 32
SPU     equ SPV+32          ; 無声スペクトル 32
WORK2   equ WORK+600h
FEAT    equ WORK2           ; 韻律特徴 23 x 16bit
SACC    equ FEAT+46         ; 音素ごとに不変の部分和 (第1層)
SPAC    equ SACC+32         ; 同 (韻律)
EB      equ SPAC+12         ; DCT作業 33 x 16bit
VARS    equ EB+66
WPTR    equ VARS
APTR    equ VARS+2
EPL     equ VARS+4
EPM     equ VARS+6
EPR     equ VARS+8
NPH     equ VARS+10         ; 音素数
PIDX    equ VARS+11         ; 処理中の音素
HOPJ    equ VARS+12         ; 音素内の位置
PHS     equ VARS+13         ; 位相 0..63
G0      equ VARS+14         ; 有声度 3帯域
MAXL    equ VARS+17
SHFT    equ VARS+18
NSTEP   equ VARS+19
DSTP    equ VARS+20
F0S     equ VARS+22
PPH     equ VARS+24         ; 声帯パルス位相 Q8
RBASE   equ VARS+26
RNG     equ VARS+27
AST     equ VARS+29         ; 音声バッファ先頭
AP      equ VARS+31         ; 書込位置
PRED    equ VARS+33
STAT    equ VARS+34
SRCP    equ VARS+35
NCNT    equ VARS+37
MORA    equ VARS+38
TOPM    equ VARS+39
PHR0    equ VARS+40
GOPEN   equ VARS+41
LASTV   equ VARS+42
CONS    equ VARS+43
VOWL    equ VARS+44
SLEN    equ VARS+45
SPTR    equ VARS+46
VOK     equ VARS+48
UOK     equ VARS+49
ESP     equ VARS+50
WAVV    equ WORK+700h       ; 声帯パルス応答 (整数位相 57, 半サンプル位相 57)
WAVH    equ WAVV+57
WAVU    equ WAVH+57
RB      equ WAVU+57         ; 片側応答 57 (いずれも上位バイトは次のページ)
ACCP    equ WORK+900h        ; 直前/次フレームの推論結果 (間引き補間用)
ACCN    equ ACCP+48
PRVOK   equ ACCN+48
SKIPF   equ PRVOK+1
WEND    equ WORK+970h

NONE    equ 255
pN      equ 0
pPAU    equ 1
pA      equ 2
pI      equ 13
pU      equ 31
pE      equ 7
pO      equ 21

        org 4000h
        db "AB"
        dw 0,STMT,0,0,0,0,0

; ---------------------------------------------------------------- CALL文 ----
STMT:   push hl
        ld hl,PROCNM
        ld de,NAME
.c:     ld a,(de)
        cp (hl)
        jr nz,.no
        inc hl
        inc de
        or a
        jr nz,.c
        pop hl
        call SKIPSP
        cp "("
        jp nz,SYNERR
        inc hl
        ld ix,FRMEVL
        call CALBAS
        call SKIPSP
        cp ")"
        jp nz,SYNERR
        inc hl
        push hl
        ld a,(VALTYP)
        cp 3
        ld e,13
        jp nz,ERROR
        ld ix,FRESTR
        call CALBAS
        ld a,(hl)
        inc hl
        ld e,(hl)
        inc hl
        ld d,(hl)
        push af
        push de
        ; 空きメモリの確認
        ld hl,(STREND)
        ld de,0-WORK+800h       ; STREND+2048 <= WORK か
        add hl,de
        ld e,7
        jp c,ERROR
        ld hl,0-WEND-200
        add hl,sp
        jp nc,ERROR
        pop hl
        pop af
        ld (ESP),sp
        call SAY
        push af
        call PSGOFF
        pop af
        ld e,5
        jp c,ERROR
        pop hl
        or a
        ret
.no:    pop hl
        scf
        ret
NAME:   db "SAY",0
SKIPSP: ld a,(hl)
        cp 32
        ret nz
        inc hl
        jr SKIPSP
SYNERR: ld e,2
ERROR:  ld ix,ERRHND
        jp CALBAS

; ------------------------------------------------- SAY: HL=文字列 A=長さ ----
; 戻り値 Cy=1: 読めない文字がある
SAY:    ld (SPTR),hl
        ld (SLEN),a
        call PARSE
        ret c
        ld a,(NPH)
        or a
        ret z
        ; --- 音素長の予測 ---
        xor a
.d:     ld (PIDX),a
        call SETPH
        ld a,32
        ld (PHS),a
        call NET
        ld hl,(ACC)             ; 9bitの添字 (>>7) で指数表を引く
        add hl,hl
        ld l,h
        ld h,0
        ld de,DURT
        jr c,.neg
        inc d
        ; 正なら後半
.neg:   add hl,de
        ld c,(hl)
        ld a,(PIDX)
        ld l,a
        ld h,DU/256
        ld (hl),c
        call BREAKX
        jp c,ABORT
        ld a,(NPH)
        ld c,a
        ld a,(PIDX)
        inc a
        cp c
        jr c,.d
        ; --- 合成 ---
        ld hl,(STREND)
        ld (AST),hl
        call RSTBUF
        ld hl,RING
        ld de,RING+1
        ld bc,511
        ld (hl),0
        ldir
        ld hl,0
        ld (F0S),hl
        ld (PPH),hl
        xor a
        ld (RBASE),a
        ld (PIDX),a
        ld hl,0ACE1h
        ld (RNG),hl
        inc a
        ld (HOPJ),a
        xor a
        call NEWPH
.f:     ; 現在のフレームが属する音素を求める
        ld a,(PIDX)
        ld l,a
        ld h,DU/256
        ld c,(hl)
        ld a,(HOPJ)
        cp c
        jr c,.in
        sub c
        ld (HOPJ),a
        ld a,(PIDX)
        inc a
        ld hl,NPH
        cp (hl)
        jp nc,.end
        call NEWPH
        jp .f
.in:    ; 推論は1フレームおき。同じ音素の中では間を平均で補う
        ld b,a
        ld a,(SKIPF)
        or a
        jr z,.ev
        xor a
        ld (SKIPF),a
        ld hl,ACCN
        ld de,ACC
        call CP48
        jr .keep
.ev:    ld a,(PRVOK)
        or a
        ld a,b
        jr z,.one
        add a,3
        cp c
        ld a,b
        jr nc,.one
        add a,3
        call EVAL
        ld (SKIPF),a
        ld de,ACCN
        call CPACC
        ld hl,ACCP
        ld de,ACC
        ld b,24
.av:    ld a,(de)
        add a,(hl)
        ld (de),a
        inc de
        inc hl
        ld a,(de)
        adc a,(hl)
        ld (de),a
        ex de,hl
        sra (hl)
        dec hl
        rr (hl)
        inc hl
        ex de,hl
        inc de
        inc hl
        djnz .av
        jr .go
.one:   call EVAL
.keep:  ld de,ACCP
        call CPACC
        ld a,1
        ld (PRVOK),a
.go:
        call SPECT
        call OLA
        call ENCODE
        call BREAKX
        jp c,ABORT
        ld a,(HOPJ)
        add a,3
        ld (HOPJ),a
        ld hl,(AP)
        ld de,0-WORK+64
        add hl,de
        call c,FLUSH
        jp .f
.end:   call FLUSH
        or a
        ret
ABORT:  ld sp,(ESP)             ; CTRL+STOP
        dec sp
        dec sp
        or a
        ret

; 音素長 C, 位置 A で推論。戻り A=1
EVAL:   ld h,0                  ; 位相 p = (64j+32)/d
        ld l,a
        add hl,hl
        inc hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        call DIV8
        ld a,l
        ld (PHS),a
        call NET
        ld a,1
        ret
CPACC:  ld hl,ACC
CP48:   ld bc,48
        ldir
        ret

; 音素 A へ移る。無音なら次の無音までが残りバッファに入るか調べる
NEWPH:  ld (PIDX),a
        ld l,a
        xor a
        ld (PRVOK),a
        ld (SKIPF),a
        ld h,PH/256
        ld a,(hl)
        cp pPAU
        jr nz,.set
        ld de,0
        ld a,(NPH)
        ld b,a
.s:     ld h,DU/256
        ld a,(hl)
        add a,e
        ld e,a
        jr nc,.n
        inc d
.n:     inc l
        ld a,l
        cp b
        jr nc,.e
        ld h,PH/256
        ld a,(hl)
        cp pPAU
        jr nz,.s
.e:     ld a,d
        cp 10
        jr nc,.fl
        ld l,e                  ; x22 バイト
        ld h,d
        add hl,hl
        add hl,hl
        add hl,de
        add hl,hl
        add hl,de
        add hl,hl
        ld de,(AP)
        add hl,de
        jr c,.fl
        ld de,0-WORK+64
        add hl,de
        jr nc,.set
.fl:    ld hl,(AP)
        ld de,(AST)
        or a
        sbc hl,de
        call nz,FLUSH
.set:   jp SETPH

FLUSH:  call PLAY
RSTBUF: ld hl,(AST)
        ld (AP),hl
        ld hl,128
        ld (PRED),hl            ; PRED=128, STAT=0
        ret

; HL / C -> HL, 余り A
DIV8:   xor a
        ld b,16
.l:     add hl,hl
        rla
        jr c,.s
        cp c
        jr c,.n
.s:     sub c
        inc l
.n:     djnz .l
        ret

        include "parse.asm"
        include "net.asm"
        include "voice.asm"
        include "pcm.asm"
        include "tables.asm"
        db "KOYORI-TTS Pico for MSX (unofficial). Speaker: Koyori. "
        db "Model: LicenseRef-Koyori-Model-2.0, Koyori Voice Terms 1.0. "
        db "Code: Apache-2.0. https://github.com/ksasao/koyori-tts-pico-for-msx",0
ROMEND:
        org 8000h
