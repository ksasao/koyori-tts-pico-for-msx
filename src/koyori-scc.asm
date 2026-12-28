; SPDX-License-Identifier: Apache-2.0
; ============================================================================
;  KOYORI-TTS Pico for MSX  SCC版   32KB ROMカートリッジ (コナミSCCマッパー)
;  セリフを事前に計算してVRAMにため、割り込みを使ってSCCで再生する。
;    CALL KYINIT [(先頭ページ,末尾ページ)]   保存領域を初期化 (1ページ=256バイト)
;    CALL KYOPEN [(先頭ページ,末尾ページ)]   保存済みの領域をそのまま使う
;    CALL KYMAKE(番号,文字列)   計算して保存
;    CALL KYSAY(番号)           再生を始めてすぐ戻る
;    CALL KYWAIT / CALL KYSTOP  終わりを待つ / 止める
; ============================================================================
CALBAS  equ 0159h
BREAKX  equ 00B7h
FRMEVL  equ 4C64h
FRMQNT  equ 542Fh
GETBYT  equ 521Ch
FRESTR  equ 67D0h
ERRHND  equ 406Fh
VALTYP  equ 0F663h
PROCNM  equ 0FD89h
HIMEM   equ 0FC4Ah
VMODE   equ 0FAFCh
HTIMI   equ 0FD9Fh
EXPTBL  equ 0FCC1h
SLTTBL  equ 0FCC5h
MSXVER  equ 002Dh
ROMID   equ 002Bh

; ---- 再生中も使う領域。CLEAR文でBASICから外しておく ----
AREA    equ 0C400h
ACT     equ AREA                ; 再生中なら1 (BASICから PEEK できる)
SIG     equ AREA+1              ; 初期化済みの印
OHOOK   equ AREA+3              ; 元の割り込みフック
RP      equ AREA+8              ; 再生位置
TOG     equ AREA+10             ; 0=偶数回 1=奇数回
NEWP    equ AREA+13             ; 次に書く分周値
OFFB    equ AREA+15             ; チャンネル2の目盛りの遅れ (クロック)
NDLY    equ AREA+17             ; 周期を書くまでの待ち回数
FRMCLK  equ AREA+20             ; 割り込み周期 (クロック)
NZ      equ AREA+22             ; 雑音: 上位=番号 下位=音量
SAVSP   equ AREA+23
KYSLOT  equ AREA+42             ; このROMのスロット番号
SCCEN   equ AREA+43             ; 他で使うSCCチャンネル (988Fhのbit2-4)。BGM側が書く
PROG    equ AREA+44             ; KYMAKEの進捗バー (16文字) を描くVRAMの番地。0なら描かない
SLOT2   equ AREA+25             ; ページ2に出すスロット (主スロット選択のbit4-5)
VPAG    equ AREA+26             ; 保存領域の先頭ページ
VEND    equ AREA+28             ; 末尾ページ+1
VTYPE   equ AREA+30             ; 0ならMSX1
STEP    equ AREA+31             ; 1回分の長さ (0.667ms単位)
ENDF    equ AREA+32
DIR     equ AREA+40h            ; 番号ごとの (位置/16, 長さ) の写し 4バイト
STP     equ AREA+100h           ; (増分, 現在値) x33
TGT     equ AREA+190h           ; 目標の波形 33
BUF     equ AREA+200h           ; 再生するデータ
BUFEND  equ 0D960h
NLINE   equ 62

