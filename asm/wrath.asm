; The Wrath of the MCPC -- the game loop in Z80 machine code
; (C) 1985 - 2021 by LambdaMikel, machine code version 2026. GPL v3 or later.
;
; Called from BASIC after MODE 1, the inks and the MCPC eyes are set up:
;     POKE &7805,lsp%:POKE &7806,volume:CALL &7800:t=PEEK(&7803)
; t = 1: the MCPC's driver crashed, 2: the player crashed, 0: ESC pressed.
; &7804 holds the speed level 1..4 (BASIC may POKE it; it survives CLEAR).
;
; It does what the BASIC lines 380-1250 and the EVERY handlers did, in one
; loop locked to the 300 Hz firmware clock, so nothing can interrupt it
; halfway (no shared-variable races):
;   every step (6/4/3/2 frames by speed level): one key from the key buffer
;     (like INKEY$), move/test/plot the player, then the MCPC's driver,
;     update the maps, AI control
;   every 20 frames: draw the next segment of the head      (was EVERY 20,3)
;   every 30 frames: colours, eyes, 5% chance of an obstacle (was EVERY 30,2)
;                    and (LambdaSpeak) every 16th time a taunt
;   obstacles are laid one cell per 3 frames, taunts one character per
;   loop pass when the LambdaSpeak is ready: the game never stalls for them
; The firmware does the drawing, text and sound, as BASIC did.

KM_READ_CHAR    equ #BB09
KM_TEST_KEY     equ #BB1E
TXT_OUTPUT      equ #BB5A
TXT_SET_CURSOR  equ #BB75
TXT_SET_PEN     equ #BB90
GRA_MOVE_ABS    equ #BBC0
GRA_SET_PEN     equ #BBDE
GRA_PLOT_ABS    equ #BBEA
GRA_TEST_ABS    equ #BBF0
GRA_LINE_ABS    equ #BBF6
SCR_SET_INK     equ #BC32
SCR_SET_BORDER  equ #BC38
SCR_ACCESS      equ #BC59
SOUND_QUEUE     equ #BCAA
KL_TIME_PLEASE  equ #BD0D

LSPORT  equ #FBEE

; the maps, 40 x 25 cells of 16x16 units, one byte per cell
MAPS    equ #9000
MAPM    equ MAPS            ; visited: 0 free, 1 MCPC, 2 player, 3/4 obstacle
MAPL    equ MAPS+1000       ; distance 1 or 2 to the next visited cell to the left, 0 = free
MAPR    equ MAPS+2000       ;   ... to the right
MAPU    equ MAPS+3000       ;   ... above
MAPD    equ MAPS+4000       ;   ... below
                            ; MAPS+5000 = #A388, below HIMEM #A67B

EYEL_X  equ 15*16+8         ; laser target: left eye
EYER_X  equ 24*16+8         ; laser source: right eye
EYE_Y   equ 16*16+8

        org #7800
        jp game
result  db 0                ; #7803
speed   db 1                ; #7804  1..4
lsflag  db 0                ; #7805  LambdaSpeak present
volume  db 15               ; #7806  volume of the cell sounds

steptab dw 36,24,18,12      ; 1/300 s per step for speed 1..4 (8.3, 12.5, 16.7, 25 steps/s)
dxtab   dw 4,0,636,0        ; direction 0 right, 1 down, 2 left, 3 up (636 = -4 on the torus)
dytab   dw 0,392,0,8        ; (392 = -8)
keytab  db 243,0, 9,0, 241,1, 10,1, 242,2, 8,2, 240,3, 11,3, 32,4, 88,4, 0

; ---------------------------------------------------------------------------
game:   push ix
        push iy
        call init
mloop:  halt                        ; firmware interrupts run at 300 Hz
        ld a,66                     ; ESC
        call KM_TEST_KEY
        jr z,mnoesc
        xor a
        jp gend
mnoesc: call sppump
        call KL_TIME_PLEASE
        ld (now),hl
        ld de,(t_eyes)
        call due
        jr c,m1
        ld hl,(t_eyes)
        ld de,180
        add hl,de
        ld (t_eyes),hl
        call teyes
