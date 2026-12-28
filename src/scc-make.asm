; SPDX-License-Identifier: Apache-2.0
; ============================================================================
;  1/60秒ごとの対数スペクトル -> SCCの波形 (1/30秒ごと) と PSG雑音の値
; ============================================================================
; SPECT の結果から今回の値を作る。Cy=1: 容量不足
TICK:   ld hl,SLOT              ; 自然な順に並べ直す
        ld de,NV+1
        ld b,32
.o:     push bc
        ld a,(hl)
        inc hl
        push hl
        add a,SPV&255
        ld l,a
        ld h,SPV/256
        ld a,(hl)
        ld (de),a
        ld a,l
        add a,32
        ld l,a
        ld c,(hl)
        ld a,e
        ld b,a
        add a,30h
        ld e,a
        ld a,c
        ld (de),a
        ld e,b
        inc de
        pop hl
        pop bc
        djnz .o
        ld a,(NV+1)
        ld (NV),a
        ld a,(NV+32)
        ld (NV+33),a
        ld a,(NU+1)
        ld (NU),a
        ld a,(NU+32)
        ld (NU+33),a
        ; --- 電力 ---
        ld hl,NU+1
        ld b,16
        call PWR
        ld (EL8),a
        ld a,c
        push af
        ld hl,NU+17
        ld b,16
        call PWR
        ld (EH8),a
        pop af
        cp c
        jr nc,.m
        ld a,c
.m:     push af                 ; 無声の最大
        ld hl,NV+1
        ld b,32
        call PWR
        ld (EV8),a
        ld a,c
        ld (PMX),a
        pop af                  ; 有声より24dB以上小さければ省く
        cp 32
        jr c,.nu
        ld e,a
        ld a,c
        sub 64
        jr c,.u
        cp e
        jr nc,.nu
.u:     ld a,(EL8)
        ld c,a
        ld a,(EH8)
        call LADD
        jr .se
.nu:    xor a
.se:    ld (E8),a
        call DECIDE
        call HARM
EMIT:   ; --- 偶数回なら波形を作り、前の2回分を保存 ---
        ld a,(ODD)
        xor 1
        ld (ODD),a
        jr nz,.even
        ld hl,TKN               ; 奇数回: 取っておく
        ld de,TKO
        ld bc,20
        ldir
        or a
        ret
.even:  call WAVE
        ld a,(FIRST)
        or a
        ld a,0
        ld (FIRST),a
        call z,RECORD
        ret c
        ld hl,TKN
        ld de,TKP
        ld bc,20
        ldir
        ld hl,WVN
        ld de,WVP
        ld c,33
        ldir
        or a
        ret
; 無音の1回分
SILENT: ld hl,TKN
        ld de,TKN+1
        ld bc,19
        ld (hl),b
        ldir
        ld hl,440
        ld (TKN+1),hl
        ret

; HL=スペクトル B=個数 -> A=8*log2(電力の和) C=最大
PWR:    push hl
        push bc
        xor a
.m:     cp (hl)
        jr nc,.m1
        ld a,(hl)
.m1:    inc hl
        djnz .m
        pop bc
        ld c,a
        pop hl
        or a
        ret z
        ld de,0
.s:     ld a,c
        sub (hl)
        cp 64
        jr nc,.n
        push hl
        ld hl,EXPQ
        add a,l
        ld l,a
        jr nc,.h
        inc h
.h:     ld a,(hl)
        add a,e
        ld e,a
        jr nc,.p
        inc d
.p:     pop hl
.n:     inc hl
        djnz .s
        ld b,c
.sh:    ld a,d
        or a
        jr z,.e
        srl d
        rr e
        ld a,b
        add a,8
        ld b,a
        jr .sh
.e:     ld a,e
        rrca
        rrca
        rrca
        rrca
        and 7
        ld hl,L8T
        add a,l
        ld l,a
        jr nc,.h2
        inc h
.h2:    ld a,b
        add a,(hl)              ; 表は負の値
        ret
