; SPDX-License-Identifier: Apache-2.0
; ============================================================================
;  KOYORI RUNNER  横スクロールアクション (MSX2以降, SCREEN 1.5, KOYORI-TTS SCC版ROMが必要)
;  SCREEN 1.5: 文字単位の画面 (SCREEN 1) のまま、文字を1行ごとに塗り分けられるモード。
;  地形は「隣り合う2マス」を2ドットずつずらした4種類の文字として持ち、2ドット単位で滑らかに動かす。
;  音: 声=SCC 1,2 + PSG雑音(C)   曲=SCC 3,4,5   効果音=PSG A
; ============================================================================
CALSLT  equ 001Ch
GTSTCK  equ 00D5h
GTTRIG  equ 00D8h
SNSMAT  equ 0141h
FORCLR  equ 0F3E9h
JIFFY   equ 0FC9Eh
HTIMI   equ 0FD9Fh
KYACT   equ 0C400h
KYSLT2  equ 0C419h
KYSLOT  equ 0C42Ah
SCCEN   equ 0C42Bh
SAYAPI  equ 4010h
STPAPI  equ 4013h
STUB    equ 0D800h              ; ページ2を切り替えている間も動く場所
MAP     equ 0A000h              ; 使う地形。1行256バイト x16 (読み込み直後は絵のデータ。SETUPでVRAMへ移す)
TOPY    equ 24                  ; 地形の上端 (画面のy)

        org 8C00h
START:  jp BEGIN                ; 8C00h: ゲームを始める
        jp SETCAP               ; 8C03h: BASICの USR(文字列) で字幕を1番から順に渡す
BEGIN:  ld (OLDSP),sp
        call SETUP
TITLE:  call VCLS
        call SETLV
        call CLRMSG
        ld hl,CLOGO
        ld de,1800h+32*7+10
        call PRINT
        ld hl,CPUSH
        ld de,1800h+32*10+7
        call PRINT
        ld hl,CHELP
        ld de,1800h+32*21+2
        call PRINT
        ld a,10
        call SAY
        ld hl,600               ; 約10秒でお手本を始める
        ld (WAITC),hl
.w:     call FRAME
        call ESCKEY
        jp nz,EXIT
        call KEYS
        ld a,(TRG)
        or a
        jr nz,.play
        ld hl,(WAITC)
        ld de,(FSTEP)
        or a
        sbc hl,de
        ld (WAITC),hl
        jr nc,.w
        ld a,1
        jr .go
.play:  xor a
.go:    ld (AUTO),a
        call VCLS
        call SETLV
        call CLRMSG
        call HUD
        ld a,(AUTO)
        or a
        jr nz,.demo
        ld a,1
        jr .s
.demo:  ld hl,CDEMO
        ld de,1800h+32*2+14
        call PRINT
        ld a,2
.s:     call SAY
; ---------------------------------------------------------------- 本編 ----
LOOP:   call FRAME              ; 1/30秒ごと
        call RENDER
        call PUTSPR
        call ESCKEY
        jp nz,EXIT
        call KEYS
        ld a,(AUTO)
        or a
        jr z,.k
        ld a,(TRG)              ; お手本中にボタンを押したら題名へ
        or a
        jp nz,TITLE
        call PILOT
.k:     call PLAYER
        call SPAWN
        call ENEMYS
        call CAMERA
        call EVENTS
        ld a,(OVER)
        or a
        jr z,LOOP
        dec a
        jr z,.goal
        ld a,9                  ; ゲームオーバー
        call SAY
        ld hl,COVER
        jr .e
.goal:  ld hl,SEGOAL
        call SFX
        ld a,8
        call SAY
        ld hl,CGOAL
.e:     ld de,1800h+32*8+11
        call PRINT
        ld b,30
.w1:    push bc
        call FRAME
        pop bc
        djnz .w1
        ld hl,360
        ld (WAITC),hl
.w:     call FRAME
        call ESCKEY
        jp nz,EXIT
        call KEYS
        ld a,(TRG)
        or a
        jp nz,TITLE
        ld hl,(WAITC)
        dec hl
        ld (WAITC),hl
        ld a,h
        or l
        jr nz,.w
        jp TITLE

EXIT:   ld sp,(OLDSP)
        ld ix,STPAPI
        call KYCALL
        di
        ld hl,OHOOK
        ld de,HTIMI
        ld bc,5
        ldir
        xor a
        ld (SCCEN),a
        call STUB+STOFF-STUBS   ; 曲を止める
        ld a,8
        out (0A0h),a
        xor a
        out (0A1h),a
        ei
        ret