m1:     ld hl,(now)
        ld de,(t_head)
        call due
        jr c,m2
        ld hl,(t_head)
        ld de,120
        add hl,de
        ld (t_head),hl
        call thead
m2:     ld a,(obleft)
        or a
        jr z,m3
        ld hl,(now)
        ld de,(t_ob)
        call due
        call nc,obcell
m3:     ld hl,(now)
        ld de,(t_step)
        call due
        jp c,mloop
        call step
        or a
        jp nz,gend
        call period                 ; next step one period after the last deadline,
        ld de,(t_step)
        add hl,de
        ld (t_step),hl
        call KL_TIME_PLEASE         ; or after now if a laser held us up
        push hl
        ld de,(t_step)
        call due
        pop de
        jp c,mloop
        call period
        add hl,de
        ld (t_step),hl
        jp mloop
gend:   ld (result),a
        call spfinish
gflush: call KM_READ_CHAR           ; leave no game keys for the Y/N prompt
        jr c,gflush
        pop iy
        pop ix
        ret

; due: HL = now, DE = deadline -> NC if now >= deadline (wraps fine)
due:    or a
        sbc hl,de
        bit 7,h
        scf
        ret nz
        or a
        ret

; period: HL = 1/300 s per step at the current speed
period: ld a,(speed)
        dec a
        and 3
        add a,a
        ld hl,steptab
        add a,l
        ld l,a
        jr nc,per1
        inc h
per1:   ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        ret

; ---------------------------------------------------------------------------
init:   call KL_TIME_PLEASE
        ld a,h
        or l
        jr nz,ini1
        inc l
ini1:   ld (rng),hl
        ld hl,MAPS                  ; clear the maps
        ld de,MAPS+1
        ld bc,5000-1
        ld (hl),0
        ldir
        ld a,3
        ld (tele1),a
        ld (tele2),a
        xor a
        ld (obs),a
        ld (obleft),a
        ld (fa),a
        ld (ey),a
        ld (spf),a
        ld (rv),a
        ld (spstate),a
        ld hl,headtab
        ld (headptr),hl
        ld a,HEADN
        ld (headleft),a
        ; random start positions (380, 390)
        call startxy
        ld (x1),de
        ld (y1),hl
        call startxy
        ld (x2),de
        ld (y2),hl
        ; lasers from both drivers to both eyes (400, 410)
        ld a,129
        ld de,(x1)
        ld hl,(y1)
        call laseyes
        ld a,132
        ld de,(x2)
        ld hl,(y2)
        call laseyes
        call rnd3                   ; 420
        ld (dir),a
        call rnd3
        ld (dir1),a
        ; the eyes block their cells in the map (2020)
        ld a,1
        ld (cc),a
        ld b,17
ini2:   push bc
        ld a,b
        ld (cy),a
        ld a,16
        call ini3
        ld a,25
        call ini3
        ld a,15
        call ini3
        ld a,24
        call ini3
        pop bc
        dec b
        ld a,b
        cp 15
        jr nz,ini2
        ; timers: head after 0.4 s, eyes after 0.6 s, first step at once
        call KL_TIME_PLEASE
        ld (t_step),hl
        ld de,120
        add hl,de
        ld (t_head),hl
        ld de,60
        add hl,de
        ld (t_eyes),hl
        ret
ini3:   ld (cx),a
        jp cell

; startxy: DE = ROUND(RND*60+10)*8, HL = ROUND(RND*30+10)*8
startxy:
        ld a,60
        call rndr
        add a,10
        call times8
        push hl
        ld a,30
        call rndr
        add a,10
        call times8
        pop de
        ret
times8: ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        ret

; laseyes: A = sound channel, DE,HL = driver: lasers to both eyes
laseyes:
        ld (lup),a
        ld (lxa),de
        ld (lya),hl
        ld hl,EYEL_X
        ld (lxb),hl
        ld hl,EYE_Y
        ld (lyb),hl
        call laser
        ld hl,EYER_X
        ld (lxb),hl
        jp laser

