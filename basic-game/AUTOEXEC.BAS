10 ' KOYORI RUNNER (MSX2, SCREEN 1.5, KOYORI-TTS SCC)
20 ' ---------- LINES: edit here, then RUN ----------
30 ' DATA "reading (romaji/kana)","caption (A-Z, max 31)"
40 ' keep 10 lines in this order
50 ' 1 start of the game
60 DATA "koyori no bo^uken. hajimaruyo.","KOYORI NO BOUKEN. HAJIMARU YO!"
70 ' 2 start of the demo play
80 DATA "i^sshoni ganbaro^u.","ISSHO NI GANBAROU!"
90 ' 3 stomped an enemy
100 DATA "ya^tta.","YATTA!"
110 ' 4 hurt
120 DATA "ita^i.","ITAI!"
130 ' 5 fell into a pit
140 DATA "o^chichatta.","OCHICHATTA..."
150 ' 6 many coins
160 DATA "ko^inga ippai. ureshi^ina.","KOIN GA IPPAI. URESHII NA!"
170 ' 7 half way
180 DATA "ha^nbunmade kitayo.","HANBUN MADE KITA YO!"
190 ' 8 goal
200 DATA "go^-rudesu. omedeto^u gozaima^su.","GOAL DESU. OMEDETOU GOZAIMASU!"
210 ' 9 game over
220 DATA "zanne^n. mou ichido yattemiyo^u.","ZANNEN. MOU ICHIDO YATTE MIYOU."
230 ' 10 title screen
240 DATA "supe^-suki-o oshitene.","SUPEESU KII O OSHITE NE."
300 ' ---------- setup ----------
310 CLEAR 200,&HC400:DEFINT A-Z:KEY OFF
320 IF PEEK(&H2D)=0 THEN PRINT "MSX2 or later required.":END
330 IF PEEK(&HF6C7)>=&H8B THEN PRINT "Program too long.":END
340 GOSUB 800
350 ' ---------- compute the voices ----------
360 LOCATE 7,9:PRINT "Preparing voices"
370 CALL KYINIT
380 POKE &HC42C,&HE8:POKE &HC42D,&H19 ' bar: VRAM 19E8h
390 H=60:IF PEEK(&H2B)>127 THEN H=50
400 S=0:D=0:W!=0:RESTORE:FOR I=1 TO 10:READ T$,C$:S=S+LEN(T$):NEXT
410 E!=S*.53:RESTORE:ON ERROR GOTO 700
420 FOR I=1 TO 10:READ T$,C$
430 LOCATE 12,11:PRINT I;"/ 10 "
440 LOCATE 0,13:PRINT SPACE$(31)
450 LOCATE (32-LEN(LEFT$(C$,31)))\2,13:PRINT LEFT$(C$,31)
460 LOCATE 7,15:PRINT "[";STRING$(16,"-");"]"
470 LOCATE 6,17:PRINT "About";INT(E!/5+1)*5;"sec left  "
480 TIME=0:CALL KYMAKE(I,T$)
490 W!=W!+TIME/H:D=D+LEN(T$):E!=W!*(S-D)/D:NEXT
500 ON ERROR GOTO 0
510 ' ---------- play ----------
520 LOCATE 0,17:PRINT SPACE$(31):LOCATE 9,17:PRINT "Now loading..."
530 BLOAD"KOYORI.BIN"
540 DEFUSR1=&H8C03:RESTORE:FOR I=1 TO 10:READ T$,C$:C$=USR1(C$):NEXT
550 DEFUSR0=&H8C00:A=USR0(0)
560 SCREEN 0:WIDTH 40:PRINT "Thank you for playing!"
570 IF INKEY$<>"" THEN 570
580 PRINT "Play again? (Y/N)"
590 K$=INPUT$(1):IF K$="Y" OR K$="y" THEN GOSUB 800:GOTO 520
600 END
700 ' ---------- bad reading ----------
710 LOCATE 0,18:PRINT "Voice";I;"error";ERR
720 IF ERR=5 THEN PRINT "Cannot read this text:"
730 PRINT T$:END
800 ' ---------- title ----------
810 COLOR 15,1,1:SCREEN 1,2:WIDTH 32
820 LOCATE 9,2:PRINT "KOYORI RUNNER"
830 LOCATE 3,4:PRINT "Voice: Koyori-TTS (Koyori)"
840 LOCATE 3,5:PRINT "Unofficial port. Terms:"
850 LOCATE 3,6:PRINT "github.com/ksasao/":LOCATE 3,7:PRINT " koyori-tts-pico-for-msx"
860 RETURN