KYCALL: ld iy,(KYSLOT-1)
        jp CALSLT

; ---------------------------------------------------------------- 準備 ----
SETUP:  ld hl,STUBS
        ld de,STUB
        ld bc,STUBE-STUBS
        ldir
        ; SCREEN 1.5: 模様と色を画面の上中下で別に持つ
        di
        ld hl,VREGS
        ld b,VREGN*2
        ld c,99h
        otir
        ei
        ; SCREEN 1の文字の形を3か所に写す
        ld hl,0
        call VRDSET
        ld hl,0C600h
        ld bc,0098h
        inir
        inir
        inir
        inir
        ld hl,0
        call VWRSET
        ld a,3
.f:     push af
        ld hl,0C600h
        ld bc,0098h
        otir
        otir
        otir
        otir
        ld hl,GPAT
        otir
        otir
        otir
        otir
        pop af
        dec a
        jr nz,.f
        ld hl,2000h             ; 色: 文字は白/黒、地形は表のとおり
        call VWRSET
        ld a,3
.c:     push af
        ld d,4
        ld b,0
        ld a,0F1h
.c1:    out (98h),a
        nop
        djnz .c1
        dec d
        jr nz,.c1
        ld hl,GCOL
        ld bc,0098h
        otir
        otir
        otir
        otir
        pop af
        dec a
        jr nz,.c
        ld hl,8*1               ; 文字1=ハート 2=コイン
        call VWRSET
        ld hl,GSYM
        ld bc,1098h
        otir
        ld hl,2008h
        call VWRSET
        ld a,081h
        ld b,8
.h:     out (98h),a
        djnz .h
        ld a,0A1h
        ld b,8
.h2:    out (98h),a
        djnz .h2
        ld hl,3800h             ; スプライト
        call VWRSET
        ld hl,GSPR
        ld bc,0098h
        otir
        otir
        ld b,32
        otir
        call VCLS
        ; 音
        di
        ld a,7
        out (0A0h),a
        in a,(0A2h)
        and 0FEh
        or 08h
        out (0A1h),a
        ld hl,WAV1
        call STUB+STWAV-STUBS
        ld a,1Ch
        ld (SCCEN),a
        ld hl,HTIMI
        ld de,OHOOK
        ld bc,5
        ldir
        call BGMTOP
        ld a,0C3h
        ld (HTIMI),a
        ld hl,MUSIC
        ld (HTIMI+1),hl
        ei
        ret
VREGS:  db 00h,8Eh, 02h,80h, 0E2h,81h, 0FFh,83h, 03h,84h, 01h,87h
VREGN   equ 6
VCLS:   ld hl,1800h
        call VWRSET
        ld bc,0003h             ; 768文字
.l:     ld a,32
        out (98h),a
        djnz .l
        dec c
        jr nz,.l
        ret

; 地形と変数を最初に戻す
SETLV:  ld hl,MAPSRC
        ld de,MAP
        ld bc,1000h
        ldir
        ld hl,VAR0
        ld de,VAR0+1
        ld bc,VAR1-VAR0-1
        ld (hl),0
        ldir
        ld a,3
        ld (HP),a
        ld hl,40
        ld (PX),hl
        ld a,TOPY+13*8-16
        ld (PY),a
        ld hl,ENEMY
        ld (EPTR),hl
        call FRAME
        call RENDER
        jp PUTSPR

; ---------------------------------------------------------------- VRAM ----
VRDSET: di
        ld a,l
        out (99h),a
        ld a,h
        jr VSX
VWRSET: di
        ld a,l
        out (99h),a
        ld a,h
        or 40h
VSX:    out (99h),a
        ei
        ret
; HL=文字列(0で終わり) DE=VRAM
PRINT:  ex de,hl
        call VWRSET
        ex de,hl
.l:     ld a,(hl)
        or a
        ret z
        out (98h),a
        inc hl
        jr .l
CLRMSG: ld hl,1800h+32*19
        call VWRSET
        ld b,32*5
.l:     ld a,32
        out (98h),a
        nop
        djnz .l
        ret

; 地形: 1マス約30クロックで画面へ送る。文字番号 = 組の番号x4 + ずらし量
RENDER: ld hl,1800h+32*3
        call VWRSET
        ld hl,(CAM)
        ld a,l
        rrca
        and 3
        ld d,a                  ; ずらし量 (2ドット単位)
        srl h
        rr l
        srl h
        rr l
        srl h
        rr l
        ld e,l
        ld h,MAP/256
        ld b,16
