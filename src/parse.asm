; SPDX-License-Identifier: Apache-2.0
; ============================================================================
;  文字列 -> 音素列。MSXのかな(ひらがな/カタカナ、゛゜は別文字)とローマ字に対応
;  記号: ^ アクセントの山 / 空白 | / ・ 句の区切り / 、 , 。 . ! ? 間
; ============================================================================
; 次の1文字 -> A (終わりなら Cy=1)。PEEKは進めない
PEEK:   ld a,(SLEN)
        or a
        scf
        ret z
        ld hl,(SPTR)
        ld a,(hl)
        cp 128
        jr c,.asc
        cp 0A0h                 ; ひらがな 86-9F,E0-FD -> カタカナ A6-BF,C0-DD
        jr c,.hi
        cp 0E0h
        jr c,.ok
.hi:    xor 20h
.ok:    or a
        ret
.asc:   cp "A"
        jr c,.ok
        cp "Z"+1
        jr nc,.ok
        or 20h
        ret
ADV:    push hl
        ld hl,(SPTR)
        inc hl
        ld (SPTR),hl
        ld hl,SLEN
        dec (hl)
        pop hl
        ret

PARSE:  xor a
        ld (NPH),a
        ld (MORA),a
        ld (TOPM),a
        ld (PHR0),a
        ld (GOPEN),a
        ld a,NONE
        ld (LASTV),a
.next:  call PEEK
        jr c,.end
        call ADV
        call ONECH
        ret c
        jr .next
.end:   ld a,"."
        call ONECH
        ret c
        ld a,(NPH)
        or a
        ret z
        ld c,pPAU               ; 最後の無音
        call ADDPH
        or a
        ret

; A=文字。Cy=1なら読めない
ONECH:  cp 0A6h
        jp nc,KANA
        ld hl,SEPTAB
        ld b,SEPN
.s:     cp (hl)
        inc hl
        jr z,.sep
        inc hl
        djnz .s
        cp "^"
        jr z,.acc
        cp "-"
        jp z,LONGV
        cp "a"
        jp nc,ROMAJI
        scf
        ret
.acc:   ld a,(MORA)             ; アクセントの山
        ld c,a
        or a
        scf
        ret z
        ld a,(TOPM)
        or a
        scf
        ret nz
        ld a,c
        ld (TOPM),a
        or a
        ret
.sep:   ld a,(hl)               ; 0=句 1=間 2=疑問
        push af
        call PHREND
        pop af
        or a
        ret z
        cp 2
        call z,QUEST
        xor a
        ld (GOPEN),a
        ret
SEPTAB: db " ",0,"|",0,"/",0,0A5h,0,9,0
        db ",",1,".",1,"!",1,0A1h,1,0A4h,1,13,1,10,1
        db "?",2
SEPN    equ 13

; 句の終わり: 仮置きしたモーラ番号(DU)から特徴フラグ(FL)を作る
PHREND: ld a,(MORA)
        or a
        ret z
        ld c,a                  ; C=モーラ数
        ld a,(TOPM)
        or a
        jr nz,.t
        ld a,c
.t:     ld b,a                  ; B=アクセント位置
        ld a,(PHR0)
        ld l,a
.l:     ld a,(NPH)
        cp l
        jr z,.e
        ld h,DU/256
        ld d,(hl)               ; D=位置
        ld e,0
        ld a,d
        cp c
        jr nz,.a
        set 4,e
.a:     dec a
        jr nz,.b
        set 3,e
.b:     ld a,d
        sub b                   ; offset
        jr z,.z
        jr c,.m
        dec a
        jr nz,.w
        set 2,e
        jr .w
.z:     set 1,e
        set 0,e
        jr .w
.m:     bit 3,e                 ; 山より前: 1拍目以外は高
        jr nz,.w
        set 0,e
.w:     ld h,FL/256
        ld (hl),e
        inc l
        jr .l
.e:     xor a
        ld (MORA),a
        ld (TOPM),a
        ld a,NONE
        ld (LASTV),a
        ret
; 直前の句を疑問にする
QUEST:  ld a,(GOPEN)
        or a
        ret z
        ld a,(PHR0)
        ld l,a
        ld h,FL/256
.l:     ld a,(NPH)
        cp l
        ret z
        set 5,(hl)
        inc l
        jr .l