; ---- 計算中だけ使う領域 ----
WORK    equ 0D000h
PH      equ WORK
FL      equ WORK+100h
DU      equ WORK+200h
TT      equ WORK+500h
ACC     equ TT+32
U       equ ACC+48
CTX     equ U+32
PAC     equ CTX+24
LEV     equ PAC+12
SPV     equ LEV+20
SPU     equ SPV+32
WORK2   equ WORK+600h
FEAT    equ WORK2
SACC    equ FEAT+46
SPAC    equ SACC+32
EB      equ SPAC+12
VARS    equ EB+66
WPTR    equ VARS
APTR    equ VARS+2
EPL     equ VARS+4
EPM     equ VARS+6
EPR     equ VARS+8
NPH     equ VARS+10
PIDX    equ VARS+11
PHS     equ VARS+13
G0      equ VARS+14
SHFT    equ VARS+18
DSTP    equ VARS+20
F0S     equ VARS+22
RNG     equ VARS+27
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
ESP     equ VARS+50
POS     equ VARS+52             ; 音素内の位置 (0.667ms単位)
VP      equ VARS+54             ; VRAMの書込位置 17bit
VCNT    equ VARS+57             ; 書いた長さ
EV8     equ VARS+59             ; 有声/無声の電力 (1/8オクターブ)
E8      equ VARS+60
EL8     equ VARS+61
EH8     equ VARS+62
PMX     equ VARS+63
SEG     equ VARS+64             ; 続いている雑音の種類+1 (0=なし, 255=SCCで鳴らす)
LVOL    equ VARS+65
BRTH    equ VARS+66
ODD     equ VARS+67
HACC    equ VARS+68
HINC    equ VARS+70
LINE    equ VARS+72
VSTART  equ VARS+74
FIRST   equ VARS+76
MASK    equ VARS+77
CURT    equ VARS+79
RB      equ WORK+700h           ; (cossum.asm の PUTRB 用。未使用)
ACCP    equ WORK+900h
ACCN    equ ACCP+48
PRVOK   equ ACCN+48
SKIPF   equ PRVOK+1
; 自然な順のスペクトル (0番と33番は端の複製)
NV      equ WORK+300h
NU      equ WORK+330h
EB2     equ WORK+360h
; 1回分の値: +0 種類(0=無音 1=声 2=SCC雑音) +1 分周値 +3 雑音 +4 倍音の振幅15個
TKP     equ WORK+400h
TKO     equ WORK+420h
TKN     equ WORK+440h
WVP     equ WORK+460h           ; 波形 33
WVN     equ WORK+490h
WVQ     equ WORK+4C0h           ; 前の記録の波形
WEND    equ WORK+970h

NONE    equ 255
pN      equ 0
pPAU    equ 1
pA      equ 2
pI      equ 13
pU      equ 31
pE      equ 7
pO      equ 21
pK      equ 15

SCCBNK  equ 9000h
SCCW    equ 9800h
SCCF    equ 9880h
SCCV    equ 988Ah
SCCT    equ 98E0h

        org 4000h
        db "AB"
        dw 0,STMT,0,0,0,0,0
; ---- 機械語からの入口。CALSLTで呼ぶ (IYの上位=(KYSLOT), IX=番地) ----
        jp SAYNO                ; 4010h: A=番号のセリフを再生。Cy=1なら失敗
        jp STOPIT               ; 4013h: 再生を止める

; ---------------------------------------------------------------- CALL文 ----
STMT:   push hl
        ld hl,CMDS
.n:     ld de,PROCNM
.c:     ld a,(de)
        cp (hl)
        jr nz,.sk
        inc hl
        inc de
        or a
        jr nz,.c
        ld e,(hl)
        inc hl
        ld d,(hl)
        pop hl
        push de
        ret                     ; 各命令へ。HL=BASICの文の位置
.sk:    ld a,(hl)
        inc hl
        or a
        jr nz,.sk
        inc hl
        inc hl
        ld a,(hl)
        or a
        jr nz,.n
        pop hl
        scf
        ret
CMDS:   db "KYINIT",0
        dw KYINIT
        db "KYOPEN",0
        dw KYOPEN
        db "KYMAKE",0
        dw KYMAKE
        db "KYSAY",0
        dw KYSAY
        db "KYWAIT",0
        dw KYWAIT
        db "KYSTOP",0
        dw KYSTOP
        db 0
SKIPSP: ld a,(hl)
        cp 32
        ret nz
        inc hl
        jr SKIPSP
; A の文字を読み飛ばす。違えば Syntax error
NEED:   ld b,a
        call SKIPSP
        cp b
        jr nz,SYNERR
        inc hl
        ret
SYNERR: ld e,2
        jr ERROR
FCERR:  ld e,5
        jr ERROR
OMERR:  ld e,7
ERROR:  ld ix,ERRHND
        jp CALBAS
; 初期化されているか
CHKSIG: push hl
        ld hl,(SIG)
        ld de,0-594Bh
        add hl,de
        ld a,h
        or l
        pop hl
        jr nz,FCERR
        ret

; ---------------------------------------------------- KYINIT / KYOPEN ----
KYINIT: xor a
        jr OPEN
KYOPEN: ld a,1
OPEN:   push af
        push hl
        call UNHOOK             ; 前の再生が残っていれば止める
        ld hl,(HIMEM)
        ld de,0-AREA-1
        add hl,de
        jp c,OMERR              ; CLEAR 200,&HC400 が必要
        ld hl,0-0C100h          ; 再生中にページ2を切り替えるので、スタックはC100hより上に置く
        add hl,sp
        jp nc,OMERR
        ; 既定の範囲
        ld a,(MSXVER)
        ld (VTYPE),a
        ld hl,21h               ; VRAM 16KB: 2100h-37FFh
        ld de,38h
        or a
        jr z,.v
        ld a,(VMODE)
        and 6
        jr z,.v
        ld hl,80h               ; 64KB: 8000h-FFFFh  128KB: 8000h-1FFFFh
        ld de,100h
        cp 4
        jr c,.v
        ld d,2