.r:
        rept 32
        ld a,(hl)
        add a,d
        out (98h),a
        inc l
        endm
        ld l,e
        inc h
        dec b
        jp nz,.r
        ret

; ------------------------------------------------------------ 時間待ち ----
; 前回から割り込み2回分 (1/30秒) 待つ。遅れたときはその分だけ (FSTEP) が増える
FRAME:  ld hl,(JIFFY)
        ld de,(LASTJ)
        or a
        sbc hl,de
        ld a,h
        or a
        jr nz,.ok
        ld a,l
        cp 2
        jr c,FRAME
.ok:    ld (FSTEP),hl
        ld hl,(JIFFY)
        ld (LASTJ),hl
        ld hl,TICKS
        inc (hl)
        ret

; ---------------------------------------------------------------- 入力 ----
; DIRK: 0..8 (方向)  BTN: 押している間1  TRG: 押した瞬間だけ1
KEYS:   xor a
        call GTSTCK
        or a
        jr nz,.d
        inc a
        call GTSTCK
.d:     ld (DIRK),a
        xor a
        call GTTRIG
        or a
        jr nz,.b
        inc a
        call GTTRIG
.b:     or a
        jr z,.z
        ld a,1
.z:     ld hl,BTN
        ld b,(hl)
        ld (hl),a
        ld c,a
        ld a,b
        cpl
        and c
        ld (TRG),a
        ret
ESCKEY: ld a,7
        call SNSMAT
        cpl
        and 4
        ret
; お手本の自動操作: 右へ走り、前に障害物があれば跳ぶ
PILOT:  ld a,3
        ld (DIRK),a
        xor a
        ld (TRG),a
        ld a,(GND)
        or a
        ld a,(VY)
        jr nz,.g
        rlca                    ; 上がっている間は押し続ける
        and 1
        ld (BTN),a
        ret nz
        ld c,TOPY+13*8          ; 落ちるとき、真下が地面で先が穴なら、その場に降りる
        ld de,2
        call TILEAT
        call SOLID
        ret z
        ld de,16
        call TILEAT
        call SOLID
        ret z
        ld de,44
        call TILEAT
        call SOLID
        jr z,.stop
        ld c,TOPY+12*8
        call TILEAT
        cp 5
        ret nz
.stop:  xor a
        ld (DIRK),a
        ret
.g:     xor a
        ld (BTN),a
        ld a,(PY)
        add a,8
        ld c,a
        ld de,22
        call .chk
        jr nz,.jump
        ld de,30
        call .chk
        jr nz,.jump
        ld a,(PY)               ; 足元の先に穴
        add a,17
        ld c,a
        ld de,18
        call TILEAT
        call SOLID
        jr z,.pit
        ld ix,EN                ; 近くの敵
        ld b,4
.e:     ld a,(ix+0)
        or a
        jr z,.n
        ld l,(ix+1)
        ld h,(ix+2)
        ld de,(PX)
        or a
        sbc hl,de
        ld a,h
        or a
        jr nz,.n
        ld a,l
        cp 46
        jr nc,.n
        ld a,(PY)
        sub (ix+3)
        add a,20
        cp 40
        jr c,.jump
.n:     ld de,6
        add ix,de
        djnz .e
        ret
.pit:   ld a,(PY)               ; 段差を降りるだけなら跳ばない
        cp TOPY+13*8-16
        ret nz
.jump:  ld a,1
        ld (TRG),a
        ld (BTN),a
        ret
.chk:   push bc
        call TILEAT
        pop bc
        cp 5
        jr z,.y
        jp SOLID
.y:     or a
        ret

; ---------------------------------------------------------------- 地形 ----
; 世界の x=(PX)+DE, y=C のマス -> A=種類  HL=地形の番地
TILEAT: ld hl,(PX)
        add hl,de
TILEHL: srl h
        rr l
        srl h
        rr l
        srl h
        rr l
        ld a,c
        sub TOPY
        jr c,.no
        rrca
        rrca
        rrca
        and 1Fh
        cp 16
        jr nc,.no
        add a,MAP/256
        ld h,a
        push hl
        ld a,(hl)
        and 7Ch
        rrca
        rrca
        ld hl,LEFT
        add a,l
        ld l,a
        jr nc,.h
        inc h
.h:     ld a,(hl)
        pop hl
        ret
.no:    xor a
        ret
; A=種類 -> NZなら乗れる (1,2,3)
SOLID:  or a
        ret z
        cp 4
        jr c,.y
        xor a
        ret
