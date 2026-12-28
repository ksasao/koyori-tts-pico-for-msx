; SPDX-License-Identifier: Apache-2.0
; ============================================================================
;  SCC再生。1/60秒ごとの割り込みで、次の波形へ少しずつ書き換える
;  SCCのチャンネル1,2を半目盛りずらして重ね、階段状の波形から出る高い音を打ち消す
; ============================================================================
; --------------------------------------------------- KYSAY / KYWAIT / KYSTOP
KYSAY:  push hl
        call CHKSIG
        call STOPIT
        pop hl
        call GETNO
        ld a,")"
        call NEED
        push hl
        call SAYDE
        jp c,FCERR
        pop hl
        or a
        ret
SAYNO:  cp NLINE
        ccf
        ret c
        push af
        call STOPIT
        pop af
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        ld de,DIR
        add hl,de
        ex de,hl
; DE=目次の位置。Cy=1: 未登録
SAYDE:  ex de,hl
        ld e,(hl)               ; 位置
        inc hl
        ld d,(hl)
        inc hl
        ld c,(hl)               ; 長さ
        inc hl
        ld b,(hl)
        ld a,b
        or c
        scf
        ret z                   ; 未登録
        ld hl,BUFEND-BUF
        or a
        sbc hl,bc
        ret c
        ex de,hl
        call VSET               ; VRAM -> RAM
        ld hl,BUF
        call VREAD
        call VREST
        ld hl,BUF
        ld (RP),hl
        ld hl,STP               ; 波形は0から
        ld b,33
.z:     xor a
        ld (hl),a
        inc hl
        ld (hl),a
        inc hl
        ld (hl),128             ; 四捨五入用
        inc hl
        ld (hl),a
        inc hl
        djnz .z
        xor a
        ld (TOG),a
        ld (NZ),a
        ld (ENDF),a
        inc a
        ld (NDLY),a
        ld (ZCUR),a
        xor a
        ld (PSEL),a
        ld a,13
        ld (NDLB),a
        ld hl,NOFF+13*14
        ld (OFFB),hl
        ld hl,440               ; 声の周期の中ほど
        ld (NEWP),hl
        di
        call SCCON
        ld a,20h                ; 最初の周期の書き込みで2つのチャンネルの頭をそろえる
        ld (SCCT),a
        ld a,15
        ld (SCCV),a
        ld (SCCV+1),a
        ld a,(SCCEN)            ; チャンネル1,2を鳴らす。他はBGM側の指定に従う
        or 3
        ld (SCCV+5),a
        ld hl,SCCW
        ld b,64
.w:     ld (hl),0
        inc hl
        djnz .w
        call SCCOFF
        ld hl,HTIMI             ; 割り込みを受け取る
        ld de,OHOOK
        ld bc,5
        ldir
        ld a,1
        ld (ACT),a
        ld a,0F7h               ; RST 30h
        ld (HTIMI),a
        call MYSLOT
        ld (HTIMI+1),a
        ld hl,HANDLE
        ld (HTIMI+2),hl
        ld a,0C9h
        ld (HTIMI+4),a
        ei
        or a
        ret
KYWAIT: call CHKSIG
.w:     ld a,(ACT)
        or a
        ret z
        call BRK
        jr nc,.w
        or a
        ret
KYSTOP: call CHKSIG
        push hl
        call STOPIT
        pop hl
        or a
        ret
STOPIT: ld a,(ACT)
        or a
        ret z
        di
        call SCCON
        call QUIET
        call SCCOFF
        ei
        ret
; 前回の再生のフックが残っていれば外す (変数の内容は信用しない)
UNHOOK: ld a,(HTIMI)
        cp 0F7h
        jr nz,.n
        ld hl,(HTIMI+2)
        ld de,HANDLE
        or a
        sbc hl,de
        jr nz,.n
        ld a,(SIG)
        cp 4Bh
        call z,STOPIT
.n:     xor a
        ld (ACT),a
        ld (NZ),a
        ret
