10 ' KOYORI-TTS PICO FOR MSX DEMO
20 SCREEN 0:WIDTH 40:KEY OFF
30 PRINT "KOYORI-TTS PICO for MSX"
40 PRINT "Voice by Koyori-TTS (Koyori)"
44 PRINT "Unofficial port. Terms of use:"
46 PRINT "github.com/ksasao/"
48 PRINT "  koyori-tts-pico-for-msx"
50 PRINT
60 PRINT "1: konnichiwa"
70 PRINT "2: aoi umi"
80 PRINT "3: ashita ame ga furu no?"
90 PRINT "4: type your own (romaji/kana)"
100 PRINT "0: end"
110 PRINT:INPUT "No.";N
120 IF N=0 THEN END
130 IF N=1 THEN A$="konnichiwa, koyori pi^ko desu."
140 IF N=2 THEN A$="ao^i u^mi o, yukku^ri nagame^te imashita."
150 IF N=3 THEN A$="ashita, a^me ga fu^ru no?"
160 IF N=4 THEN LINE INPUT "TEXT:";A$
170 IF A$="" THEN 110
180 PRINT "Thinking... (CTRL+STOP: cancel)"
200 CALL SAY(A$)
210 PRINT "OK":GOTO 110