; ---------------------------------------------------------------------------
; one step of both drivers. A = 0: go on, 1: MCPC crashed, 2: player crashed
step:   call KM_READ_CHAR           ; 525: one key per step, like INKEY$
        jr nc,stmove
        ld hl,keytab
stk1:   ld c,(hl)
        inc hl
        ld b,(hl)
        inc hl
        inc c
        dec c
        jr z,stmove                 ; not a game key
        cp c
        jr nz,stk1
        ld a,b
        cp 4
        jr z,stele
        add a,2                     ; no 180 degree turns
        and 3
        ld c,a
        ld a,(dir1)
        cp c
        jr z,stmove
        ld a,b
        ld (dir1),a
        jr stmove
stele:  call uteleport
stmove: ld hl,x2                    ; 640: move the player
        ld a,(dir1)
        call move
        ld de,(x2)                  ; 690: crash?
        ld hl,(y2)
        call GRA_TEST_ABS
        cp 1
        jr z,stcr2
        cp 2
        jr z,stcr2
        ld a,2                      ; 710: plot, enter the cell
        call GRA_SET_PEN
        ld de,(x2)
        ld hl,(y2)
        call GRA_PLOT_ABS
        ld de,(x2)
        ld hl,(y2)
        call setcxy
        ld a,2
        ld (cc),a
        call cell
        ld hl,x1                    ; 730: move the MCPC's driver
        ld a,(dir)
        call move
        ld de,(x1)                  ; 780
        ld hl,(y1)
        call GRA_TEST_ABS
        cp 1
        jr z,stcr1
        cp 2
        jr z,stcr1
        ld a,1                      ; 800
        call GRA_SET_PEN
        ld de,(x1)
        ld hl,(y1)
        call GRA_PLOT_ABS
        ld de,(x1)
        ld hl,(y1)
        call setcxy
        ld a,1
        ld (cc),a
        call cell
        call ai
        xor a
        ret
stcr1:  ld a,1
        ret
stcr2:  ld a,2
        ret

; move: HL -> x (then y), A = direction: one step on the torus
move:   push hl
        add a,a
        ld c,a
        ld b,0
        ld hl,dxtab
        add hl,bc
        ld e,(hl)
        inc hl
        ld d,(hl)
        ld hl,dytab
        add hl,bc
        ld c,(hl)
        inc hl
        ld b,(hl)
        pop hl
        push hl                     ; x = (x+dx) MOD 640
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        add hl,de
        ld de,640
        call wrapw
        ex de,hl
        pop hl
        ld (hl),e
        inc hl
        ld (hl),d
        inc hl
        push hl                     ; y = (y+dy) MOD 400
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        add hl,bc
        ld de,400
        call wrapw
        ex de,hl
        pop hl
        ld (hl),e
        inc hl
        ld (hl),d
        ret
wrapw:  or a                        ; HL = HL MOD DE for HL < 2*DE
        sbc hl,de
        ret nc
        add hl,de
        ret

; setcxy: DE = x, HL = y -> cx = x\16, cy = y\16
setcxy: ld a,e
        srl d
        rra
        srl d
        rra
        srl d
        rra
        srl d
        rra
        ld (cx),a
        ld a,l
        srl h
        rra
        srl h
        rra
        srl h
        rra
        srl h
        rra
        ld (cy),a
        ret

; ---------------------------------------------------------------------------
; AI control (820-1110)
ai:     ld a,(dir)
        call dist
        ld (dcur),a
        cp 4
        jr c,aicare
        call rnd16                  ; 1050: random turn with p = 5%
        ld de,2949                  ; ROUND(RND*100)<5 <=> RND < 0.045
        or a
        sbc hl,de
        ret nc
        ld a,(dir)
        ld (dir0),a
        call rnd16                  ; 1060: ROUND(RND*100)<50 <=> RND < 0.495
        ld de,32440
        or a
        sbc hl,de
        ld a,(dir)
        jr nc,ai1
        inc a
        jr ai2