; 音を止めてフックを戻す (割り込み禁止、SCC選択済みで呼ぶ)
QUIET:  xor a
        ld (SCCV),a
        ld (SCCV+1),a
        ld (ACT),a
        ld a,(SCCEN)
        ld (SCCV+5),a
        ld a,10                 ; PSG チャンネルCを元に戻す
        out (0A0h),a
        xor a
        out (0A1h),a
        ld a,7
        out (0A0h),a
        in a,(0A2h)
        or 20h
        and 0FBh
        out (0A1h),a
        ld hl,OHOOK
        ld de,HTIMI
        ld bc,5
        ldir
        ret
; このROMのスロット番号 -> A
MYSLOT: in a,(0A8h)
        rrca
        rrca
        and 3
        ld c,a
        ld b,0
        ld hl,EXPTBL
        add hl,bc
        ld a,(hl)
        and 80h
        or c
        ret p
        ld e,a
        ld hl,SLTTBL
        add hl,bc
        ld a,(hl)
        and 0Ch                 ; ページ1の副スロット
        or e
        ret
; ページ2にこのROMを出してSCCを選ぶ / 戻す
SCCON:  call MYSLOT             ; 副スロットも合わせるためBIOSを使う
        push af
        in a,(0A8h)
        ld (SAVA8),a
        pop af
        ld h,80h
        call 0024h              ; ENASLT
        di
        ld a,3Fh
        ld (SCCBNK),a
        ret
SCCOFF: ld a,(SAVA8)
        out (0A8h),a
        ret
SAVA8   equ AREA+36

; ------------------------------------------------------------ 割り込み ----
; 周期は目盛りの変わり目の直後に書く (書くと目盛りの先頭へ戻り、波形がずれるため)。
; 待ち回数は前回の割り込みで計算しておき、ここから書くまでの命令数を毎回同じにする。
HANDLE: push af                 ; A=VDPの状態。元のフックへそのまま渡す
        in a,(0A8h)
        push af
        and 0CFh
        ld b,a
        ld a,(SLOT2)
        or b
        out (0A8h),a
        ld a,3Fh
        ld (SCCBNK),a
        ld hl,(NEWP)
        ld de,SCCF+3
        ld a,(NDLY)
        ld b,a
.d1:    djnz .d1
        ld a,h
        ld (SCCF+1),a
        ld a,l
        ld (SCCF),a             ; <- 時刻の基準
        ld a,(NDLB)             ; 基準から 47+14n クロック後にチャンネル2へ書く
        ld b,a
.d2:    djnz .d2
        ld a,h
        ld (de),a
        dec de
        ld a,l
        ld (de),a
        xor a
        ld (SCCT),a
        ld a,(ENDF)
        or a
        jr nz,.fin
        call TARGET
        push af
        call NOISE
        pop af
        call nz,MORPH
        call NEXT
.fx:    pop af
        out (0A8h),a
        pop af
        jp OHOOK                ; 元のフックへ
.fin:   call QUIET
        jr .fx
NDLB    equ AREA+37             ; チャンネル2を書くまでの待ち回数
ZCUR    equ AREA+38             ; 今の波形がすべて0なら1
NOFF    equ 47                  ; 待ち0回のときの、基準からチャンネル2までのクロック

NOISE:  ld a,(NZ)
        ld c,a
        and 15
        ld b,a
        ld a,10
        out (0A0h),a
        ld a,b
        out (0A1h),a
        or a
        ret z
        ld a,c
        rrca
        rrca
        rrca
        rrca
        and 15
        ld e,a
        ld d,0
        ld hl,NPT
        add hl,de
        ld a,6
        out (0A0h),a
        ld a,(hl)
        out (0A1h),a
        ld a,7                  ; チャンネルCを雑音だけにする
        out (0A0h),a
        in a,(0A2h)
        or 4
        and 0DFh
        out (0A1h),a
        ret

; 今回の目標の波形を TGT に、雑音を NZ に。Z=波形は前のまま
TARGET: ld hl,(RP)
        ld a,(hl)
        inc a
        jr nz,.go
        ld (NZ),a               ; 終わり
        ld a,3
        ld (SHN),a
        ld a,1
        ld (ENDF),a
        jr .zero