.v:     ld (VPAG),hl
        ld (VEND),de
        pop hl
        call SKIPSP
        cp "("
        jr nz,.go
        inc hl
        ld ix,FRMQNT
        call CALBAS
        ld (VPAG),de
        ld a,","
        call NEED
        ld ix,FRMQNT
        call CALBAS
        inc de
        ld (VEND),de
        ld a,")"
        call NEED
.go:    pop bc                  ; B=0:初期化 1:既存
        push hl
        push bc
        ld hl,(VEND)
        ld de,(VPAG)
        or a
        sbc hl,de
        jp c,FCERR
        jp z,FCERR
        ld a,(VEND+1)
        cp 3
        jp nc,FCERR
        ; 割り込み周期
        ld hl,59736
        ld e,25
        ld a,(ROMID)
        rlca
        jr nc,.hz
        ld hl,5828              ; 50Hz: 71364 (下位16bit)
        ld e,30
.hz:    ld (FRMCLK),hl
        ld a,e
        ld (STEP),a
        sub 30                  ; 50Hzだけ17bit目が立つ
        sub 1
        sbc a,a
        and 1
        ld (FRMHI),a
        ; このカートリッジの主スロット -> ページ2の選択値
        in a,(0A8h)
        rlca
        rlca
        and 30h
        ld (SLOT2),a
        call MYSLOT
        ld (KYSLOT),a
        xor a
        ld (SCCEN),a
        ld h,a
        ld l,a
        ld (PROG),hl
        di
        call SCCON              ; 拡張スロットの副スロットを一度合わせておく
        call SCCOFF
        ei
        pop af
        or a
        jr nz,.op
        ld hl,DIR               ; 目次を空にする
        ld (hl),0
        ld de,DIR+1
        ld bc,NLINE*4-1
        ldir
        ld hl,1                 ; 空き位置 (ページ単位で 1 から)
        ld (VFREE),hl
        call PUTDIR
        call VREST
        jr .sg
.op:    call GETDIR
        push af
        call VREST
        pop af
        jp nz,FCERR
.sg:    ld hl,594Bh
        ld (SIG),hl
        pop hl
        or a
        ret
VFREE   equ AREA+34             ; 次に使える位置 (256バイト単位、先頭から)

; 目次 (先頭ページ): "KYS1" 空き位置2 予備2 (位置,長さ)x62
PUTDIR: ld hl,0
        call VSET
        ld hl,MAGIC
        ld b,4
.a:     ld a,(hl)
        inc hl
        call VOUT
        djnz .a
        ld a,(VFREE)
        call VOUT
        ld a,(VFREE+1)
        call VOUT
        xor a
        call VOUT
        call VOUT
        ld hl,DIR
        ld b,NLINE*2
.b:     ld a,(hl)
        inc hl
        call VOUT
        ld a,(hl)
        inc hl
        call VOUT
        djnz .b
        ret
GETDIR: ld hl,0                 ; Z=正しい目次
        call VSET
        ld hl,MAGIC
        ld b,4
.a:     call VIN
        cp (hl)
        ret nz
        inc hl
        djnz .a
        call VIN
        ld (VFREE),a
        call VIN
        ld (VFREE+1),a
        call VIN
        call VIN
        ld hl,DIR
        ld b,NLINE*2
.b:     call VIN
        ld (hl),a
        inc hl
        call VIN
        ld (hl),a
        inc hl
        djnz .b
        xor a
        ret
MAGIC:  db "KYS1"
; CTRL+STOPならCy=1。BIOSのBREAKXは割り込みを禁止したまま戻るので許可し直す
BRK:    call BREAKX
        ei
        ret

; ------------------------------------------------ VRAM (1バイトずつ) ----
; HL=保存領域の先頭からのページ -> (VP)
VSET:   ld de,(VPAG)
        add hl,de
        xor a
        ld (VP),a
        ld (VP+1),hl
        ret
VOUT:   push af
        push hl
        ld a,40h
        call VADR
        pop hl
        pop af
        out (98h),a
        ret
VIN:    push hl
        xor a
        call VADR
        pop hl
        ex (sp),hl              ; 少し待つ
        ex (sp),hl
        in a,(98h)
        ret