ai1:    add a,3
ai2:    and 3
        ld (dir),a
        call dist                   ; 1070-1100: not if worse than before
        ld hl,dcur
        cp (hl)
        ret nc
        ld a,(dir0)
        ld (dir),a
        ret
aicare: ld a,(dir)                  ; 850-950: turn to the most space
        ld (dir0),a
        or a
        jr nz,aic2
        ld a,(dsu)                   ; dir 0 (right)
        ld b,a
        ld a,(dsr)
        ld c,a
        ld a,(dsd)
        ld d,a
        ld e,3
        ld l,1
        call choose
        jr aiemg
aic2:   cp 2
        jr nz,aic1
        ld a,(dsu)                   ; dir 2 (left)
        ld b,a
        ld a,(dsl)
        ld c,a
        ld a,(dsd)
        ld d,a
        ld e,3
        ld l,1
        call choose
        jr aiemg
aic1:   cp 1
        jr nz,aic3
        ld a,(dsl)                   ; dir 1 (down)
        ld b,a
        ld a,(dsd)
        ld c,a
        ld a,(dsr)
        ld d,a
        ld e,2
        ld l,0
        call choose
        jr aiemg
aic3:   ld a,(dsl)                   ; dir 3 (up)
        ld b,a
        ld a,(dsu)
        ld c,a
        ld a,(dsr)
        ld d,a
        ld e,2
        ld l,0
        call choose
aiemg:  ld a,(dir0)                 ; 970: still no way out -> teleport
        ld b,a
        ld a,(dir)
        cp b
        ret nz
        ld a,(dcur)
        cp 2
        ret nc
        jp aiteleport

; choose: IF b>c AND b>d THEN dir=e ELSE IF d>c THEN dir=l
;   (b = first side, c = straight on, d = other side)
choose: ld a,c
        cp b
        jr nc,cho1                  ; b <= c
        ld a,d
        cp b
        jr nc,cho1                  ; b <= d
        ld a,e
        ld (dir),a
        ret
cho1:   ld a,c
        cp d
        ret nc                      ; d <= c
        ld a,l
        ld (dir),a
        ret

; dist: A = direction -> A = free distance that way (dsr, dsd, dsl, dsu)
dist:   ld hl,dsr
        or a
        jr z,dist1
        ld hl,dsd
        dec a
        jr z,dist1
        ld hl,dsl
        dec a
        jr z,dist1
        ld hl,dsu
dist1:  ld a,(hl)
        ret

; ---------------------------------------------------------------------------
; cell: enter cell (cx,cy) with map value (cc), unless it is visited already
; (1160-1250). For the MCPC (cc = 1) load the free distances around it.
cell:   call cidx
        ld (ci),hl
        ld de,MAPM
        add hl,de
        ld a,(hl)
        or a
        ret nz
        ld a,(cc)
        ld (hl),a
        cp 1
        jr nz,cel2
        ld de,MAPL
        call cget
        ld (dsl),a
        ld de,MAPR
        call cget
        ld (dsr),a
        ld de,MAPU
        call cget
        ld (dsu),a
        ld de,MAPD
        call cget
        ld (dsd),a
cel2:   ld a,(cc)                   ; 1190: the cell sound
        rra
        jr nc,cel3
        ld a,132
        ld hl,(x2)
        ld de,(y2)
        jr cel4
cel3:   ld a,129
        ld hl,(x1)
        ld de,(y1)