.go:    dec a
        ld c,a                  ; C=印
        inc hl
        inc hl
        inc hl
        ld a,(TOG)
        xor 1
        ld (TOG),a
        jr z,.odd
        ld a,(PSEL)             ; 前回すでにこの波形になっていれば何もしない
        call SHSET
        ld a,(hl)
        ld (NZ),a
        inc hl
        inc hl
        ld a,(PSEL)
        cp 2
        ret z
        bit 2,c
        jr z,.zero
.cp:    ld de,TGT
        rept 33
        ldi
        endm
        xor a
        ld (ZCUR),a
        inc a
        ret
.zero:  ld a,(ZCUR)             ; すでに無音なら何もしない
        xor 1
        ret z
        ld (ZCUR),a
        ld hl,TGT
        ld de,TGT+1
        ld bc,32
        ld (hl),b
        ldir
        ret                     ; NZ のまま
.odd:   inc hl
        ld a,(hl)
        ld (NZ),a
        inc hl
        ex de,hl                ; DE=今の波形  HL=次の記録
        ld hl,0
        bit 2,c
        jr z,.o1
        ld l,33
.o1:    add hl,de
        ld (RP),hl
        ld a,c
        and 3
        ld (PSEL),a
        ret z
        ld a,(hl)
        inc a
        jr z,.zero
        dec a
        ld b,a                  ; B=次の印
        push bc
        ld c,a
        ld a,(PSEL)
        call SHSET
        pop bc
        ld a,c
        ld c,5
        push bc
        ld b,0
        add hl,bc               ; HL=次の波形
        pop bc
        rrca
        jr c,.av
        bit 2,b
        jr z,.zero
        jp .cp
.av:    exx                     ; 前後の平均
        ld hl,TGT
        ld b,33
        exx
.al:    ld a,(de)
        inc de
        add a,(hl)              ; 符号つき8bit同士の平均: 桁あふれを符号で補う
        inc hl
        jp pe,.ov
        sra a
        jr .aw
.ov:    rra
.aw:    exx
        ld (hl),a
        inc hl
        dec b
        exx
        jr nz,.al
        xor a
        ld (ZCUR),a
        inc a
        ret

; 書き換えの分割数 2^SHN: C=変化した先の印 (bit3-4) A=間の扱い (1なら半分ずつ)
SHSET:  ld b,a
        ld a,c
        rrca
        rrca
        rrca
        and 3
        dec b
        jr nz,.a
        sub 1
        jr nc,.a
        xor a
.a:     ld (SHN),a
        ret
PSEL    equ AREA+41

; 差x256 を2^Nで割った増分を33個求める。HL=STP+3 DE=TGT IXL=33
STEPS   equ $
S3:     ld a,(de)
        inc e
        sub (hl)
        ld c,a
        rla
        jp po,.a                ; 桁あふれなら符号は逆
        ccf
.a:     ld a,c
        rra
        rr b
        sra a
        rr b
        sra a
        rr b
        dec l
        dec l
        ld (hl),a
        dec l
        ld a,b
        and 0E0h
        ld (hl),a
        ld a,l
        add a,7
        ld l,a
        dec ixl
        jr nz,S3
        ret
S2:     ld a,(de)
        inc e
        sub (hl)
        sra a
        rr b
        sra a
        rr b
        dec l
        dec l
        ld (hl),a
        dec l
        ld a,b
        and 0C0h
        ld (hl),a
        ld a,l
        add a,7
        ld l,a
        dec ixl
        jr nz,S2
        ret
S1:     ld a,(de)
        inc e
        sub (hl)
        sra a
        rr b
        dec l
        dec l
        ld (hl),a
        dec l
        ld a,b
        and 80h
        ld (hl),a
        ld a,l
        add a,7
        ld l,a
        dec ixl
        jr nz,S1
        ret
S0:     ld b,33
.a:     ld a,(de)
        inc e
        sub (hl)
        dec l
        dec l
        ld (hl),a
        dec l
        ld (hl),0
        ld a,l
        add a,7
        ld l,a
        djnz .a
        ret