.y:     or a
        ret

; ---------------------------------------------------------------- 主人公 ----
PLAYER: ld hl,INV
        ld a,(hl)
        or a
        jr z,.i
        dec (hl)
.i:     ; 左右
        ld a,(DIRK)
        ld b,0
        cp 2
        jr c,.nx
        cp 5
        jr c,.rt
        cp 6
        jr c,.nx
        ld b,-1
        jr .nx
.rt:    ld b,1
.nx:    ld a,b
        or a
        jr nz,.mv
        ld (RUNC),a
        jr .vy
.mv:    rlca
        and 1
        ld (FACE),a
        ld hl,RUNC              ; 走り始めは2、続けると4ドットずつ
        ld a,(hl)
        cp 5
        jr nc,.fast
        inc (hl)
        ld a,2
        jr .sp
.fast:  ld a,4
.sp:    ld c,a
        bit 7,b
        jr nz,.left
        ld b,0                  ; BC=右へ
        push bc
        ld a,c
        add a,12
        ld e,a
        ld d,0
        call WALL
        pop bc
        jr nz,.vy
        ld hl,(PX)
        add hl,bc
        ld de,2010
        or a
        sbc hl,de
        jr nc,.vy
        add hl,de
        ld (PX),hl
        jr .vy
.left:  push bc
        ld a,3
        sub c
        ld e,a
        rlca
        sbc a,a
        ld d,a
        call WALL
        pop bc
        jr nz,.vy
        ld hl,(PX)
        ld b,0
        or a
        sbc hl,bc
        jr c,.vy
        ld de,(CAM)             ; 画面の左端で止まる
        push hl
        or a
        sbc hl,de
        pop hl
        jr c,.vy
        ld (PX),hl
.vy:    ; 上下
        ld a,(GND)
        or a
        jr z,.air
        ld a,(TRG)
        or a
        jr z,.fall
        ld a,-11
        ld (VY),a
        xor a
        ld (GND),a
        ld hl,SEJUMP
        call SFX
        jr .up
.air:   ld a,(VY)
        bit 7,a
        jr z,.fall
        cp -4                   ; ボタンを離したら低く
        jr nc,.up
        ld a,(BTN)
        or a
        jr nz,.up
        ld a,-4
        ld (VY),a
.up:    ld a,(VY)
        ld b,a
        ld a,(PY)
        add a,b
        cp TOPY-12
        jr nc,.u1
        ld a,TOPY-12
.u1:    ld c,a
        push bc
        ld de,5
        call TILEAT
        call SOLID
        pop bc
        jr nz,.head
        push bc
        ld de,11
        call TILEAT
        call SOLID
        pop bc
        jr nz,.head
        ld a,c
        ld (PY),a
        ld hl,VY
        inc (hl)
        jr .item
.head:  xor a
        ld (VY),a
        jr .item
.fall:  ld a,(VY)
        cp 8
        jr nc,.f1
        inc a
        ld (VY),a
.f1:    ld b,a
        ld a,(PY)
        add a,b
        ld (NEWY),a
        add a,15
        ld c,a
        push bc
        ld de,4
        call TILEAT
        call SOLID
        pop bc
        jr nz,.land
        ld de,11
        call TILEAT
        call SOLID
        jr nz,.land
        xor a
        ld (GND),a
        ld a,(NEWY)
        ld (PY),a
        cp 176
        jr c,.item
        jp PITFAL
.land:  ld a,(NEWY)             ; マスの上端にそろえる
        add a,15
        and 0F8h
        sub 16
        ld (PY),a
        xor a
        ld (VY),a
        inc a
        ld (GND),a
.item:  ; 体の中心と足元でコインととげを調べる
        ld a,(PY)
        add a,4
        ld c,a
        call .c2
        ld a,(PY)
        add a,12
        ld c,a
.c2:    push bc
        ld de,5
        call .one
        pop bc
        ld de,11
.one:   call TILEAT
        cp 4
        jr z,.coin
        cp 5
        ret nz
        jp HURT
.coin:  ld (hl),128             ; 本体と、左隣から見えている分を消す
        dec l
        ld (hl),128
        ld hl,SECOIN
        call SFX
        ld hl,COINS
        ld a,(hl)
        add a,1
        daa
        ld (hl),a
        ld b,10h
        call ADDSC
        ld a,(COINS)
        cp 15h
        ld a,6
        call z,SAYLOW
        jp HUD