cel4:   add hl,de
        ld de,800
        add hl,de
        ld (sbper),hl
        ld (sbch),a
        xor a
        ld (sbenv),a
        ld (sbtenv),a
        ld (sbnoise),a
        ld a,(volume)
        ld (sbvol),a
        ld hl,100
        ld (sbdur),hl
        call sound
        ; 1200: distance 1 on all four sides
        ld a,(cx)
        inc a
        call wrapx
        ld c,a
        ld a,(cy)
        ld b,a
        ld de,MAPL
        call cset1
        ld a,(cx)
        add a,39
        call wrapx
        ld c,a
        ld a,(cy)
        ld b,a
        ld de,MAPR
        call cset1
        ld a,(cy)
        add a,24
        call wrapy
        ld b,a
        ld a,(cx)
        ld c,a
        ld de,MAPU
        call cset1
        ld a,(cy)
        inc a
        call wrapy
        ld b,a
        ld a,(cx)
        ld c,a
        ld de,MAPD
        call cset1
        ; 1210-1240: distance 2 where nothing is nearer
        ld a,(cx)
        add a,2
        call wrapx
        ld c,a
        ld a,(cy)
        ld b,a
        ld de,MAPL
        call cset2
        ld a,(cx)
        add a,38
        call wrapx
        ld c,a
        ld a,(cy)
        ld b,a
        ld de,MAPR
        call cset2
        ld a,(cy)
        add a,23
        call wrapy
        ld b,a
        ld a,(cx)
        ld c,a
        ld de,MAPU
        call cset2
        ld a,(cy)
        add a,2
        call wrapy
        ld b,a
        ld a,(cx)
        ld c,a
        ld de,MAPD
        jp cset2

cget:   ld hl,(ci)                  ; A = map DE at the cell, 0 -> 9
        add hl,de
        ld a,(hl)
        or a
        ret nz
        ld a,9
        ret
cset1:  call bcidx                  ; map DE at (C,B) = 1
        add hl,de
        ld (hl),1
        ret
cset2:  call bcidx                  ; map DE at (C,B) = 2 if 0
        add hl,de
        ld a,(hl)
        or a
        ret nz
        ld (hl),2
        ret
wrapx:  cp 40
        ret c
        sub 40
        ret
wrapy:  cp 25
        ret c
        sub 25
        ret
cidx:   ld a,(cx)                   ; HL = cy*40+cx
        ld c,a
        ld a,(cy)
        ld b,a
bcidx:  ld l,b                      ; HL = B*40+C
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl                   ; *8
        push de
        ld d,h
        ld e,l
        add hl,hl
        add hl,hl                   ; *32
        add hl,de                   ; *40
        pop de
        ld a,l
        add a,c
        ld l,a
        ret nc
        inc h
        ret

; ---------------------------------------------------------------------------
; teleports (580-620 for the player, 990-1020 for the MCPC)
uteleport:
        ld a,(tele2)
        or a
        jr nz,ute1
        ld hl,800                   ; none left: SOUND 130,800,300,15,8,9
        jp nomore
ute1:   dec a
        ld (tele2),a
        ld hl,(x2)
        ld (lxa),hl
        ld hl,(y2)
        ld (lya),hl
ute2:   call telexy                 ; anywhere but on a trace
        ld (x2),de
        ld (y2),hl
        call GRA_TEST_ABS
        cp 1
        jr z,ute2
        cp 2
        jr z,ute2
        call rnd3
        ld (dir1),a
        ld a,129
        ld de,(x2)
        ld hl,(y2)
        jr lasport

aiteleport:
        ld a,(tele1)
        or a
        jr nz,ate1
        ld hl,1000                  ; SOUND 130,1000,300,15,8,9
        jp nomore
ate1:   dec a
        ld (tele1),a
        ld hl,(x1)
        ld (lxa),hl
        ld hl,(y1)
        ld (lya),hl
ate2:   call telexy                 ; only onto a free spot
        ld (x1),de
        ld (y1),hl
        call GRA_TEST_ABS
        or a
        jr nz,ate2
        call rnd3
        ld (dir),a
        ld a,132
        ld de,(x1)
        ld hl,(y1)
; lasport: A = channel, DE,HL = new place: laser old place -> left eye,
; right eye -> new place
lasport:
        ld (lup),a
        push hl
        push de
        ld hl,EYEL_X
        ld (lxb),hl
        ld hl,EYE_Y
        ld (lyb),hl
        call laser
        ld hl,EYER_X
        ld (lxa),hl
        ld hl,EYE_Y
        ld (lya),hl
        pop hl
        ld (lxb),hl
        pop hl
        ld (lyb),hl
        jp laser