; 対数のままの足し算: A,C -> A (HL破壊)
LADD:   cp c
        jr nc,.k
        ld h,a
        ld a,c
        ld c,h
.k:     ld h,a                  ; H=大 C=小
        sub c
        cp 48
        ld l,h
        ld a,l
        ret nc
        push de
        ld e,a
        sub c
        ld hl,PWT
        add a,l
        ld l,a
        jr nc,.h
        inc h
.h:     ld a,e
        add a,(hl)
        pop de
        ret nc
        ld a,255
        ret

; ------------------------------------------- 雑音の鳴らし方を決める ----
; TKN の種類と雑音、(BRTH) を決める
DECIDE: xor a
        ld (BRTH),a
        ld (TKN+3),a
        ld a,(PMX)
        cp 32
        ld a,0
        ccf
        adc a,a
        ld (TKN),a              ; 有声成分があれば1
        ld a,(E8)
        cp 68
        jr c,.off
        ld a,(EV8)              ; D=有声の電力-12dB相当
        sub 16
        jr nc,.d
        xor a
.d:     ld d,a
        ld a,(SEG)
        or a
        jr z,.new
        ld a,(E8)
        cp d
        jr nc,.on               ; 続いている雑音
.off:   xor a
        ld (SEG),a
        ld (LVOL),a
        ret
.new:   ld a,(PIDX)
        ld l,a
        ld h,PH/256
        ld b,(hl)
        inc l
        ld c,(hl)               ; C=次の音素
        ld a,b
        cp pPAU+1
        jr c,.sf
        call ISVOW
        jr c,.sf
        ld hl,EV8
        ld a,(E8)
        cp (hl)
        jr c,.off
        ld hl,PHN               ; 子音の始まり: 種類を選ぶ
        ld a,b
        add a,l
        ld l,a
        jr nc,.h
        inc h
.h:     ld a,(hl)
        cp 255
        jr nz,.st
        ld a,b
        cp pK
        jr nz,.nk
        ld a,c                  ; 「か」「く」「こ」の k は低い音
        cp pA
        jr z,.lo
        cp pO
        jr z,.lo
        cp pU
        jr z,.lo
.nk:    ld a,(EL8)
        ld c,a
        ld a,(EH8)
        sub c
        jr c,.lo                ; 低い帯域に集中: SCCで鳴らす
        ld c,0
        cp 16
        jr nc,.st2
        inc c
        cp 8
        jr nc,.st2
        inc c
.st2:   ld a,c
.st:    inc a
        ld (SEG),a
        jr .on
.lo:    ld a,255
        ld (SEG),a
        jr .on
.sf:    ld a,(E8)               ; 母音の終わりの息は、声の減衰に置き換える
        cp d
        jr c,.off
        ld a,1
        ld (BRTH),a
        ld (TKN),a
        jr .off
.on:    ld a,(SEG)
        cp 255
        jr z,.scc
        dec a                   ; PSG: 音量 = (E8+定数)/8
        ld c,a
        add a,a
        ld hl,NPC
        add a,l
        ld l,a
        jr nc,.h2
        inc h
.h2:    ld e,(hl)
        inc hl
        ld d,(hl)
        ld a,(E8)
        ld l,a
        ld h,0
        add hl,de               ; HL=音量x8
        ld b,0
        bit 7,h
        jr nz,.vz
        ld a,h
        or a
        jr nz,.vm
        ld a,l
        cp 120
        jr c,.v1
.vm:    ld l,120
.v1:    ld a,(LVOL)             ; 前の音量に近ければ変えない
        or a
        jr z,.v2
        ld b,a
        add a,a
        add a,a
        add a,a
        sub l
        add a,6
        cp 13
        jr c,.vz
.v2:    ld a,l
        add a,4
        rrca
        rrca
        rrca
        and 15
        ld b,a
.vz:    ld a,b
        ld (LVOL),a
        or a
        ret z
        ld a,c
        add a,a
        add a,a
        add a,a
        add a,a
        or b
        ld (TKN+3),a
        ret