; モーラ追加 (CONS),(VOWL)
MORAAD: ld a,(GOPEN)
        or a
        jr nz,.g
        inc a
        ld (GOPEN),a
        ld c,pPAU
        call ADDPH
        ret c
.g:     ld a,(MORA)
        or a
        jr nz,.m
        ld a,(NPH)
        ld (PHR0),a
.m:     ld a,(MORA)
        inc a
        ld (MORA),a
        ld a,(CONS)
        ld c,a
        inc a
        jr z,.v
        call ADDPH
        ret c
.v:     ld a,(VOWL)
        ld (LASTV),a
        ld c,a
ADDPH:  ld a,(NPH)
        cp 250
        ccf
        ret c
        ld l,a
        inc a
        ld (NPH),a
        ld h,PH/256
        ld (hl),c
        ld h,FL/256
        ld (hl),2               ; 無音の既定値 (元モデルでは offset=0 扱い)
        ld h,DU/256
        ld a,(MORA)
        ld (hl),a
        or a
        ret

LONGV:  ld a,(LASTV)            ; のばす音
        call ISVOW
        ccf
        ret c
        ld a,(LASTV)
VONLY:  ld (VOWL),a
        ld a,NONE
        ld (CONS),a
        jr MORAAD

; ---- かな ----
KANA:   cp 0B0h
        jr z,LONGV
        cp 0DEh
        ccf
        ret c
        sub 0A6h
        add a,a
        ld e,a
        ld d,0
        ld hl,KTAB
        add hl,de
        ld a,(hl)
        ld (CONS),a
        inc hl
        ld a,(hl)
        ld (VOWL),a
        ; 濁点・半濁点
        call PEEK
        jr c,.go
        ld hl,DAKU
        cp 0DEh
        jr z,.mk
        ld hl,HAND
        cp 0DFh
        jr nz,.sm
.mk:    call MAPC
        ret c
        call ADV
.sm:    ; 小書き
        call PEEK
        jr c,.go
        cp 0A7h
        jr c,.go
        cp 0ACh
        jr c,.sv
        cp 0AFh
        jr nc,.go
        ; ゃゅょ: い段の子音だけ拗音にする
        ld c,a
        ld a,(VOWL)
        cp pI
        jr nz,.go
        push bc
        ld hl,YOON
        call MAPC
        pop bc
        jr c,.go
        ld a,c
        sub 0ACh
        ld hl,YVOW
        jr .pv
.sv:    ; ぁぃぅぇぉ: ふ う て で し ち じ の後
        ld c,a
        ld hl,SMTAB
        ld b,7
.s1:    ld a,(CONS)
        cp (hl)
        inc hl
        jr nz,.s2
        ld a,(VOWL)
        cp (hl)
        jr z,.s3
.s2:    inc hl
        djnz .s1
        jr .go
.s3:    ld a,(CONS)
        cp NONE
        jr nz,.s4
        ld a,32                 ; う+小母音 -> w
        ld (CONS),a
.s4:    ld a,c
        sub 0A7h
        ld hl,AIUEO
.pv:    ld e,a
        ld d,0
        add hl,de
        ld a,(hl)
        ld (VOWL),a
        call ADV
.go:    jp MORAAD
; CONS を対応表 HL (元,先,...,0FEh) で置換。無ければ Cy
MAPC:   ld a,(CONS)
        ld c,a
.l:     ld a,(hl)
        cp 0FEh
        scf
        ret z
        inc hl
        cp c
        jr z,.f
        inc hl
        jr .l
.f:     ld a,(hl)
        ld (CONS),a
        or a
        ret
