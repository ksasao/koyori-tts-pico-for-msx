10 ' KOYORI-TTS PICO FOR MSX (SCC) DEMO
20 CLEAR 200,&HC400:DEFINT A-Z
30 SCREEN 0:WIDTH 40:KEY OFF
40 PRINT "KOYORI-TTS PICO for MSX  SCC version"
50 PRINT "Voice by Koyori-TTS (Koyori)"
60 PRINT "Unofficial port. Terms of use:"
70 PRINT "github.com/ksasao/"
80 PRINT "  koyori-tts-pico-for-msx"
90 PRINT
100 CALL KYINIT
110 FOR I=1 TO 3:READ A$:PRINT "Preparing";I;"/ 3"
120 CALL KYMAKE(I,A$):NEXT
130 DATA "konnichiwa, koyori pi^ko desu."
140 DATA "kyo^u wa, i^i tenki desu."
150 DATA "ashita, a^me ga fu^ru no?"
160 CLS:PRINT "1: konnichiwa":PRINT "2: ii tenki":PRINT "3: ame ga furu no?"
170 PRINT "4: type your own (romaji/kana)":PRINT "0: end"
180 PRINT:PRINT "The bar keeps moving while speaking."
190 ' --- main loop: BASIC runs while the voice plays ---
200 X=0:D=1
210 LOCATE X,12:PRINT " ":X=X+D:IF X=0 OR X=30 THEN D=-D
220 LOCATE X,12:PRINT "*"
230 LOCATE 0,14:IF PEEK(&HC400) THEN PRINT "speaking" ELSE PRINT "        "
240 K$=INKEY$:IF K$="" THEN 210
250 IF K$>="1" AND K$<="3" THEN CALL KYSAY(VAL(K$)):GOTO 210
260 IF K$="4" THEN 300
270 IF K$="0" THEN CALL KYSTOP:CLS:END
280 GOTO 210
300 LOCATE 0,16:LINE INPUT "TEXT:";A$:IF A$="" THEN 160
310 PRINT "Preparing...":CALL KYMAKE(4,A$):CALL KYSAY(4):GOTO 160