; telexy: DE = ROUND(RND*80)*8 MOD 640, HL = ROUND(RND*50)*8 MOD 400
telexy: ld a,80
        call rndr
        call times8
        ld de,640
        call wrapw
        push hl
        ld a,50
        call rndr
        call times8
        ld de,400
        call wrapw
        pop de
        ret

nomore: ld (sbper),hl               ; SOUND 130,HL,300,15,8,9
        ld a,130
        ld (sbch),a
        ld a,8
        ld (sbenv),a
        ld a,9
        ld (sbtenv),a
        xor a
        ld (sbnoise),a
        ld a,15
        ld (sbvol),a
        ld hl,300
        ld (sbdur),hl
        jp sound

; laser (3340-3420): XOR lines (lxa,lya)+i -> (lxb,lyb)+i, i = -4..4..-4,
; one per frame, with a falling/rising chirp on channel (lup)
laser:  ld a,1
        call SCR_ACCESS             ; XOR
        ld hl,200                   ; SOUND 130,200,300,15,8,9
        call nomore
        ld a,-4
las1:   push af
        call lasline
        pop af
        inc a
        cp 5
        jr nz,las1
        ld a,4
las2:   push af
        call lasline
        pop af
        dec a
        cp -5
        jr nz,las2
        xor a
        jp SCR_ACCESS
lasline:
        ld (li),a
        ld a,1
        call GRA_SET_PEN
        ld de,(lxa)
        ld hl,(lya)
        call addi
        call GRA_PLOT_ABS
        ld de,(lxb)
        ld hl,(lyb)
        call addi
        call GRA_LINE_ABS
        ld a,(li)                   ; SOUND up,1000+i*50,10,15,,,4
        ld l,a
        add a,a
        sbc a,a
        ld h,a                      ; HL = i
        ld d,h
        ld e,l
        add hl,hl
        add hl,de                   ; *3
        add hl,hl
        add hl,hl
        add hl,hl                   ; *24
        add hl,de                   ; *25
        add hl,hl                   ; *50
        ld de,1000
        add hl,de
        ld (sbper),hl
        ld a,(lup)
        ld (sbch),a
        xor a
        ld (sbenv),a
        ld (sbtenv),a
        ld a,4
        ld (sbnoise),a
        ld a,15
        ld (sbvol),a
        ld hl,10
        ld (sbdur),hl
        call sound
        jp frame
addi:   ld a,(li)                   ; DE += i, HL += i (i signed)
        push hl
        ld l,a
        add a,a
        sbc a,a
        ld h,a
        add hl,de
        ex de,hl
        ld a,(li)
        ld l,a
        add a,a
        sbc a,a
        ld h,a
        pop bc
        add hl,bc
        ret

; frame: wait 1/50 s
frame:  call KL_TIME_PLEASE
        ld de,6
        add hl,de
        ld (fwait),hl
fr1:    halt
        call sppump
        call KL_TIME_PLEASE
        ld de,(fwait)
        call due
        jr c,fr1
        ret

; sound: play the packet at sbch
sound:  ld hl,sbch
        jp SOUND_QUEUE

; ---------------------------------------------------------------------------
; every 0.6 s (2080-2100): colours, eyes, obstacle chance, taunts
teyes:  ld a,(fa)
        inc a
        cp 9
        jr c,tey1
        xor a
tey1:   ld (fa),a
        ld hl,coltab
        ld e,a
        ld d,0
        add hl,de
        ld b,(hl)
        ld c,b
        push bc
        ld a,3
        call SCR_SET_INK
        pop bc
        call SCR_SET_BORDER
        ld a,1
        call TXT_SET_PEN
        ld a,(ey)
        ld e,a
        ld d,0
        inc a
        cp 21
        jr c,tey2
        xor a