; x=(PX)+DE の縦線が壁に当たるか (NZ)
WALL:   ld a,(PY)
        add a,2
        ld c,a
        call .t
        ret nz
        ld a,(PY)
        add a,8
        ld c,a
        call .t
        ret nz
        ld a,(PY)
        add a,14
        ld c,a
.t:     push de
        call TILEAT
        pop de
        jp SOLID

HURT:   ld a,(INV)
        or a
        ret nz
        ld a,45
        ld (INV),a
        ld a,-6
        ld (VY),a
        xor a
        ld (GND),a
        ld hl,SEHURT
        call SFX
        ld hl,HP
        dec (hl)
        jr z,DEAD
        call HUD
        ld a,4
        jp SAY
DEAD:   call HUD
        ld a,2
        ld (OVER),a
        ret
PITFAL: ld hl,SEHURT
        call SFX
        ld hl,HP
        dec (hl)
        jr z,DEAD
        call HUD
        ld a,5
        call SAY
        ld hl,(CAM)             ; 画面内で最初の地面の上へ戻す
        ld de,24
        add hl,de
.s:     push hl
        ld c,TOPY+13*8
        call TILEHL
        pop hl
        push hl
        call SOLID
        jr z,.n
        pop hl
        push hl
        ld de,16
        add hl,de
        call TILEHL
        call SOLID
        jr z,.n
        pop hl
        push hl
        ld c,TOPY+12*8          ; とげの上は避ける
        call TILEHL
        or a
        jr nz,.n
        pop hl
        ld (PX),hl
        ld a,TOPY+8*5
        ld (PY),a
        xor a
        ld (VY),a
        ld (GND),a
        ld a,60
        ld (INV),a
        ret
.n:     pop hl
        ld de,8
        add hl,de
        jr .s

; ---------------------------------------------------------- 画面の位置 ----
CAMERA: ld hl,(PX)
        ld de,96
        or a
        sbc hl,de
        ret c
        ld a,l
        and 0FEh
        ld l,a
        ld de,(CAM)
        push hl
        or a
        sbc hl,de
        pop hl
        ret c                   ; 戻らない
        ld de,(256-32)*8-8
        push hl
        or a
        sbc hl,de
        pop hl
        jr c,.o
        ex de,hl
.o:     ld (CAM),hl
        ret
; 通過した場所で起きること
EVENTS: ld hl,(PX)
        ld de,128*8
        or a
        sbc hl,de
        jr c,.g
        ld hl,HALF
        ld a,(hl)
        or a
        jr nz,.g
        inc (hl)
        ld a,7
        call SAYLOW
.g:     ld hl,(PX)
        ld de,237*8
        or a
        sbc hl,de
        ret c
        ld a,1
        ld (OVER),a
        ret

; ---------------------------------------------------------------- 敵 ----
; EN: 種類(0=なし 1=スライム 2=とり 3=消える) x(2) y 時間 予備  x4
SPAWN:  ld hl,(EPTR)
        ld a,(hl)
        cp 255
        ret z
        ld c,a                  ; 出る列
        ld de,(CAM)
        ld b,3
.s:     srl d
        rr e
        djnz .s
        ld a,e
        add a,33
        cp c
        ret c
        ld ix,EN
        ld b,4
        ld de,6
.f:     ld a,(ix+0)
        or a
        jr z,.ok
        add ix,de
        djnz .f
        jr .nx                  ; 空きがなければ出さない
.ok:    ex de,hl
        ld l,c
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        ld (ix+1),l
        ld (ix+2),h
        ex de,hl
        inc hl
        ld a,(hl)
        ld (ix+0),a
        inc hl
        ld a,(hl)
        ld (ix+3),a
        ld (ix+4),0
.nx:    ld hl,(EPTR)
        inc hl
        inc hl
        inc hl
        ld (EPTR),hl
        ret
ENEMYS: ld ix,EN
        ld b,4
.l:     push bc
        ld a,(ix+0)
        or a
        call nz,.one
        ld de,6
        add ix,de
        pop bc
        djnz .l
        ret
.one:   inc (ix+4)
        cp 3
        jp z,.pop
        ld de,-1
        cp 1
        jr z,.mv
        ld de,-3
.mv:    ld l,(ix+1)
        ld h,(ix+2)
        add hl,de
        ld (ix+1),l
        ld (ix+2),h
        cp 2
        jr nz,.sl
        ld a,(ix+4)             ; とりは上下に揺れる
        and 16
        ld a,1
        jr z,.b
        ld a,-1