VADR:   push bc
        ld b,a                  ; 40h=書込 0=読出
        ld hl,(VP+1)            ; 位置の bit8-16
        ld a,(VTYPE)
        or a
        ld a,h
        rra
        ld a,l
        rla
        rla
        rla
        jr z,.m1
        and 7
        di
        out (99h),a
        ld a,14+80h
        out (99h),a
.m1:    ld a,(VP)
        di
        out (99h),a
        ld a,l
        and 3Fh
        or b
        out (99h),a
        ei
        ld hl,(VP)              ; 進める
        inc hl
        ld (VP),hl
        ld a,h
        or l
        jr nz,.x
        ld hl,VP+2
        inc (hl)
.x:     pop bc
        ret
; VRAMの (VP) から BC バイトを HL へ。VPは256バイト境界
VREAD:  push hl
        xor a
        call VADR
        pop hl
        xor a
        ld (VP),a
        push hl
        ld hl,(VP+1)
        inc hl
        ld (VP+1),hl
        pop hl
        ld e,0
        ld a,b
        or a
        jr nz,.l
        ld e,c
        inc e
        dec e
        ret z
.l:     in a,(98h)
        ld (hl),a
        inc hl
        dec e
        jr nz,.l
        ld a,b
        or a
        ret z
        dec b
        jr VREAD
VREST:  ld a,(VTYPE)            ; BIOSの前提 (上位=0) に戻す
        or a
        ret z
        xor a
        di
        out (99h),a
        ld a,14+80h
        out (99h),a
        ei
        ret