.scc:   ld a,(EV8)              ; 声より強い間だけSCCを雑音に使う
        ld c,a
        ld a,(E8)
        add a,26
        jr c,.k
        cp c
        ret c
        ret z
.k:     ld a,2
        ld (TKN),a
        ret

; --------------------------------------- 倍音15個の対数振幅と分周値 ----
HARM:   ld hl,(F0S)             ; >>7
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
.p2:    push hl
        ld de,LF0
        add hl,de
        ld a,(hl)
        ld (CURT),a             ; 基音の高さによる補正
        pop hl
        add hl,hl
        push hl
        ld de,HSTP
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        ld (HINC),de
        pop hl
        ld de,SPER
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        ld (TKN+1),de
        ld a,(TKN)
        cp 2
        jr nz,.nk
        call RAND               ; 雑音: 157-190Hzで毎回変える
        ld a,l
        and 127
        cp 124
        jr c,.r
        sub 64
.r:     ld l,a
        ld h,0
        ld de,588
        add hl,de
        ld (TKN+1),hl
        ld hl,348
        ld (HINC),hl
.nk:    ld hl,0
        ld (HACC),hl
        ld de,TKN+4
        ld b,15
.l:     push bc
        push de
        ld hl,(HACC)
        ld de,(HINC)
        add hl,de
        ld (HACC),hl
        ld a,(TKN)
        or a
        jr z,.zero
        ld a,h
        cp 32
        jr nc,.zero
        ld a,(TKN)
        cp 2
        jr z,.k
        ld de,NV
        call GETL
        ld c,a
        or a
        jr z,.v0
        ld a,(CURT)
        add a,c
        jr nc,.v0
        ld a,255
.v0:    ld c,a
        ld a,(BRTH)
        or a
        ld a,c
        jr z,.t
        push bc
        ld de,NU
        call GETL
        pop bc
        add a,26
        jr nc,.b
        ld a,255
.b:     call LADD
        jr .t
.k:     ld de,NU
        call GETL
        add a,30
        jr nc,.t
        ld a,255
.t:     ld c,a                  ; 3.5kHzから上を絞る
        ld hl,(HACC)
        ld a,h
        sub 28
        ld a,c
        jr c,.w
        ld a,h
        sub 28
        ld h,a
        add hl,hl
        add hl,hl
        add hl,hl
        ld a,h
        ld hl,TAP
        add a,l
        ld l,a
        jr nc,.h
        inc h
.h:     ld a,c
        sub (hl)
        jr nc,.w
.zero:  xor a
.w:     pop de
        ld (de),a
        inc de
        pop bc
        djnz .l
        ret
; DE=スペクトル (HACC)=位置 Q8 -> A=補間した値
GETL:   ld hl,(HACC)
        ld a,l
        rrca
        rrca
        rrca
        rrca
        and 15
        ld l,h
        ld h,0
        add hl,de
        ld c,(hl)
        inc hl
        ld e,(hl)
        jp LERP
RAND:   ld hl,(RNG)             ; xorshift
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
        ret

; ------------------------------------------------- 倍音 -> 波形33点 ----
WAVE:   ld hl,TKN+4             ; 最大のオクターブを上端へそろえる
        ld b,15
        xor a
.m:     cp (hl)
        jr nc,.m1
        ld a,(hl)
.m1:    inc hl
        djnz .m
        cp 80                   ; 聞こえない大きさ
        jr nc,.ok
        xor a
        ld (TKN),a
        ld hl,WVN
        ld de,WVN+1
        ld bc,32
        ld (hl),a
        ldir
        ret
.ok:    rrca
        rrca
        rrca
        rrca
        and 15
        ld c,a
        ld a,15
        sub c
        ld (SHFT),a
        ld a,(TKN)
        cp 2
        ld hl,0
        jr nz,.one
        call RAND               ; 雑音: 倍音の符号をでたらめにする
        ld (MASK),hl
        call XFORM              ; 符号が負の分
        ld hl,EB
        ld de,EB2
        ld bc,66
        ldir
        ld hl,(MASK)
        ld a,l
        cpl
        ld l,a
        ld a,h
        cpl
        ld h,a
        ld (MASK),hl
        call XFORM
        ld hl,EB
        ld de,EB2
        ld b,33