tey2:   ld (ey),a
        ld hl,eyetab
        add hl,de
        ld a,(hl)
        ld (eyech),a
        ld hl,#1009                 ; LOCATE 16,9
        call TXT_SET_CURSOR
        ld a,(eyech)
        call TXT_OUTPUT
        ld hl,#1909                 ; LOCATE 25,9
        call TXT_SET_CURSOR
        ld a,(eyech)
        call TXT_OUTPUT
        call rnd16                  ; ROUND(RND*100)<op, op = 5
        ld de,2949
        or a
        sbc hl,de
        call c,obstart
        ld a,(lsflag)               ; 2083: every 16th time a taunt
        or a
        ret z
        ld a,(spf)
        inc a
        and 15
        ld (spf),a
        ret nz
        jp spstart

; every 0.4 s (1680-1780): the next segment of the head
thead:  ld a,(headleft)
        or a
        ret z
        dec a
        ld (headleft),a
        ld a,3
        call GRA_SET_PEN
        ld hl,(headptr)
        ld e,(hl)                   ; lx, ly, x3, y3
        inc hl
        ld d,(hl)
        inc hl
        ld (hlx),de
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        ld (hly),de
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        ld (hx3),de
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        ld (hy3),de
        ld (headptr),hl
        ld hl,(hlx)                 ; MOVE lx+320,ly:DRAW x3+320,y3,3
        ld de,320
        add hl,de
        ex de,hl
        ld hl,(hly)
        call GRA_MOVE_ABS
        ld hl,(hx3)
        ld de,320
        add hl,de
        ex de,hl
        ld hl,(hy3)
        call GRA_LINE_ABS
        ld hl,320                   ; MOVE 320-lx,ly:DRAW 320-x3,y3,3
        ld de,(hlx)
        or a
        sbc hl,de
        ex de,hl
        ld hl,(hly)
        call GRA_MOVE_ABS
        ld hl,320
        ld de,(hx3)
        or a
        sbc hl,de
        ex de,hl
        ld hl,(hy3)
        jp GRA_LINE_ABS

; ---------------------------------------------------------------------------
; obstacles (3590-3700), laid one cell per 3 frames
obstart:
        ld a,(obleft)
        or a
        ret nz                      ; still laying the last one
        ld a,(obs)                  ; obs=obs+0.5 on an integer: grows by 1, max 6
        inc a
        cp 7
        jr c,obs1
        ld a,6
obs1:   ld (obs),a
        ld (obleft),a
        xor a
        ld (obii),a
        ld a,1                      ; dir3=ROUND(RND*1)
        call rndr
        ld (obdir),a
        ld a,39                     ; x6=ROUND(RND*39)+1
        call rndr
        inc a
        ld (x6),a
        ld a,24                     ; y6=ROUND(RND*24)+1
        call rndr
        inc a
        ld (y6),a
        ld hl,(now)
        ld (t_ob),hl
        ret
obcell: ld hl,(now)
        ld de,18
        add hl,de
        ld (t_ob),hl
        ld hl,obleft
        dec (hl)
        ld a,(obii)                 ; SOUND 130,200+ii*100,300,15,8,5
        inc a
        ld (obii),a
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        ld d,h
        ld e,l
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,de
        add hl,hl
        add hl,hl                   ; *100
        ld de,200
        add hl,de
        ld (sbper),hl
        ld a,130
        ld (sbch),a
        ld a,8
        ld (sbenv),a
        ld a,5
        ld (sbtenv),a
        xor a
        ld (sbnoise),a
        ld a,15
        ld (sbvol),a
        ld hl,300
        ld (sbdur),hl
        call sound
        ld a,(obdir)                ; horizontal: pen 1, map 3; vertical: pen 2, map 4
        or a
        ld a,3
        jr z,obc1
        inc a
obc1:   ld (cc),a
        ld a,(x6)
        dec a
        ld (cx),a
        ld a,(y6)
        dec a
        ld (cy),a
        call cell
        ld a,(obdir)
        inc a
        call TXT_SET_PEN
        ld a,(y6)                   ; LOCATE x6,26-y6:PRINT CHR$(233);
        ld b,a
        ld a,26
        sub b
        ld l,a
        ld a,(x6)
        ld h,a
        call TXT_SET_CURSOR
        ld a,233
        call TXT_OUTPUT
        ld a,(obdir)
        or a
        jr nz,obc2
        ld a,(x6)
        inc a
        cp 41
        jr c,obc3
        ld a,1