; ------------------------------------------------------------- KYMAKE ----
; (番号 -> DE=目次の位置
GETNO:  ld a,"("
        call NEED
        ld ix,GETBYT
        call CALBAS
        cp NLINE
        jp nc,FCERR
        push hl
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        ld de,DIR
        add hl,de
        ex de,hl
        pop hl
        ret
KYMAKE: push hl
        call CHKSIG
        call STOPIT
        pop hl
        call GETNO
        push de
        ld a,","
        call NEED
        ld ix,FRMEVL
        call CALBAS
        ld a,")"
        call NEED
        pop de
        push hl
        ld (LINE),de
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
        ex de,hl
        ld (ESP),sp
        call MAKE
        push af
        call VREST
        pop af
        jr c,.err
        pop hl
        or a
        ret
.err:   or a                    ; A=0:読めない 1:容量不足
        jp z,FCERR
        jp OMERR

; HL=文字列 A=長さ。Cy=1なら失敗。CTRL+STOPでは目次を変えずに戻る
MAKE:   ld (SPTR),hl
        ld (SLEN),a
        call PARSE
        ld a,0
        ret c
        ld a,(NPH)
        or a
        ld a,0
        scf
        ret z
        xor a                   ; 音素長の予測
.d:     ld (PIDX),a
        ld de,0003h             ; バーの最初の3文字分
        call PRGBAR
        call SETPH
        ld a,32
        ld (PHS),a
        call NET
        ld hl,(ACC)
        add hl,hl
        ld l,h
        ld h,0
        ld de,DURT
        jr c,.neg
        inc d
.neg:   add hl,de
        ld c,(hl)
        ld a,(PIDX)
        ld l,a
        ld h,DU/256
        ld (hl),c
        call BRK
        jp c,ABORT
        ld a,(NPH)
        ld c,a
        ld a,(PIDX)
        inc a
        cp c
        jr c,.d
        ; --- 1/60秒ごとの値を求める ---
        ld hl,(VFREE)
        ld (VSTART),hl
        call VSET
        ld hl,0
        ld (VCNT),hl
        ld (F0S),hl
        ld hl,WVQ
        ld de,WVQ+1
        ld bc,32
        ld (hl),b
        ldir
        xor a
        ld (SEG),a
        ld (LVOL),a
        ld (ODD),a
        inc a
        ld (FIRST),a
        ld hl,0ACE1h
        ld (RNG),hl
        ld a,(STEP)             ; 最初の点は半回分ずらす
        srl a
        ld l,a
        ld h,0
        ld (POS),hl
        xor a
        call NEWPH
.f:     call DUR8               ; DE=音素の長さ
        ld hl,(POS)
        or a
        sbc hl,de
        jr c,.in
        ld (POS),hl
        ld a,(PIDX)
        inc a
        ld hl,NPH
        cp (hl)
        jp nc,.end
        call NEWPH
        jr .f
.in:    ld a,(SKIPF)            ; 推論は1回おき。同じ音素の中では間を平均で補う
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
        jr z,.one
        ld a,(STEP)
        ld c,a
        ld b,0
        add hl,bc               ; HL=残り(負) + 1回分
        jr c,.one
        ld hl,(POS)
        add hl,bc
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
.one:   ld hl,(POS)
        call EVAL
.keep:  ld de,ACCP
        call CPACC
        ld a,1
        ld (PRVOK),a
.go:    call SPECT
        call TICK
        ret c
        call BRK
        jr c,ABORT
        ld a,(STEP)
        ld c,a
        ld b,0
        ld hl,(POS)
        add hl,bc
        ld (POS),hl
        jp .f
.end:   ; 無音で終える
        ld de,1000h
        call PRGBAR
        ld b,3
.e1:    push bc
        call SILENT
        call EMIT
        pop bc
        ret c
        djnz .e1
        ld a,0FFh
        call PUTB
        ret c
        ; 目次へ登録
        ld hl,(LINE)
        ld de,(VSTART)
        ld (hl),e
        inc hl
        ld (hl),d
        inc hl
        ld de,(VCNT)
        ld (hl),e
        inc hl
        ld (hl),d
        ld a,e                  ; 256バイト単位に切り上げる
        or a
        ld e,d
        ld d,0
        jr z,.r
        inc de
.r:     ld hl,(VSTART)
        add hl,de
        ld (VFREE),hl
        call PUTDIR
        or a
        ret
ABORT:  ld sp,(ESP)
        dec sp
        dec sp
        or a
        ret
; 今の音素の長さ x8 -> DE
DUR8:   ld a,(PIDX)
        ld l,a
        ld h,DU/256
        ld l,(hl)
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        ex de,hl
        ret
; 位置 HL で推論。位相 = (64*(HL/8)+32)/長さ。戻り A=1
EVAL:   add hl,hl
        add hl,hl
        add hl,hl
        ld de,32
        add hl,de
        push hl
        ld a,(PIDX)
        ld l,a
        ld h,DU/256
        ld c,(hl)
        pop hl
        call DIV8
        ld a,l
        cp 64
        jr c,.k
        ld a,63
.k:     ld (PHS),a
        call NET
        ld a,1
        ret
CPACC:  ld hl,ACC
CP48:   ld bc,48
        ldir
        ret
NEWPH:  ld (PIDX),a
        ld de,030Dh             ; 残りの13文字分
        call PRGBAR
        xor a
        ld (PRVOK),a
        ld (SKIPF),a
        jp SETPH
; 進捗バー: 左から D + E*(PIDX)/(NPH) 文字を「=」にする (A保存)
PRGBAR: push af
        ld hl,(PROG)
        ld a,h
        or l
        jr z,.x
        push de
        ld a,(PIDX)
        ld c,a
        ld b,0
        ld h,b
        ld l,b
        ld a,e
        or a
        jr z,.z
.m:     add hl,bc
        dec a
        jr nz,.m
.z:     ld a,(NPH)
        ld c,a
        call DIV8
        pop de
        ld a,l
        add a,d
        jr z,.x
        ld b,a
        call VREST
        ld hl,(PROG)
        di
        ld a,l
        out (99h),a
        ld a,h
        or 40h
        out (99h),a
        ei
.w:     ld a,"="
        out (98h),a
        nop
        nop
        djnz .w
.x:     pop af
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
; 1バイト保存。Cy=1, A=1: 入りきらない
PUTB:   push hl
        push de
        push af
        ld hl,(VCNT)
        inc hl
        ld (VCNT),hl
        ld de,BUFEND-BUF
        or a
        sbc hl,de
        jr nc,.ng
        ld hl,(VP+1)
        ld de,(VEND)
        sbc hl,de
        jr nc,.ng
        pop af
        call VOUT
        or a
        pop de
        pop hl
        ret
.ng:    pop af
        pop de
        pop hl
        ld a,1
        scf
        ret

        include "parse.asm"
        include "net.asm"
        include "spect.asm"
        ret
        include "lerp.asm"
        include "cossum.asm"
        include "scc-make.asm"
        include "scc-play.asm"
        include "tables-scc.asm"
        db "KOYORI-TTS Pico for MSX, SCC version (unofficial). Speaker: Koyori. "
        db "Model: LicenseRef-Koyori-Model-2.0, Koyori Voice Terms 1.0. "
        db "Code: Apache-2.0. https://github.com/ksasao/koyori-tts-pico-for-msx",0
ROMEND:
        org 0C000h