.b:     add a,(ix+3)
        ld (ix+3),a
        jr .hit
.sl:    ld a,(ix+3)             ; スライムは足場がなければ落ちる
        add a,16
        ld c,a
        push hl
        ld de,8
        add hl,de
        call TILEHL
        call SOLID
        pop hl
        jr nz,.hit
        ld a,(ix+3)
        add a,4
        ld (ix+3),a
        cp 144                  ; 画面の下へ落ちたら消す
        jr nc,.del
.hit:   ld de,(CAM)             ; 画面の左へ出たら消す
        push hl
        or a
        sbc hl,de
        ld de,16
        add hl,de
        bit 7,h
        pop hl
        jr nz,.del
        ld de,(PX)              ; 当たり判定
        or a
        sbc hl,de
        ld de,11
        add hl,de
        ld a,h
        or a
        ret nz
        ld a,l
        cp 23
        ret nc
        ld a,(ix+3)
        ld c,a
        ld a,(PY)
        sub c                   ; 主人公y - 敵y
        add a,13
        cp 24
        ret nc
        cp 9                    ; 上から来たら踏みつけ
        jp nc,HURT
        ld a,(VY)
        dec a
        rlca
        jp c,HURT
        ld (ix+0),3
        ld (ix+4),0
        ld a,-8
        ld (VY),a
        xor a
        ld (GND),a
        ld b,50h
        call ADDSC
        call HUD
        ld hl,SESTOMP
        call SFX
        ld a,3
        jp SAYLOW
.pop:   ld a,(ix+4)
        cp 8
        ret c
.del:   ld (ix+0),0
        ret

; ---------------------------------------------------------- スプライト ----
PUTSPR: ld hl,SPRB
        ld a,(INV)              ; ダメージの後は点滅
        and 2
        jr nz,.hide
        ld a,(PY)               ; 穴の下では隠す
        cp 144
        jr nc,.hide
        ld de,(CAM)
        push hl
        ld hl,(PX)
        or a
        sbc hl,de
        ld c,l
        pop hl
        ld a,(GND)
        or a
        ld b,16                 ; 跳んでいる絵
        jr z,.p
        ld b,0
        ld a,(RUNC)
        or a
        jr z,.p
        ld a,(TICKS)
        and 4
        add a,a
        ld b,a
.p:     ld a,(FACE)
        or a
        ld a,b
        jr z,.r
        add a,24
.r:     ld d,a
        ld e,15
        ld a,(PY)
        call .put
        ld a,d
        add a,4
        ld d,a
        ld e,9
        ld a,(PY)
        call .put
        jr .en
.hide:  ld b,2
.h1:    ld (hl),209
        inc hl
        inc hl
        inc hl
        inc hl
        djnz .h1
.en:    ld ix,EN
        ld b,4
.l:     push bc
        ld a,(ix+0)
        or a
        jr z,.no
        push hl
        ld l,(ix+1)
        ld h,(ix+2)
        ld de,(CAM)
        or a
        sbc hl,de
        ld c,l
        ld a,h
        ld e,0
        or a
        jr z,.in
        inc a
        jr nz,.out
        ld a,c                  ; 左端: 32ドットずらす指定
        add a,32
        ld c,a
        ld e,80h
.in:    pop hl
        ld a,(ix+0)
        cp 3
        jr z,.pw
        cp 2
        ld d,48
        ld a,2
        jr nz,.c
        ld d,56
        ld a,13
.c:     or e
        ld e,a
        ld a,(ix+4)
        and 8
        rrca
        add a,d
        ld d,a
        jr .q
.pw:    ld d,64
        ld a,11
        or e
        ld e,a
.q:     ld a,(ix+3)
        call .put
        jr .nx
.out:   pop hl
.no:    ld (hl),209
        inc hl
        inc hl
        inc hl
        inc hl
.nx:    ld de,6
        add ix,de
        pop bc
        djnz .l
        ld (hl),208
        ld hl,1B00h
        call VWRSET
        ld hl,SPRB
        ld bc,1998h
        otir
        ret
; A=y C=x D=絵 E=色
.put:   dec a
        ld (hl),a
        inc hl
        ld (hl),c
        inc hl
        ld (hl),d
        inc hl
        ld (hl),e
        inc hl
        ret

; ---------------------------------------------------------- 点数の表示 ----
ADDSC:  ld hl,SCORE             ; B=加える点 (BCD)
        ld a,(hl)
        add a,b
        daa
        ld (hl),a
        inc hl
        ld a,(hl)
        adc a,0
        daa
        ld (hl),a
        ret