obc3:   ld (x6),a
        ret
obc2:   ld a,(y6)
        inc a
        cp 26
        jr c,obc4
        ld a,1
obc4:   ld (y6),a
        ret

; ---------------------------------------------------------------------------
; LambdaSpeak taunts (30000-30155, 8330-8340), one character per loop pass
spstart:
        ld a,(spstate)
        or a
        ret nz
        ld bc,LSPORT                ; IF INP(&FBEE)<>32 THEN RETURN
        in a,(c)
        cp 32
        ret nz
        ld a,(rv)
        ld (rvl),a
sps1:   ld a,14                     ; rv=ROUND(RND*14)+1, not the same twice
        call rndr
        inc a
        ld hl,rvl
        cp (hl)
        jr z,sps1
        ld (rv),a
        dec a
        add a,a
        ld e,a
        ld d,0
        ld hl,quotes
        add hl,de
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        ld (spptr),hl
        ld a,1
        ld (spstate),a
        ret
sppump: ld a,(spstate)
        or a
        ret z
        ld bc,LSPORT
        cp 1
        jr nz,spp1
        ld a,#DF                    ; OUT &FBEE,&DF first
        out (c),a
        ld a,2
        ld (spstate),a
        ret
spp1:   in a,(c)
        cp 32
        ret nz                      ; LambdaSpeak busy
        ld a,(spstate)
        cp 3
        jr z,spp3
        ld hl,(spptr)
        ld a,(hl)
        or a
        jr z,spp2
        inc hl
        ld (spptr),hl
        out (c),a
        ret
spp2:   ld a,3
        ld (spstate),a
        ret
spp3:   ld a,13                     ; CR: speak
        out (c),a
        xor a
        ld (spstate),a
        ret
spfinish:                           ; finish a taunt before BASIC goes on
        ld a,(spstate)
        or a
        ret z
        call sppump
        jr spfinish

; ---------------------------------------------------------------------------
; random numbers: xorshift 16 (7,9,8)
rnd16:  ld hl,(rng)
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
        ld (rng),hl
        ret
; rndr: A = n -> A = ROUND(RND*n)  (= (r*n + 32768) >> 16)
rndr:   ld c,a
        call rnd16
        ex de,hl
        ld hl,0
        xor a
        ld b,8
rr1:    add hl,hl
        rla
        sla c
        jr nc,rr2
        add hl,de
        adc a,0
rr2:    djnz rr1
        ld de,#8000
        add hl,de
        adc a,0
        ret
rnd3:   ld a,3
        jr rndr

; ---------------------------------------------------------------------------
        include "data.asm"

; variables
now     dw 0
t_step  dw 0
t_head  dw 0
t_eyes  dw 0
t_ob    dw 0
fwait   dw 0
rng     dw 1
x1      dw 0                ; the MCPC's driver
y1      dw 0
x2      dw 0                ; the player
y2      dw 0
dir     db 0
dir0    db 0
dir1    db 0
dsl      db 9
dsr      db 9
dsu      db 9
dsd      db 9
dcur    db 0
tele1   db 3
tele2   db 3
cx      db 0
cy      db 0
cc      db 0
ci      dw 0
lxa     dw 0
lya     dw 0
lxb     dw 0
lyb     dw 0
lup     db 0
li      db 0
fa      db 0
ey      db 0
eyech   db 0
headptr dw 0
headleft db 0
hlx     dw 0
hly     dw 0
hx3     dw 0
hy3     dw 0
obs     db 0
obleft  db 0
obii    db 0
obdir   db 0
x6      db 0
y6      db 0
spf     db 0
rv      db 0
rvl     db 0
spstate db 0
spptr   dw 0
; sound packet for SOUND QUEUE
sbch    db 0
sbenv   db 0
sbtenv  db 0
sbper   dw 0
sbnoise db 0
sbvol   db 0
sbdur   dw 0
codeend:
        assert codeend < MAPS