.d:     ld a,(de)
        ld c,a
        ld a,(hl)
        sub c
        ld (hl),a
        inc hl
        inc de
        ld a,(de)
        ld c,a
        ld a,(hl)
        sbc a,c
        ld (hl),a
        inc hl
        inc de
        djnz .d
        jr .q
.one:   ld (MASK),hl
        call XFORM
.q:     ld hl,EB                ; 右へSHFT、四捨五入、±127で止める
        ld de,WVN
        ld b,33
.o:     push bc
        ld c,(hl)
        inc hl
        ld b,(hl)
        inc hl
        push hl
        ld l,c
        ld h,b
        ld a,(SHFT)
        or a
        jr z,.s0
        ld b,a
        dec b
        jr z,.s1
.sh:    sra h
        rr l
        djnz .sh
.s1:    inc hl
        sra h
        rr l
.s0:    ld a,h
        rlca
        ld a,l
        jr c,.ng
        cp 128
        jr nc,.p1
        ld a,h
        or a
        ld a,l
        jr z,.st
.p1:    ld a,127
        jr .st
.ng:    cp 129
        jr c,.n1
        ld a,h
        inc a
        ld a,l
        jr z,.st
.n1:    ld a,129
.st:    ld (de),a
        inc de
        pop hl
        pop bc
        djnz .o
        ret

; (MASK) のビットが0の倍音だけを余弦変換 -> EB[0..32]
XFORM:  ld hl,SPV+16
        ld b,16
        xor a
.z:     ld (hl),a
        inc l
        djnz .z
        ld a,(SHFT)
        add a,a
        add a,a
        add a,a
        add a,a
        ld c,a
        ld de,TKN+4
        ld ix,HSLT
        ld b,15
        ld hl,(MASK)
.f:     srl h
        rr l
        jr c,.n
        push hl
        ld a,(ix+0)
        add a,SPV&255
        ld l,a
        ld h,SPV/256
        ld a,(de)
        or a
        jr z,.n0
        add a,c
        ld (hl),a
.n0:    pop hl
.n:     inc ix
        inc de
        djnz .f
        exx
        ld b,0
        exx
        xor a                   ; n=0..8  (8,16,24) ± (4,12,20,28)
.sa:    ld (NCNT),a
        add a,a
        add a,a
        ld l,a
        add a,a
        ld (DSTP),a
        ld ixl,a
        ld e,SPV+24&255
        call SUM4
        push hl
        ld a,(DSTP)
        ld l,a
        ld ixl,a
        ld e,SPV+28&255
        call SUM4
        pop de
        ld a,(NCNT)
        ld c,16
        call BUTTER
        ld a,(NCNT)
        inc a
        cp 9
        jr c,.sa
        xor a                   ; n=0..16  (2,6,..30)
.sb:    ld (NCNT),a
        add a,a
        ld l,a
        add a,a
        ld ixl,a
        ld e,SPV+16&255
        call SUM8
        ex de,hl
        ld a,(NCNT)
        call GETEB
        ld a,(NCNT)
        ld c,32
        call BUTTER
        ld a,(NCNT)
        inc a
        cp 17
        jr c,.sb
        ret

; ------------------------------------------------------ 2回分を保存 ----
; TKP(偶数) TKO(奇数) TKN(次の偶数) から1件書く。
;  +0 印: bit3-4 書き換えの分割数 (1,2,4,8回) bit0-1 奇数回の波形 (0=前のまま 1=前後の平均 2=次) bit2 波形あり bit6,7 分周値の上位
;  +1,+2 分周値  +3,+4 雑音  +5.. 波形33 (bit2が1のとき)
RECORD: ld a,(TKP)
        ld b,a
        ld a,(TKO)
        ld c,a
        ld a,(TKN)
        cp c
        jr nz,.a
        cp b
        jr nz,.nx
        or a
        jr z,.pv
        call CHOOSE
        jr .ok