HUD:    ld hl,1800h+32+1
        call VWRSET
        ld a,(HP)
        ld c,a
        ld b,3
.h:     ld a,c
        or a
        ld a,32
        jr z,.h1
        dec c
        ld a,1
.h1:    out (98h),a
        djnz .h
        ld hl,1800h+32+10
        call VWRSET
        ld a,2
        out (98h),a
        ld a,(COINS)
        call BCD
        ld hl,CSCORE
        ld de,1800h+32+18
        call PRINT
        ld a,(SCORE+1)
        call BCD
        ld a,(SCORE)
BCD:    push af
        rrca
        rrca
        rrca
        rrca
        call .d
        pop af
.d:     and 15
        add a,"0"
        out (98h),a
        ret

; ---------------------------------------------------------------- 声 ----
SAYLOW: ld b,a                  ; 何か話している間は割り込まない
        ld a,(KYACT)
        or a
        ret nz
        ld a,b
SAY:    push ix
        push af
        ld hl,1800h+32*20       ; 字幕
        call VWRSET
        ld b,32
.c:     ld a,32
        out (98h),a
        nop
        djnz .c
        pop af
        push af
        ld hl,CAPS-33           ; 番号 x33
        ld de,33
        ld b,a
.h:     add hl,de
        djnz .h
        push hl                 ; 中央にそろえる
        ld b,0
.n:     ld a,(hl)
        inc hl
        or a
        jr z,.n1
        inc b
        jr .n
.n1:    ld a,32
        sub b
        srl a
        ld l,a
        ld h,0
        ld de,1800h+32*20
        add hl,de
        ex de,hl
        pop hl
        call PRINT
        pop af
        ld ix,SAYAPI
        call KYCALL
        ei
        pop ix
        ret

; A=3 (文字列) DE=文字列の (長さ,番地)。字幕は32文字まで。文字の形がない20h-7Fh以外は空白にする
SETCAP: cp 3
        ret nz
        push hl
        push de
        push bc
        push af
        ld a,(CAPN)
        cp 10
        jr nc,.x
        inc a
        ld (CAPN),a
        ex de,hl
        ld b,(hl)
        inc hl
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        ld de,(CAPP)
        ld a,b
        or a
        jr z,.e
        cp 33
        jr c,.l
        ld b,32
.l:     ld a,(hl)
        inc hl
        cp 32
        jr c,.s
        cp 128
        jr c,.o
.s:     ld a,32
.o:     ld (de),a
        inc de
        djnz .l
.e:     xor a
        ld (de),a
        ld hl,(CAPP)
        ld de,33
        add hl,de
        ld (CAPP),hl
.x:     pop af
        pop bc
        pop de
        pop hl
        ret

; ------------------------------------------------------ 曲と効果音 (1/60秒ごと)
SFX:    di
        ld (SEPTR),hl
        ei
        ret
BGMTOP: ld hl,BGM1
        ld (CH1),hl
        ld hl,BGM2
        ld (CH2),hl
        ld hl,BGM3
        ld (CH3),hl
        ld a,1
        ld (CH1+2),a
        ld (CH2+2),a
        ld (CH3+2),a
        ret
MUSIC:  push af
        ld hl,(SEPTR)
        ld a,h
        or a
        jr z,.nse
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        ld a,d
        inc a
        jr nz,.se
        ld h,a
        ld l,a
        ld (SEPTR),hl
        ld e,a
        jr .sv
.se:    xor a
        out (0A0h),a
        ld a,e
        out (0A1h),a
        ld a,1
        out (0A0h),a
        ld a,d
        out (0A1h),a
        ld e,(hl)
        inc hl
        ld (SEPTR),hl
.sv:    ld a,8
        out (0A0h),a
        ld a,e
        out (0A1h),a
.nse:   ld ix,CH1
        ld hl,BGM1
        call .ch
        ld ix,CH2
        ld hl,BGM2
        call .ch
        ld ix,CH3
        ld hl,BGM3
        call .ch
        ld a,(KYACT)            ; 話している間は曲を小さく
        or a
        ld a,5
        jr nz,.d
        xor a
.d:     ld (STUB+STDUCK-STUBS),a
        ld de,STUB+STREG-STUBS  ; 周期と音量を写して、まとめてSCCへ
        ld hl,CH1+3
        ldi
        ldi
        ldi
        ld hl,CH2+3
        ldi
        ldi
        ldi
        ld hl,CH3+3
        ldi
        ldi
        ldi
        call STUB
        pop af
        jp OHOOK