AIUEO:  db pA,pI,pU,pE,pO
YVOW:   db pA,pU,pO
; 子音番号: b3 by4 ch5 d6 f8 g9 gy10 h11 hy12 j14 k15 ky16 m17 my18 n19 ny20
;           p22 py23 q24 r25 ry26 s27 sh28 t29 ts30 w32 y33 z34
DAKU:   db 15,9,27,34,28,14,29,6,5,14,30,34,11,3,8,3,0FEh
HAND:   db 11,22,8,22,0FEh
YOON:   db 15,16,9,10,28,28,14,14,5,5,19,20,11,12,17,18,25,26,3,4,22,23,0FEh
SMTAB:  db 8,pU,NONE,pU,29,pE,6,pE,28,pI,5,pI,14,pI
KTAB:   db NONE,pO                                          ; を
        db NONE,pA,NONE,pI,NONE,pU,NONE,pE,NONE,pO          ; ぁ-ぉ
        db 33,pA,33,pU,33,pO,NONE,24,NONE,pA                ; ゃゅょっ (ー)
        db NONE,pA,NONE,pI,NONE,pU,NONE,pE,NONE,pO
        db 15,pA,15,pI,15,pU,15,pE,15,pO
        db 27,pA,28,pI,27,pU,27,pE,27,pO
        db 29,pA,5,pI,30,pU,29,pE,29,pO
        db 19,pA,19,pI,19,pU,19,pE,19,pO
        db 11,pA,11,pI,8,pU,11,pE,11,pO
        db 17,pA,17,pI,17,pU,17,pE,17,pO
        db 33,pA,33,pU,33,pO
        db 25,pA,25,pI,25,pU,25,pE,25,pO
        db 32,pA,NONE,pN

; ---- ローマ字 ---- A=1文字目(取得済み)
ROMAJI: ld b,a
        call RVOW
        jp nc,VONLY
        call PEEK
        jr nc,.p
        ld a," "
.p:     ld c,a                  ; C=2文字目
        ld a,b
        cp "n"
        jr nz,.nn
        ld a,c                  ; n の次が母音/y 以外なら「ん」
        cp "y"
        jr z,.cc
        call RVOW
        jr nc,.cc
        ld a,c
        cp "'"
        call z,ADV
        ld a,pN
        jr .vo
.nn:    cp c
        jr z,.q                 ; 子音の重なりは「っ」
        cp "t"
        jr nz,.cc
        ld a,c
        cp "c"
        jr nz,.cc
.q:     ld a,24
.vo:    jp VONLY
.cc:    ld hl,R2TAB
.l2:    ld a,(hl)
        or a
        jr z,.one
        cp b
        inc hl
        jr nz,.n2
        ld a,(hl)
        cp c
        jr nz,.n2
        inc hl
        ld a,(hl)
        ld (CONS),a
        call ADV
        jr .v
.n2:    inc hl
        inc hl
        jr .l2
.one:   inc hl
.l1:    ld a,(hl)
        or a
        scf
        ret z
        inc hl
        cp b
        jr z,.f1
        inc hl
        jr .l1
.f1:    ld a,(hl)
        ld (CONS),a
.v:     call PEEK
        ret c
        call RVOW
        ret c
        ld (VOWL),a
        call ADV
        ld hl,RFIX              ; si->shi, tu->tsu など
.x:     ld a,(hl)
        cp 0FEh
        jr z,.go
        inc hl
        ld b,(hl)
        inc hl
        ld c,(hl)
        inc hl
        ld e,a
        ld a,(CONS)
        cp e
        jr nz,.x
        ld a,(VOWL)
        cp b
        jr nz,.x
        ld a,c
        ld (CONS),a
.go:    jp MORAAD
; A=文字 -> 母音なら A=音素, Cy=0
RVOW:   push hl
        ld hl,.t
        cp "a"
        jr z,.y
        inc hl
        cp "i"
        jr z,.y
        inc hl
        cp "u"
        jr z,.y
        inc hl
        cp "e"
        jr z,.y
        inc hl
        cp "o"
        jr z,.y
        pop hl
        scf
        ret
.y:     ld a,(hl)
        pop hl
        or a
        ret
.t:     db pA,pI,pU,pE,pO
R2TAB:  db "s","h",28,"c","h",5,"t","s",30,"k","y",16,"g","y",10,"n","y",20
        db "h","y",12,"b","y",4,"p","y",23,"m","y",18,"r","y",26,"j","y",14
        db "s","y",28,"t","y",5,"z","y",14,0
        db "k",15,"s",27,"t",29,"n",19,"h",11,"m",17,"y",33,"r",25,"l",25,"w",32
        db "g",9,"z",34,"d",6,"b",3,"v",3,"p",22,"f",8,"j",14,0
RFIX:   db 27,pI,28, 29,pI,5, 29,pU,30, 11,pU,8, 34,pI,14, 32,pO,NONE, 0FEh