; 今の波形 -> TGT へ、変化の大きさに応じて 1,2,4,8 回に分けて書き換える
MORPH:  ld hl,STP+3
        ld de,TGT
        ld ixl,33
        ld a,(SHN)
        or a
        jr z,.k0
        dec a
        jr z,.k1
        dec a
        jr z,.k2
        call S3
        jr .run
.k2:    call S2
        jr .run
.k1:    call S1
        jr .run
.k0:    call S0
.run:   ld a,(SHN)
        ld b,a
        ld a,1
        inc b
        dec b
        jr z,.r1
.r0:    add a,a
        djnz .r0
.r1:    ld c,a
        ld (SAVSP),sp
.pass:  ld sp,STP
N       equ 0
        rept 33
        pop de
        pop hl
        add hl,de
        push hl
        inc sp
        inc sp
        ld a,h
        ld (SCCW+(N&1)*32+(N>>1)),a
        ld (SCCW+(N&1)*32+((32-(N&1)-(N>>1))&31)),a
N       equ N+1
        endm
        dec c
        jp nz,.pass
        ld sp,(SAVSP)
        ret
SHN     equ AREA+39

; 次の割り込みで書く周期と、待ち回数を求める
NEXT:   ld hl,(NEWP)
        inc hl
        ld b,h
        ld c,l                  ; BC=今の周期
        ld hl,(RP)
        ld a,(hl)
        cp 0FFh
        jr z,.k
        ld e,a
        inc hl
        ld a,(TOG)
        or a
        ld a,e
        jr z,.e
        inc hl
        rlca
        jr .c
.e:     rlca
        rlca
.c:     ld e,(hl)
        ld d,0
        ld hl,200
        jr nc,.l
        inc h
.l:     add hl,de
        ld (NEWP),hl
.k:     ; 前に書いてから次の割り込みまでの経過を、周期で割った余り
        ld a,(NDLY)
        ld l,a
        ld h,0
        ld d,h
        ld e,l
        add hl,hl
        add hl,hl
        add hl,hl
        or a
        sbc hl,de
        add hl,hl               ; x14
        ex de,hl
        ld hl,(FRMCLK)
        or a
        sbc hl,de
        ld a,(FRMHI)
        ld e,a
        ld d,0
        ld a,16
.dv:    add hl,hl
        rl e
        rl d
        ex de,hl
        or a
        sbc hl,bc
        jr nc,.d1
        add hl,bc
        ex de,hl
        jr .d2
.d1:    ex de,hl
        inc l
.d2:    dec a
        jr nz,.dv
        ld hl,80                ; 変わり目の80クロック後まで待つ (上位と下位の2回に分けて書く分を含む)
        or a
        sbc hl,de
        jr z,.w1
        jr nc,.w2
.w1:    add hl,bc
.w2:    push hl
        ld de,13
        add hl,de
        ld c,14
        call DIV8
        ld a,l
        ld (NDLY),a
        ld h,0
        ld d,h
        ld e,l
        add hl,hl
        add hl,hl
        add hl,hl
        or a
        sbc hl,de
        add hl,hl
        pop de
        or a
        sbc hl,de               ; 待ちすぎた分 0..13
        ld de,80-44
        add hl,de
        ex de,hl                ; DE=戻る量-32
        ld hl,(OFFB)            ; チャンネル2の変わり目 + 余裕44
        or a
        sbc hl,de
        ex de,hl
        ld hl,(NEWP)            ; 半目盛り
        inc hl
        srl h
        rr l
        push hl
        or a
        sbc hl,de
        pop hl
        jr nc,.m
        ex de,hl
.m:     ld de,13-NOFF
        add hl,de
        ld c,14
        call DIV8
        ld a,l
        ld (NDLB),a
        ld h,0
        ld d,h
        ld e,l
        add hl,hl
        add hl,hl
        add hl,hl
        or a
        sbc hl,de
        add hl,hl
        ld de,NOFF
        add hl,de
        ld (OFFB),hl
        ret
FRMHI   equ AREA+40             ; 割り込み周期の bit16