.a:     ld a,b
        cp c
        jr z,.pv
        ld hl,(TKP+1)           ; 隣と種類が違う: 前のまま
        ld (TKO+1),hl
.pv:    ld e,0
        jr .ok
.nx:    ld e,2
.ok:    ld a,b
        or a
        jr z,.nw
        set 2,e
.nw:    ld hl,(TKP+1)
        call PER8
        jr nc,.p1
        set 6,e
.p1:    ld d,a
        ld hl,(TKO+1)
        call PER8
        jr nc,.p2
        set 7,e
.p2:    ld l,a
        call WDIFF              ; 前の記録の波形からの変化 -> 分割数 bit3-4
        rlca
        rlca
        rlca
        or e
        call PUTB
        ret c
        ld a,d
        call PUTB
        ret c
        ld a,l
        call PUTB
        ret c
        ld a,(TKP+3)
        call PUTB
        ret c
        ld a,(TKO+3)
        call PUTB
        ret c
        bit 2,e
        ret z
        ld hl,WVP
        ld b,33
.w:     ld a,(hl)
        inc hl
        call PUTB
        ret c
        djnz .w
        ret
; WVP と WVQ の最大の差 -> A=0..3 (8,16,32以下、それより上)。WVQ=WVP にする
WDIFF:  push hl
        push de
        ld hl,WVP
        ld de,WVQ
        ld bc,2100h
.l:     ld a,(de)
        sub (hl)
        jp po,.a
        ld a,127
.a:     jp p,.p
        neg
.p:     cp c
        jr c,.n
        ld c,a
.n:     ld a,(hl)
        ld (de),a
        inc hl
        inc de
        djnz .l
        ld a,c
        ld c,3
        cp 33
        jr nc,.e
        dec c
        cp 17
        jr nc,.e
        dec c
        cp 9
        jr nc,.e
        dec c
.e:     ld a,c
        pop de
        pop hl
        ret
; HL=分周値 -> A=(HL-200) の下位、Cy=1なら256以上 (A=HL-456)
PER8:   push de
        ld de,0-200
        add hl,de
        pop de
        ld a,h
        or a
        ld a,l
        ret z
        scf
        ret
; 奇数回に最も近い波形を E=0..2 で返す (B,C保存)
CHOOSE: push bc
        ld ix,TKP+4
        ld hl,0                 ; HL'=前 DE'=平均 BC'=次 との差
        ld d,h
        ld e,l
        ld b,h
        ld c,l
        exx
        ld b,15
.l:     push bc
        ld a,(ix+0)
        call .fl
        ld d,a                  ; D=前
        ld a,(ix+40h)
        call .fl
        ld e,a                  ; E=次
        ld a,(ix+20h)
        call .fl
        ld c,a                  ; C=今
        ld a,d
        call .df
        exx
        add a,l
        ld l,a
        jr nc,$+3
        inc h
        exx
        ld a,e
        call .df
        exx
        add a,c
        ld c,a
        jr nc,$+3
        inc b
        exx
        ld a,d                  ; 平均の対数
        sub e
        jr nc,.g
        neg
        ld d,e
.g:     cp 64
        jr c,.g1
        ld a,63
.g1:    ld hl,AVT
        add a,l
        ld l,a
        jr nc,.g2
        inc h
.g2:    ld a,d
        sub (hl)
        call .df
        exx
        add a,e
        ld e,a
        jr nc,$+3
        inc d
        exx
        inc ix
        pop bc
        djnz .l
        exx
        ld a,0                  ; 小さいものを選ぶ
        push hl
        or a
        sbc hl,de
        pop hl
        jr c,.c1
        ex de,hl
        ld a,1
.c1:    or a
        sbc hl,bc
        jr c,.c2
        ld a,2
.c2:    exx
        ld e,a
        pop bc
        ret
.fl:    cp 100                  ; 聞こえない小ささは区別しない
        ret nc
        ld a,100
        ret
.df:    sub c
        ret nc
        neg
        ret