; IX: 位置(2) 残り時間 周期(2) 音量 大きさの基準  HL=曲の先頭
.ch:    dec (ix+2)
        jr nz,.env
        ex de,hl
.a:     ld l,(ix+0)
        ld h,(ix+1)
        ld a,(hl)
        inc a
        jr nz,.n
        ld (ix+0),e
        ld (ix+1),d
        jr .a
.n:     dec a
        inc hl
        ld c,(hl)
        inc hl
        ld (ix+0),l
        ld (ix+1),h
        ld (ix+2),c
        or a
        jr z,.rest
        add a,a
        ld l,a
        ld h,0
        ld de,NOTES
        add hl,de
        ld a,(hl)
        ld (ix+3),a
        inc hl
        ld a,(hl)
        ld (ix+4),a
        ld a,(ix+6)
.rest:  ld (ix+5),a
        ret
.env:   ld a,(ix+2)             ; ゆっくり減衰
        and 7
        ret nz
        ld a,(ix+5)
        cp 4
        ret c
        dec (ix+5)
        ret
CH1:    dw 0
        db 1
        dw 0
        db 0,8
CH2:    dw 0
        db 1
        dw 0
        db 0,5
CH3:    dw 0
        db 1
        dw 0
        db 0,7

; ---- STUB (D800h) に写して使う。ページ2をSCCに切り替えて書き込む ----
STUBS:  call STUB+STON-STUBS
        ld hl,STUB+STREG-STUBS
        ld de,9884h             ; チャンネル3,4,5の周期
        ld b,3
.f:     ldi
        ldi
        inc hl
        inc bc
        inc bc
        djnz .f
        ld hl,STUB+STREG-STUBS+2
        ld de,988Ch
        ld b,3
.v:     ld a,(STUB+STDUCK-STUBS)
        ld c,a
        ld a,(hl)
        sub c
        jr nc,.v1
        xor a
.v1:    ld (de),a
        inc de
        inc hl
        inc hl
        inc hl
        djnz .v
        jr STBK
STON:   in a,(0A8h)
        ld (STUB+STA8-STUBS),a
        and 0CFh
        ld b,a
        ld a,(KYSLT2)
        or b
        out (0A8h),a
        ld a,3Fh
        ld (9000h),a
        ret
STBK:   ld a,(KYACT)            ; 声が鳴っていれば1,2も
        or a
        jr z,.b
        ld a,3
.b:     ld b,a
        ld a,(SCCEN)
        or b
        ld (988Fh),a
        ld a,(STUB+STA8-STUBS)
        out (0A8h),a
        ret
STOFF:  call STUB+STON-STUBS
        jr STBK
STWAV:  ld de,STUB+STUBE-STUBS  ; HL=音色2つ -> いったんここへ
        ld bc,64
        ldir
        call STUB+STON-STUBS
        ld hl,STUB+STUBE-STUBS
        ld de,9840h
        ld bc,64
        ldir
        jr STBK
STA8:   db 0
STDUCK: db 0
STREG:  ds 9
STUBE:

CLOGO:  db " KOYORI RUNNER ",0
CPUSH:  db " PUSH SPACE TO START ",0
CHELP:  db "CURSOR: MOVE  SPACE: JUMP",0
CDEMO:  db "DEMO",0
COVER:  db " GAME OVER ",0
CGOAL:  db "  GOAL!!  ",0
CSCORE: db "SCORE ",0
OHOOK:  ds 5
CAPN:   db 0                    ; 受け取った字幕の数
CAPP:   dw CAPS
CAPS:   ds 330                  ; 字幕 (32文字+0) x10
OLDSP:  dw 0
LASTJ:  dw 0
FSTEP:  dw 2
WAITC:  dw 0
SEPTR:  dw 0
AUTO:   db 0
TICKS:  db 0
DIRK:   db 0
BTN:    db 1
TRG:    db 0
VAR0:
PX:     dw 0
PY:     db 0
NEWY:   db 0
VY:     db 0
GND:    db 0
FACE:   db 0
RUNC:   db 0
INV:    db 0
HP:     db 0
COINS:  db 0
SCORE:  dw 0
HALF:   db 0
OVER:   db 0
CAM:    dw 0
EPTR:   dw 0
EN:     ds 24
VAR1:
SPRB:   ds 26
        include "game-data.asm"
CODEND:
        org MAP
        include "game-gfx.asm"
GFXEND:
        org 0B000h
        include "game-map.asm"
