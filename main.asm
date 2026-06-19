;========================================================================
; BRICK BREAKER - Iteration 3 (COMPLETE 3-LEVEL GAME WITH POWER-UPS)
; MASM 8086 Assembly - Runs on DOSBox 0.74-3
;
; FEATURES:
;   - 3 Levels with progressive difficulty
;   - Power-up system (3 types: Slow Ball, Fast Ball, Extra Life)
;   - Complete game lifecycle (Start -> Level 1 -> Level 2 -> Level 3 -> Win)
;   - Game Over and Restart functionality
;   - Pause system (Press P to pause/resume)
;   - High score saving/loading to file
;
; Assemble: TASM brick3.asm
; Link:     TLINK brick3.obj
; Run:      brick3.exe
;========================================================================

.MODEL SMALL
.STACK 200h

;========================================================================
; DATA SEGMENT
;========================================================================
.DATA

;-------------------- FILE HANDLING ------------------------------------
highScoreFile DB 'HIGHSCR.DAT', 0
fileHandle    DW ?
highScores    DB 5 DUP(16 DUP(0))  ; 5 entries * 16 bytes (name + score)
highScoreNames DB 'ALICE',0,'BOB',0,'CHARLIE',0,'DIANA',0,'EVE',0
highScoreValues DW 9500, 8200, 7100, 6400, 5050

;-------------------- HOME SCREEN ---------------------------------------
homeTitle1   DB '######  ######  ######  ##  ##', 0
homeTitle2   DB '##  ##  ##  ##    ##    ## ## ', 0
homeTitle3   DB '######  ######    ##    ####  ', 0
homeTitle4   DB '##  ##  ##  ##    ##    ## ## ', 0
homeTitle5   DB '######  ##  ##  ######  ##  ##', 0
homeWord1    DB 'BRICK', 0
homeWord2    DB 'BREAKER', 0
homeSub      DB '~ The Classic Arcade Experience ~', 0
homePress    DB 'Press any key to continue...', 0
homeFooter   DB 'Assembly Project - Iteration 3', 0

;-------------------- NAME INPUT SCREEN ---------------------------------
nameTitle    DB 'PLAYER REGISTRATION', 0
namePrompt   DB 'Enter your name:', 0
nameHint     DB '[Backspace = delete  |  Enter = continue]', 0
nameMaxLen   EQU 15
playerName   DB 16 DUP(0)
nameLen      DB 0

;-------------------- MAIN MENU SCREEN ----------------------------------
menuTitle    DB 'MAIN MENU', 0
menuOpt1     DB '  Start Game   ', 0
menuOpt2     DB '  Instructions ', 0
menuOpt3     DB '  High Scores  ', 0
menuOpt4     DB '  Exit         ', 0
menuHint     DB 'Use UP/DOWN arrows, ENTER to select', 0
welcomeMsg   DB 'Welcome, ', 0
selected     DB 0

;-------------------- INSTRUCTIONS SCREEN -------------------------------
insTitle     DB 'HOW TO PLAY', 0
insLine1     DB 'CONTROLS:', 0
insLine2     DB '  LEFT ARROW  - Move paddle left', 0
insLine3     DB '  RIGHT ARROW - Move paddle right', 0
insLine4     DB '  SPACE       - Launch the ball', 0
insLine5     DB '  P           - Pause/Resume', 0
insLine6     DB '  ESC         - Quit to menu', 0
insLine7     DB 'OBJECTIVE:', 0
insLine8     DB '  Break all the bricks using the ball.', 0
insLine9     DB '  Do not let the ball fall below paddle.', 0
insLine10    DB 'POWER-UPS:', 0
insLine11    DB '  S - Slow Ball (slows down ball speed)', 0
insLine12    DB '  F - Fast Ball (increases ball speed)', 0
insLine13    DB '  + - Extra Life (gain an extra life)', 0
insBack      DB 'Press ESC to return to Main Menu', 0

;-------------------- HIGH SCORE SCREEN ---------------------------------
hsTitle      DB 'HIGH SCORES', 0
hsHeader     DB 'RANK   PLAYER NAME           SCORE', 0
hsLine       DB '----------------------------------', 0
hsBack       DB 'Press ESC to return to Main Menu', 0

;-------------------- HUD LABELS ----------------------------------------
gScoreLbl    DB 'SCORE:', 0
gLivesLbl    DB 'LIVES:', 0
gLevelLbl    DB 'LEVEL:', 0
gPlayerLbl   DB 'PLAYER:', 0

;-------------------- GAME OVER SCREEN ----------------------------------
goTitle      DB  'GAME OVER', 0
goScoreMsg   DB  'Final Score: ', 0
goNameMsg    DB  'Player: ', 0
goPrompt     DB  'Press R to Restart  |  Press M for Menu', 0

;-------------------- WIN SCREEN ----------------------------------------
winTitle     DB  'YOU WIN!', 0
winMsg       DB  'Congratulations! You completed all levels!', 0
winScoreMsg  DB  'Final Score: ', 0
winPrompt    DB  'Press M for Menu', 0

;-------------------- LEVEL COMPLETE SCREEN -----------------------------
lcTitle      DB  'LEVEL COMPLETE!', 0
lcMsg        DB  'All bricks destroyed! Great job!', 0
lcNextMsg    DB  'Press any key to continue to next level...', 0

;-------------------- PAUSED SCREEN ------------------------------------
pauseTitle   DB  '=== PAUSED ===', 0
pauseHint    DB  'P = Resume  |  ESC = Quit to Menu', 0

;-------------------- GAME FOOTER ---------------------------------------
gFooter      DB 'SPACE=Launch  ARROWS=Move  P=Pause  ESC=Menu', 0

;-------------------- POWER-UP DATA ------------------------------------
powerUpActive      DB 0     ; 0=none, 1=slow, 2=fast
powerUpTimer       DW 0     ; frames remaining (slow/fast duration)
powerUpFallSpeed   DB 3    ; Frames between power-up moves (slower = higher number)
powerUpFallCounter DB 0  ; Counter for falling animation
powerUpX           DB 0     ; power-up column
powerUpY           DB 0     ; power-up row
powerUpFalling     DB 0     ; 1=falling
powerUpType        DB 0     ; 1=slow, 2=fast, 3=life

powerUpFallDelay DB 6     ; Frames between falling movements
paddleWidth     DB PADDLE_WIDTH    ; Current paddle width
defaultPaddleWidth EQU 12
;-------------------- LEVEL DATA ----------------------------------------
currentLevel    DB 1     ; 1, 2, or 3
levelBaseSpeed  DB 5     ; level 1 speed (normal)

;-------------------- BOX PARAMS ----------------------------------------
boxTop    DB 0
boxLeft   DB 0
boxBot    DB 0
boxRight  DB 0
boxAttr   DB 0

;-------------------- GAME STATE ----------------------------------------
ballX        DB 39
ballY        DB 18
ballDX       DB 1
balldy       DB 0FFh
ballLaunched DB 0

paddleX      DB 34
PADDLE_WIDTH EQU 12
PADDLE_ROW   EQU 21

lives        DB 3
score        DW 0
prevLives    DB 0FFh
prevScore    DW 0FFFFh

; Brick grid: 50 bricks (5 rows x 10 cols) with level-specific layouts
brickState   DB 50 DUP(1)

; Level 2 and 3 layouts (different brick patterns)
; 1 = brick present, 0 = missing (hole)
level3Layout db 1,1,1,1,1,1,1,1,1,1  ; row 0 - full
    db 1,1,1,0,0,0,0,1,1,1  ; row 1 - holes in middle
    db 1,1,0,0,0,0,0,0,1,1  ; row 2 - more holes
    db 1,0,0,0,0,0,0,0,0,1  ; row 3 - only edges
    db 1,1,1,1,1,1,1,1,1,1   ; row 4 - full

level2Layout db 1,0,1,0,1,1,0,1,0,1  ; row 0 - checker pattern
    db 0,1,0,1,0,0,1,0,1,0  ; row 1 - inverse checker
    db 1,0,1,0,1,1,0,1,0,1  ; row 2 - checker pattern
    db 0,1,0,1,0,0,1,0,1,0  ; row 3 - inverse checker
    db 1,1,1,1,1,1,1,1,1,1   ; row 4 - full

BRICK_ROWS   EQU 5
BRICK_COLS   EQU 10

; Score digits buffer
scoreStr     DB '0000', 0
livesStr     DB '3', 0

; Game flags
gameRunning  DB 0
paused       DB 0

; Temporary storage
tempRow      DB 0
tempCol      DB 0

; Ball movement throttle
ballCounter  DB 0
ball_speed   DB 5   ; dynamic, changes with power-ups and levels

; Keyboard state
leftPressed  DB 0
rightPressed DB 0

;========================================================================
; CODE SEGMENT
;========================================================================
.CODE

;========================================================================
; MAIN
;========================================================================
MAIN PROC
    MOV AX, @DATA
    MOV DS, AX
    
    ; Load high scores from file
    CALL LOAD_HIGH_SCORES

    CALL SHOW_HOME_SCREEN
    CALL SHOW_NAME_INPUT

MAIN_MENU_LOOP:
    CALL SHOW_MAIN_MENU

    CMP  AL, 0
    JNE  M_CHK1
    CALL PLAY_GAME
    JMP  MAIN_MENU_LOOP
M_CHK1:
    CMP  AL, 1
    JNE  M_CHK2
    CALL SHOW_INSTRUCTIONS
    JMP  MAIN_MENU_LOOP
M_CHK2:
    CMP  AL, 2
    JNE  M_CHK3
    CALL SHOW_HIGHSCORE
    JMP  MAIN_MENU_LOOP
    
M_CHK3:
    CMP  AL, 3
    JNE  MAIN_MENU_LOOP
    ; CALL SAVE_HIGH_SCORES
    CALL CLEAR_SCREEN
    MOV  AH, 4Ch
    INT  21h
MAIN ENDP

;------------------------------------------------------------------------
; LOAD_HIGH_SCORES - load scores from HIGHSCR.DAT
;------------------------------------------------------------------------
LOAD_HIGH_SCORES PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    
    ; First, initialize with default values (in case file doesn't exist)
    CALL INIT_DEFAULT_HIGH_SCORES
    
    ; Try to open1 file for reading
    MOV  AH, 3Dh
    MOV  AL, 0        ; read-only
    LEA  DX, highScoreFile
    INT  21h
    JC   LHS_DONE     ; If file doesn't exist, keep defaults
    
    MOV  fileHandle, AX
    
    ; Read 80 bytes (5 entries * 16 bytes)
    MOV  AH, 3Fh
    MOV  BX, fileHandle
    MOV  CX, 80
    LEA  DX, highScores
    INT  21h
    
    ; Close file
    MOV  AH, 3Eh
    MOV  BX, fileHandle
    INT  21h
    
LHS_DONE:
    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
LOAD_HIGH_SCORES ENDP

;------------------------------------------------------------------------
; INIT_DEFAULT_HIGH_SCORES - initialize default high scores
;------------------------------------------------------------------------
INIT_DEFAULT_HIGH_SCORES PROC
    PUSH AX
    PUSH CX
    PUSH DI
    
    ; Clear all high scores first
    MOV  CX, 80
    LEA  DI, highScores
    MOV  AL, 0
    REP  STOSB
    
    ; Entry 1: ALICE - 9500
    MOV  word ptr [highScores + 10], 9500
    MOV  byte ptr [highScores + 0], 'A'
    MOV  byte ptr [highScores + 1], 'L'
    MOV  byte ptr [highScores + 2], 'I'
    MOV  byte ptr [highScores + 3], 'C'
    MOV  byte ptr [highScores + 4], 'E'
    MOV  byte ptr [highScores + 5], 0
    
    ; Entry 2: BOB - 8200
    MOV  word ptr [highScores + 26], 8200
    MOV  byte ptr [highScores + 16], 'B'
    MOV  byte ptr [highScores + 17], 'O'
    MOV  byte ptr [highScores + 18], 'B'
    MOV  byte ptr [highScores + 19], 0
    
    ; Entry 3: CHARLIE - 7100
    MOV  word ptr [highScores + 42], 7100
    MOV  byte ptr [highScores + 32], 'C'
    MOV  byte ptr [highScores + 33], 'H'
    MOV  byte ptr [highScores + 34], 'A'
    MOV  byte ptr [highScores + 35], 'R'
    MOV  byte ptr [highScores + 36], 'L'
    MOV  byte ptr [highScores + 37], 'I'
    MOV  byte ptr [highScores + 38], 'E'
    MOV  byte ptr [highScores + 39], 0
    
    ; Entry 4: DIANA - 6400
    MOV  word ptr [highScores + 58], 6400
    MOV  byte ptr [highScores + 48], 'D'
    MOV  byte ptr [highScores + 49], 'I'
    MOV  byte ptr [highScores + 50], 'A'
    MOV  byte ptr [highScores + 51], 'N'
    MOV  byte ptr [highScores + 52], 'A'
    MOV  byte ptr [highScores + 53], 0
    
    ; Entry 5: EVE - 5050
    MOV  word ptr [highScores + 74], 5050
    MOV  byte ptr [highScores + 64], 'E'
    MOV  byte ptr [highScores + 65], 'V'
    MOV  byte ptr [highScores + 66], 'E'
    MOV  byte ptr [highScores + 67], 0
    
    POP  DI
    POP  CX
    POP  AX
    RET
INIT_DEFAULT_HIGH_SCORES ENDP
;------------------------------------------------------------------------
; SAVE_HIGH_SCORES - save scores to HIGHSCR.DAT
;------------------------------------------------------------------------
SAVE_HIGH_SCORES PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    
    ; Create/overwrite file
    MOV  AH, 3Ch
    MOV  CX, 0
    LEA  DX, highScoreFile
    INT  21h
    JC   SHS_DONE
    
    MOV  fileHandle, AX
    
    ; Write 80 bytes
    MOV  AH, 40h
    MOV  BX, fileHandle
    MOV  CX, 80
    LEA  DX, highScores
    INT  21h
    
    ; Close file
    MOV  AH, 3Eh
    MOV  BX, fileHandle
    INT  21h
    
SHS_DONE:
    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
SAVE_HIGH_SCORES ENDP

;------------------------------------------------------------------------
; UPDATE_HIGH_SCORES - check if current score is a high score
;------------------------------------------------------------------------
; UPDATE_HIGH_SCORES PROC
;     PUSH AX
;     PUSH BX
;     PUSH CX
;     PUSH DX
;     PUSH SI
;     PUSH DI
    
;     MOV  CX, 5
;     MOV  SI, OFFSET highScores + 10  ; points to first score
;     MOV  BX, 0                        ; entry index (0-4)
    
; COMPARE_LOOP:
;     MOV  AX, [SI]
;     CMP  score, AX
;     JA   FOUND_HIGH_SCORE
;     ADD  SI, 16
;     INC  BX
;     LOOP COMPARE_LOOP
;     JMP  UPDATE_DONE    ; No new high score
    
; FOUND_HIGH_SCORE:
;     ; BX = position to insert (0-4)
;     ; If it's the last position (4), just overwrite
;     CMP  BX, 4
;     JE   INSERT_SCORE
    
;     ; Shift entries from position 4 down to BX+1
;     MOV  DI, OFFSET highScores + 64   ; Last entry (entry 4, offset 64)
;     MOV  SI, DI
;     SUB  SI, 16                        ; Previous entry
    
;     MOV  CX, 4
;     SUB  CX, BX                        ; Number of entries to shift
    
; SHIFT_LOOP:
;     PUSH CX
;     MOV  CX, 16                        ; Copy 16 bytes
;     REP  MOVSB                         ; Copy from SI to DI
;     POP  CX
;     SUB  DI, 32                        ; Move DI back two entries
;     SUB  SI, 32                        ; Move SI back two entries
;     LOOP SHIFT_LOOP
    
; INSERT_SCORE:
;     ; Calculate insertion position in highScores array
;     MOV  AX, BX
;     MOV  DL, 16
;     MUL  DL
;     MOV  DI, OFFSET highScores
;     ADD  DI, AX
    
;     ; Insert player name (copy until null or max 15 chars)
;     MOV  SI, OFFSET playerName
;     MOV  CX, 15
; COPY_NAME_LOOP:
;     MOV  AL, [SI]
;     MOV  [DI], AL
;     CMP  AL, 0
;     JE   NAME_COPIED
;     INC  SI
;     INC  DI
;     LOOP COPY_NAME_LOOP
; NAME_COPIED:
    
;     ; Insert score at offset 10 from entry start
;     MOV  DI, OFFSET highScores
;     ADD  DI, AX
;     ADD  DI, 10
;     MOV  AX, score
;     MOV  [DI], AX
    
; UPDATE_DONE:
;     CALL SAVE_HIGH_SCORES
;     POP  DI
;     POP  SI
;     POP  DX
;     POP  CX
;     POP  BX
;     POP  AX
;     RET
; UPDATE_HIGH_SCORES ENDP
;------------------------------------------------------------------------
; UPDATE_HIGH_SCORES - check if current score is a high score
;------------------------------------------------------------------------
UPDATE_HIGH_SCORES PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI
    
    MOV  CX, 5                    ; Initialize CX for 5 entries
    MOV  SI, OFFSET highScores + 10  ; points to first score
    MOV  BX, 0                    ; entry index (0-4)
    
COMPARE_LOOP:
    MOV  AX, [SI]
    CMP  score, AX
    JA   FOUND_HIGH_SCORE
    ADD  SI, 16
    INC  BX
    LOOP COMPARE_LOOP
    JMP  UPDATE_DONE              ; No new high score
    
FOUND_HIGH_SCORE:
    ; BX = position to insert (0-4)
    ; If it's the last position (4), just overwrite
    CMP  BX, 4
    JE   INSERT_SCORE
    
    ; Shift entries from position 4 down to BX+1
    MOV  DI, OFFSET highScores + 64   ; Last entry (entry 4, offset 64)
    MOV  SI, DI
    SUB  SI, 16                        ; Previous entry
    
    MOV  CX, 4
    SUB  CX, BX                        ; Number of entries to shift
    CMP  CX, 0
    JLE  INSERT_SCORE
    
SHIFT_LOOP:
    PUSH CX
    MOV  CX, 16                        ; Copy 16 bytes
    REP  MOVSB                         ; Copy from SI to DI
    POP  CX
    SUB  DI, 32                        ; Move DI back two entries
    SUB  SI, 32                        ; Move SI back two entries
    LOOP SHIFT_LOOP
    
INSERT_SCORE:
    ; Calculate insertion position in highScores array
    MOV  AX, BX
    MOV  DL, 16
    MUL  DL
    MOV  DI, OFFSET highScores
    ADD  DI, AX
    
    ; Insert player name (copy until null or max 15 chars)
    MOV  SI, OFFSET playerName
    MOV  CX, 15
COPY_NAME_LOOP:
    MOV  AL, [SI]
    MOV  [DI], AL
    CMP  AL, 0
    JE   NAME_COPIED
    INC  SI
    INC  DI
    LOOP COPY_NAME_LOOP
NAME_COPIED:
    
    ; Insert score at offset 10 from entry start
    MOV  DI, OFFSET highScores
    ADD  DI, AX
    ADD  DI, 10
    MOV  AX, score
    MOV  [DI], AX
    
UPDATE_DONE:
    POP  DI
    POP  SI
    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
UPDATE_HIGH_SCORES ENDP
;------------------------------------------------------------------------
; CLEAR_SCREEN
;------------------------------------------------------------------------
CLEAR_SCREEN PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX

    ;06h = scroll up window, AL=lines to scroll (0=clear whole), BH=attribute, CX=top-left row/col, DX=bottom-right row/col
    MOV  AH, 06h
    MOV  AL, 0
    MOV  BH, 07h
    MOV  CX, 0000h
    MOV  DX, 184Fh
    INT  10h

    ;set the ending position of the cursor
    ;02h = set cursor position, BH=page (0), DH=row, DL=cols
    MOV  AH, 02h
    MOV  BH, 0
    MOV  DH, 24
    MOV  DL, 79
    INT  10h

    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
CLEAR_SCREEN ENDP

;------------------------------------------------------------------------
; SET_CURSOR  DH=row, DL=col
;------------------------------------------------------------------------
SET_CURSOR PROC
    PUSH AX
    PUSH BX

    MOV  AH, 02h
    MOV  BH, 0
    INT  10h
    
    POP  BX
    POP  AX
    RET
SET_CURSOR ENDP

;------------------------------------------------------------------------
; PRINT_STRING  SI=str, DH=row, DL=col, BL=attr
;------------------------------------------------------------------------
PRINT_STRING PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    CALL SET_CURSOR
PS_LOOP:
    MOV  AL, [SI]
    CMP  AL, 0
    JE   PS_DONE
    PUSH BX
    ;09h = write character and attribute at cursor, AL=char, BH=page (0), BL=attr, CX=count
    MOV  AH, 09h
    MOV  BH, 0
    MOV  CX, 1
    INT  10h
    POP  BX
    INC  DL
    CALL SET_CURSOR
    INC  SI
    JMP  PS_LOOP
PS_DONE:
    POP  SI
    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
PRINT_STRING ENDP

;------------------------------------------------------------------------
; DRAW_HLINE  DH=row, DL=col, CX=count, AL=char, BL=attr
;------------------------------------------------------------------------
DRAW_HLINE PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    CALL SET_CURSOR
    MOV  AH, 09h
    MOV  BH, 0
    INT  10h
    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
DRAW_HLINE ENDP

;------------------------------------------------------------------------
; DRAW_VLINE  DH=top row, DL=col, CX=count, AL=char, BL=attr
;------------------------------------------------------------------------
DRAW_VLINE PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
DV_LOOP:
    PUSH CX
    CALL SET_CURSOR
    MOV  AH, 09h
    MOV  BH, 0
    MOV  CX, 1
    INT  10h
    POP  CX
    INC  DH
    LOOP DV_LOOP
    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
DRAW_VLINE ENDP

;------------------------------------------------------------------------
; PUT_CHAR_AT  DH=row, DL=col, AL=char, BL=attr
;------------------------------------------------------------------------
PUT_CHAR_AT PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    CALL SET_CURSOR
    MOV  AH, 09h
    MOV  BH, 0
    MOV  CX, 1
    INT  10h
    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
PUT_CHAR_AT ENDP

;------------------------------------------------------------------------
; BOX  uses boxTop/Left/Bot/Right/Attr
;------------------------------------------------------------------------
BOX PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX

    MOV  DH, boxTop
    MOV  DL, boxLeft
    MOV  AL, '+'
    MOV  BL, boxAttr
    CALL PUT_CHAR_AT

    MOV  DH, boxTop
    MOV  DL, boxLeft
    INC  DL
    MOV  AL, boxRight
    SUB  AL, boxLeft
    DEC  AL
    MOV  AH, 0
    MOV  CX, AX
    MOV  AL, '-'
    MOV  BL, boxAttr
    CALL DRAW_HLINE

    MOV  DH, boxTop
    MOV  DL, boxRight
    MOV  AL, '+'
    MOV  BL, boxAttr
    CALL PUT_CHAR_AT

    MOV  DH, boxBot
    MOV  DL, boxLeft
    MOV  AL, '+'
    MOV  BL, boxAttr
    CALL PUT_CHAR_AT

    MOV  DH, boxBot
    MOV  DL, boxLeft
    INC  DL
    MOV  AL, boxRight
    SUB  AL, boxLeft
    DEC  AL
    MOV  AH, 0
    MOV  CX, AX
    MOV  AL, '-'
    MOV  BL, boxAttr
    CALL DRAW_HLINE

    MOV  DH, boxBot
    MOV  DL, boxRight
    MOV  AL, '+'
    MOV  BL, boxAttr
    CALL PUT_CHAR_AT

    MOV  DH, boxTop
    INC  DH
    MOV  DL, boxLeft
    MOV  AL, boxBot
    SUB  AL, boxTop
    DEC  AL
    MOV  AH, 0
    MOV  CX, AX
    MOV  AL, '|'
    MOV  BL, boxAttr
    CALL DRAW_VLINE

    MOV  DH, boxTop
    INC  DH
    MOV  DL, boxRight
    MOV  AL, boxBot
    SUB  AL, boxTop
    DEC  AL
    MOV  AH, 0
    MOV  CX, AX
    MOV  AL, '|'
    MOV  BL, boxAttr
    CALL DRAW_VLINE

    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
BOX ENDP

;------------------------------------------------------------------------
; CALL_BOX  CH=top, CL=left, DH=bot, DL=right, BL=attr
;------------------------------------------------------------------------
CALL_BOX PROC
    MOV  boxTop,  CH
    MOV  boxLeft, CL
    MOV  boxBot,  DH
    MOV  boxRight,DL
    MOV  boxAttr, BL
    CALL BOX
    RET
CALL_BOX ENDP

;========================================================================
; SCORE / LIVES DISPLAY
;========================================================================

;------------------------------------------------------------------------
; SCORE_TO_STR - converts score DW to 4-digit ASCII in scoreStr
;------------------------------------------------------------------------
SCORE_TO_STR PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX

    MOV  AX, score
    MOV  BX, 10

    MOV  DX, 0
    DIV  BX
    ADD  DL, '0'
    MOV  scoreStr+3, DL

    MOV  DX, 0
    DIV  BX
    ADD  DL, '0'
    MOV  scoreStr+2, DL

    MOV  DX, 0
    DIV  BX
    ADD  DL, '0'
    MOV  scoreStr+1, DL

    MOV  DX, 0
    DIV  BX
    ADD  DL, '0'
    MOV  scoreStr+0, DL

    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
SCORE_TO_STR ENDP

;------------------------------------------------------------------------
; UPDATE_HUD - redraws score and lives only when changed
;------------------------------------------------------------------------
UPDATE_HUD PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    MOV  AX, score
    CMP  AX, prevScore
    JE   UH_CHK_LIVES
    MOV  prevScore, AX
    CALL SCORE_TO_STR
    LEA  SI, scoreStr
    MOV  DH, 1
    MOV  DL, 9
    MOV  BL, 70h
    CALL PRINT_STRING

UH_CHK_LIVES:
    MOV  AL, lives
    CMP  AL, prevLives
    JE   UH_DONE
    MOV  prevLives, AL
    ADD  AL, '0'
    MOV  DH, 1
    MOV  DL, 30
    MOV  BL, 74h
    CALL PUT_CHAR_AT

UH_DONE:
    POP  SI
    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
UPDATE_HUD ENDP

;========================================================================
; LEVEL-SPECIFIC BRICK LAYOUT
;========================================================================

;------------------------------------------------------------------------
; INIT_BRICKS_FOR_LEVEL - initialize brick layout based on current level
;------------------------------------------------------------------------
INIT_BRICKS_FOR_LEVEL PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH SI
    
    MOV  AL, currentLevel
    
    CMP  AL, 1
JE   IBL_LEVEL1

CMP  AL, 2
JE   IBL_LEVEL2

MOV  CX, 50
MOV  BX, 0
IBL_LEVEL3_LOOP:
    MOV  byte ptr brickState[BX], 1
    INC  BX
    LOOP IBL_LEVEL3_LOOP  
    JMP  IBL_SET_SPEED

IBL_LEVEL1:
    LEA  SI, level3Layout
    JMP  IBL_LOAD
    
IBL_LEVEL2:
    LEA  SI, level2Layout
    JMP  IBL_LOAD
    
IBL_LEVEL3:
    LEA  SI, level3Layout
    
IBL_LOAD:
    MOV  CX, 50
    MOV  BX, 0
IBL_LOAD_LOOP:
    MOV  AL, [SI]
    MOV  brickState[BX], AL
    INC  SI
    INC  BX
    LOOP IBL_LOAD_LOOP
    
IBL_SET_SPEED:
    ; Set ball speed based on level
    MOV  AL, currentLevel
    CMP  AL, 1
    JE   IBL_SPEED1
    CMP  AL, 2
    JE   IBL_SPEED2
    ; Level 3 - fastest
    MOV  ball_speed, 3
    JMP  IBL_DONE
IBL_SPEED1:
    MOV  ball_speed, 5
    JMP  IBL_DONE
IBL_SPEED2:
    MOV  ball_speed, 4
    
IBL_DONE:
    POP  SI
    POP  CX
    POP  BX
    POP  AX
    RET
INIT_BRICKS_FOR_LEVEL ENDP

;========================================================================
; DRAW GAME SCREEN
;========================================================================
DRAW_GAME_SCREEN PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    CALL CLEAR_SCREEN

    MOV  CH, 0
    MOV  CL, 0
    MOV  DH, 24
    MOV  DL, 79
    MOV  BL, 0Eh
    CALL CALL_BOX

    MOV  DH, 1
    MOV  DL, 1
    MOV  CX, 78
    MOV  AL, ' '
    MOV  BL, 70h
    CALL DRAW_HLINE

    LEA  SI, gScoreLbl
    MOV  DH, 1
    MOV  DL, 2
    MOV  BL, 70h
    CALL PRINT_STRING

    CALL SCORE_TO_STR
    LEA  SI, scoreStr
    MOV  DH, 1
    MOV  DL, 9
    MOV  BL, 70h
    CALL PRINT_STRING

    LEA  SI, gLivesLbl
    MOV  DH, 1
    MOV  DL, 22
    MOV  BL, 74h
    CALL PRINT_STRING

    MOV  AL, lives
    ADD  AL, '0'
    MOV  DH, 1
    MOV  DL, 30
    MOV  BL, 74h
    CALL PUT_CHAR_AT

    LEA  SI, gLevelLbl
    MOV  DH, 1
    MOV  DL, 38
    MOV  BL, 71h
    CALL PRINT_STRING

    MOV  AL, currentLevel
    ADD  AL, '0'
    MOV  DH, 1
    MOV  DL, 44
    MOV  BL, 71h
    CALL PUT_CHAR_AT

    LEA  SI, gPlayerLbl
    MOV  DH, 1
    MOV  DL, 54
    MOV  BL, 70h
    CALL PRINT_STRING

    LEA  SI, playerName
    MOV  DH, 1
    MOV  DL, 62
    MOV  BL, 74h
    CALL PRINT_STRING

    MOV  DH, 2
    MOV  DL, 1
    MOV  CX, 78
    MOV  AL, '='
    MOV  BL, 0Eh
    CALL DRAW_HLINE

    CALL DRAW_ALL_BRICKS

    LEA  SI, gFooter
    MOV  DH, 23
    MOV  DL, 22
    MOV  BL, 07h
    CALL PRINT_STRING

    POP  SI
    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
DRAW_GAME_SCREEN ENDP

;========================================================================
; DRAW_ALL_BRICKS
;========================================================================
DRAW_ALL_BRICKS PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    MOV  SI, 0 ; brick index
    MOV  DH, 4  ; start screen row
    MOV  BL, 14h   ; Start color (Red on black)

DAB_ROW_LOOP:
    MOV  DL, 10 ; start col

DAB_COL_LOOP:
    CMP  byte ptr brickState[SI], 1
    JNE  DAB_DEAD

    MOV  AL, 0DBh
    MOV  CX, 5
    CALL DRAW_HLINE
    JMP  DAB_NEXT_COL

DAB_DEAD:
    ; MOV  AL, ' '
    ; MOV  CX, 5
    ; CALL DRAW_HLINE
    jmp DAB_NEXT_COL

DAB_NEXT_COL:
    ADD  DL, 6
    INC  SI
    MOV  AX, SI
    MOV  CL, 10
    DIV  CL
    CMP  AH, 0
    JNE  DAB_COL_LOOP

    ADD  DH, 2

    CMP  SI, 50
    JGE  DAB_DONE

    CMP  BL, 14h ;red
    JNE  DAB_C2
    MOV  BL, 12h
    JMP  DAB_ROW_LOOP
DAB_C2:
    CMP  BL, 12h ;green
    JNE  DAB_C3
    MOV  BL, 16h
    JMP  DAB_ROW_LOOP
DAB_C3:
    CMP  BL, 16h ;yellow
    JNE  DAB_C4
    MOV  BL, 13h ;orange
    JMP  DAB_ROW_LOOP
DAB_C4:
    MOV  BL, 15h ;cyan
    JMP  DAB_ROW_LOOP

DAB_DONE:
    POP  SI
    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
DRAW_ALL_BRICKS ENDP

;========================================================================
; BRICK ROW/COL SCREEN CONVERSION
;========================================================================
BRICK_ROW_SCREEN PROC
    PUSH AX
    MOV  AH, 0
    MOV  DL, 2  ; Each brick row = 2 screen rows
    MUL  DL      ; row × 2
    ADD  AL, 4   ; +4 (starting row offset)
    MOV  DH, AL     ; final pos=0*2+4
    POP  AX
    RET
BRICK_ROW_SCREEN ENDP

BRICK_COL_SCREEN PROC
    PUSH AX

    MOV  AH, 0
    MOV  DL, 6
    MUL  DL
    ADD  AL, 10
    MOV  DL, AL

    POP  AX
    RET
BRICK_COL_SCREEN ENDP

;------------------------------------------------------------------------
; ERASE_BRICK
;------------------------------------------------------------------------
ERASE_BRICK PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX

    MOV  AX, BX
    MOV  CL, 10
    DIV  CL

    MOV  tempRow, AL
    MOV  tempCol, AH

    CALL BRICK_ROW_SCREEN
    MOV  tempRow, DH

    MOV  AL, tempCol
    CALL BRICK_COL_SCREEN

    MOV  DH, tempRow
    MOV  AL, ' '
    MOV  CX, 5
    MOV  BL, 07h
    CALL DRAW_HLINE

    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
ERASE_BRICK ENDP

;========================================================================
; POWER-UP SYSTEM
;========================================================================

;------------------------------------------------------------------------
; SPAWN_POWER_UP - randomly spawn a power-up when brick breaks
; Input: BX = brick index (for position)
;------------------------------------------------------------------------
SPAWN_POWER_UP PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    
    ; 20% chance to spawn power-up
    MOV  AH, 00h
    INT  1Ah          ; get system timer ticks
    MOV  AL, DL
    MOV  AH, 0
    MOV  CL, 100
    DIV  CL
    CMP  AH, 20       ; if remainder < 20 (20% chance)
    JB  SPU_CONTINUE
    JMP   SPU_DONE
SPU_CONTINUE:    
    ; Random power-up type (1-4)
    MOV  AH, 00h
    INT  1Ah
    MOV  AL, DL
    MOV  AH, 0
    MOV  CL, 4        ; Changed from 3 to 4 for 4 bonus types
    DIV  CL
    INC  AH           ; 1, 2, 3, or 4
    MOV  powerUpType, AH
    
    ; Calculate brick position to spawn power-up
    MOV  AX, BX
    MOV  CL, 10
    DIV  CL
    CALL BRICK_ROW_SCREEN
    MOV  powerUpY, DH
    INC  powerUpY     ; spawn just below brick
    
    MOV  AL, tempCol
    CALL BRICK_COL_SCREEN
    MOV  powerUpX, DL
    ADD  powerUpX, 2  ; center of brick
    
    ; Boundary checking - keep inside game area (not on walls)
    CMP  powerUpX, 2
    JAE  SPU_X_MIN_OK
    MOV  powerUpX, 2
SPU_X_MIN_OK:
    CMP  powerUpX, 76
    JBE  SPU_X_MAX_OK
    MOV  powerUpX, 76
SPU_X_MAX_OK:
    
    MOV  powerUpFalling, 1
    MOV  powerUpFallCounter, 0
    
    ; Draw power-up symbol
    MOV  DH, powerUpY
    MOV  DL, powerUpX
    MOV  AL, '?'
    CMP  powerUpType, 1
    JNE  SPU_CHK2
    MOV  AL, 'S'      ; Slow ball
    JMP  SPU_DRAW
SPU_CHK2:
    CMP  powerUpType, 2
    JNE  SPU_CHK3
    MOV  AL, 'F'      ; Fast ball
    JMP  SPU_DRAW
SPU_CHK3:
    CMP  powerUpType, 3
    JNE  SPU_CHK4
    MOV  AL, '+'      ; Extra life
    JMP  SPU_DRAW
SPU_CHK4:
    MOV  AL, 'P'      ; Paddle size increase
SPU_DRAW:
    MOV  BL, 0Eh      ; yellow
    CALL PUT_CHAR_AT
    
SPU_DONE:
    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
SPAWN_POWER_UP ENDP

;------------------------------------------------------------------------
; UPDATE_POWER_UPS - move falling power-ups and check paddle collision
;------------------------------------------------------------------------
UPDATE_POWER_UPS PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    
    CMP  powerUpFalling, 1
    JE   UPU_CONTINUE
    JMP  UPU_DONE
    
UPU_CONTINUE:
    ; Slow down falling speed
    INC  powerUpFallCounter
    MOV  AL, powerUpFallCounter
    CMP  AL, powerUpFallSpeed
    JAE  UPU_CON
    JMP   UPU_DONE      ; Not time to move yet
UPU_CON:    
    ; Reset counter
    MOV  powerUpFallCounter, 0
    
    ; Erase current power-up
    MOV  DH, powerUpY
    MOV  DL, powerUpX
    MOV  AL, ' '
    MOV  BL, 07h
    CALL PUT_CHAR_AT
    
    ; Move down
    INC  powerUpY
    
    ; Check if reached paddle row
    MOV  AL, powerUpY
    CMP  AL, PADDLE_ROW
    JGE  UPU_CHECK_PADDLE
    
    ; Check if reached bottom (missed - row 22)
    CMP  AL, 22
    JL   UPU_CONT
    JMP  UPU_MISS
  UPU_CONT:  
    ; Redraw at new position
    MOV  DH, powerUpY
    MOV  DL, powerUpX
    
    ; Draw appropriate symbol
    MOV  AL, '?'
    CMP  powerUpType, 1
    JNE  UPU_TYPE2
    MOV  AL, 'S'      ; Slow ball
    JMP  UPU_DRAW
UPU_TYPE2:
    CMP  powerUpType, 2
    JNE  UPU_TYPE3
    MOV  AL, 'F'      ; Fast ball
    JMP  UPU_DRAW
UPU_TYPE3:
    CMP  powerUpType, 3
    JNE  UPU_TYPE4
    MOV  AL, '+'      ; Extra life
    JMP  UPU_DRAW
UPU_TYPE4:
    MOV  AL, 'P'      ; Paddle size
UPU_DRAW:
    MOV  BL, 0Eh      ; Yellow color
    CALL PUT_CHAR_AT
    JMP  UPU_DONE
    
UPU_CHECK_PADDLE:
    ; Check if caught by paddle
    MOV  AL, powerUpX
    CMP  AL, paddleX
    JAE  UPU_CONTINUE_CHECK
    JMP   UPU_MISS
UPU_CONTINUE_CHECK:    
    MOV  AH, paddleX
    ADD  AH, paddleWidth    ; Use paddleWidth variable
    CMP  AL, AH
    JAE  UPU_MISS
    
    ; Power-up caught! Apply effect based on type
    CMP  powerUpType, 1
    JNE  UPU_APPLY2
    ; ===== SLOW BALL =====
    MOV  ball_speed, 10
    MOV  powerUpActive, 1
    MOV  powerUpTimer, 300
    JMP  UPU_APPLIED
    
UPU_APPLY2:
    CMP  powerUpType, 2
    JNE  UPU_APPLY3
    ; ===== FAST BALL =====
    MOV  ball_speed, 2
    MOV  powerUpActive, 2
    MOV  powerUpTimer, 300
    JMP  UPU_APPLIED
    
UPU_APPLY3:
    CMP  powerUpType, 3
    JNE  UPU_APPLY4
    ; ===== EXTRA LIFE =====
    CMP  lives, 9
    JAE  UPU_APPLIED
    INC  lives
    CALL UPDATE_HUD
    JMP  UPU_APPLIED
    
UPU_APPLY4:
    ; ===== PADDLE SIZE INCREASE =====
    CMP  paddleWidth, 20    ; Max width limit
    JAE  UPU_APPLIED
    CALL ERASE_PADDLE
    ADD  paddleWidth, 2      ; Increase by 2
    ; Adjust paddleX to keep centered
    CMP  paddleX, 2
    JBE  UPU_NO_ADJUST
    SUB  paddleX, 1
UPU_NO_ADJUST:
    CALL DRAW_PADDLE
    ; No timer for paddle size - permanent for level
    JMP  UPU_APPLIED
    
UPU_APPLIED:
    MOV  powerUpFalling, 0
    JMP  UPU_DONE
    
UPU_MISS:
    MOV  powerUpFalling, 0
    
UPU_DONE:
    ; Update power-up timer for active effects
    CMP  powerUpActive, 0
    JE   UPU_EXIT
    DEC  powerUpTimer
    CMP  powerUpTimer, 0
    JNE  UPU_EXIT
    
    ; Power-up expired, restore normal speed
    MOV  AL, currentLevel
    CMP  AL, 1
    JE   UPU_RESET1
    CMP  AL, 2
    JE   UPU_RESET2
    MOV  ball_speed, 3
    JMP  UPU_RESET_DONE
UPU_RESET1:
    MOV  ball_speed, 5
    JMP  UPU_RESET_DONE
UPU_RESET2:
    MOV  ball_speed, 4
UPU_RESET_DONE:
    MOV  powerUpActive, 0
    
UPU_EXIT:
    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
UPDATE_POWER_UPS ENDP
;========================================================================
; GAME OBJECT DRAWING
;========================================================================
DRAW_PADDLE PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    MOV  DH, PADDLE_ROW
    MOV  DL, paddleX
    MOV  CL, paddleWidth    ; Use variable instead of constant
    MOV  CH, 0
    MOV  AL, 0DBh
    MOV  BL, 0Fh
    CALL DRAW_HLINE
    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
DRAW_PADDLE ENDP

ERASE_PADDLE PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    MOV  DH, PADDLE_ROW
    MOV  DL, paddleX
    MOV  CL, paddleWidth    ; Use variable instead of constant
    MOV  CH, 0
    MOV  AL, ' '
    MOV  BL, 07h
    CALL DRAW_HLINE
    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
ERASE_PADDLE ENDP

DRAW_BALL PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    MOV  DH, ballY
    MOV  DL, ballX
    MOV  AL, 'O'
    MOV  BL, 0Fh
    CALL PUT_CHAR_AT
    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
DRAW_BALL ENDP

ERASE_BALL PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    MOV  DH, ballY
    MOV  DL, ballX
    MOV  AL, ' '
    MOV  BL, 07h
    CALL PUT_CHAR_AT
    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
ERASE_BALL ENDP

;------------------------------------------------------------------------
; FRAME_DELAY
;------------------------------------------------------------------------
FRAME_DELAY PROC
    PUSH AX
    PUSH CX
    PUSH DX
    MOV  AH, 86h
    MOV  CX, 0000h
    MOV  DX, 80E8h
    INT  15h
    POP  DX
    POP  CX
    POP  AX
    RET
FRAME_DELAY ENDP

;========================================================================
; GAME LOGIC
;========================================================================

COUNT_ALIVE PROC
    PUSH BX
    PUSH CX
    MOV  AX, 0
    MOV  CX, 50
    MOV  BX, 0
CA_LOOP:
    CMP  byte ptr brickState[BX], 1
    JNE  CA_SKIP
    INC  AX
CA_SKIP:
    INC  BX
    LOOP CA_LOOP
    POP  CX
    POP  BX
    RET
COUNT_ALIVE ENDP

RESET_BALL PROC
    PUSH AX
    PUSH DX
    MOV  AL, paddleX
    MOV  AH, 0
    MOV  CL, paddleWidth
    SHR  CL, 1           ; Divide by 2
    ADD  AL, CL
    MOV  ballX, AL
    MOV  ballY, PADDLE_ROW - 1
    MOV  ballDX, 1
    MOV  balldy, 0FFh
    MOV  ballLaunched, 0
    POP  DX
    POP  AX
    RET
RESET_BALL ENDP

INIT_GAME PROC
    PUSH AX
    PUSH CX
    PUSH BX

    MOV  currentLevel, 1
    MOV  lives, 3
    MOV  score, 0
    MOV  prevScore, 0FFFFh
    MOV  prevLives, 0FFh
    MOV  paddleX, 34
    MOV  paddleWidth, 12          ; ADD THIS LINE - initialize paddle width
    MOV  ballCounter, 0
    MOV  leftPressed, 0
    MOV  rightPressed, 0
    MOV  powerUpActive, 0
    MOV  powerUpFalling, 0
    MOV  powerUpFallCounter, 0    ; ADD THIS LINE
    MOV  powerUpFallSpeed, 6       ; ADD THIS LINE
    MOV  ball_speed, 5

    CALL INIT_BRICKS_FOR_LEVEL
    CALL RESET_BALL

    POP  BX
    POP  CX
    POP  AX
    RET
INIT_GAME ENDP
;========================================================================
; CHECK_BRICK_COLLISION
;========================================================================
CHECK_BRICK_COLLISION PROC
    PUSH BX
    PUSH CX
    PUSH DX

    MOV  BX, 0   ; Start at brick index 0
    MOV  AL, 0   ; Return value (0 = no hit)

CBC_LOOP:
    CMP  BX, 50
    JL   CBC_CONTINUE
    JMP  CBC_DONE
CBC_CONTINUE:
    CMP  byte ptr brickState[BX], 1
    JE   CBC_HIT_CHECK
    JMP  CBC_NEXT
CBC_HIT_CHECK:
    MOV  AX, BX
    MOV  CL, 10
    DIV  CL

    MOV  tempRow, AL
    MOV  tempCol, AH

    CALL BRICK_ROW_SCREEN  ; Returns screen row in DH
    MOV  tempRow, DH

    MOV  AL, tempCol
    CALL BRICK_COL_SCREEN  ; Returns screen col in DL

    MOV  DH, tempRow
    MOV  AL, ballY
    CMP  AL, DH
    JNE  CBC_NEXT

    MOV  AL, ballX
    CMP  AL, DL
    JB   CBC_NEXT
    MOV  AH, DL
    ADD  AH, 4
    CMP  AL, AH
    JA   CBC_NEXT

    ; HIT!
    MOV  byte ptr brickState[BX], 0

    PUSH BX
    CALL ERASE_BRICK
    POP  BX

    ; Add points based on brick color
    MOV  AX, BX
    MOV  CL, 10
    DIV  CL
    CMP  AL, 0
    JNE  CBC_PTS2
    ADD  score, 10   ; red bricks
    JMP  CBC_ADD_PTS
CBC_PTS2:
    CMP  AL, 1
    JNE  CBC_PTS3
    ADD  score, 10   ; green bricks
    JMP  CBC_ADD_PTS
CBC_PTS3:
    CMP  AL, 2
    JNE  CBC_PTS4
    ADD  score, 20   ; yellow bricks (harder)
    JMP  CBC_ADD_PTS
CBC_PTS4:
    CMP  AL, 3
    JNE  CBC_PTS5
    ADD  score, 30   ; cyan bricks (harder)
    JMP  CBC_ADD_PTS
CBC_PTS5:
    ADD  score, 40   ; magenta bricks (hardest)

CBC_ADD_PTS:
    NEG  balldy  ; reverse the direction

    ; Spawn power-up occasionally
    CALL SPAWN_POWER_UP

    MOV  AL, 1
    JMP  CBC_DONE

CBC_NEXT:
    INC  BX
    JMP  CBC_LOOP

CBC_DONE:
    POP  DX
    POP  CX
    POP  BX
    RET
CHECK_BRICK_COLLISION ENDP

;========================================================================
; PAUSE SCREEN
;========================================================================
SHOW_PAUSE_SCREEN PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    MOV  CH, 9
    MOV  CL, 24
    MOV  DH, 15
    MOV  DL, 55
    MOV  BL, 0Fh
    CALL CALL_BOX

    MOV  DH, 10
    MOV  DL, 25
    MOV  CX, 31
    MOV  AL, ' '
    MOV  BL, 00h
    CALL DRAW_HLINE
    
    MOV  DH, 11
    MOV  DL, 25
    MOV  CX, 31
    MOV  AL, ' '
    MOV  BL, 00h
    CALL DRAW_HLINE
    
    MOV  DH, 12
    MOV  DL, 25
    MOV  CX, 31
    MOV  AL, ' '
    MOV  BL, 00h
    CALL DRAW_HLINE
    
    MOV  DH, 13
    MOV  DL, 25
    MOV  CX, 31
    MOV  AL, ' '
    MOV  BL, 00h
    CALL DRAW_HLINE
    
    MOV  DH, 14
    MOV  DL, 25
    MOV  CX, 31
    MOV  AL, ' '
    MOV  BL, 00h
    CALL DRAW_HLINE

    MOV  CH, 9
    MOV  CL, 24
    MOV  DH, 15
    MOV  DL, 55
    MOV  BL, 0Fh
    CALL CALL_BOX

    LEA  SI, pauseTitle
    MOV  DH, 11
    MOV  DL, 34
    MOV  BL, 0Eh
    CALL PRINT_STRING

    LEA  SI, pauseHint
    MOV  DH, 13
    MOV  DL, 28
    MOV  BL, 0Fh
    CALL PRINT_STRING

SPS_WAIT:
    MOV  AH, 00h
    INT  16h
    
    CMP  AL, 'p'
    JNE  SPS_NOT_LOWER_P
    JMP  SPS_RESUME
SPS_NOT_LOWER_P:
    CMP  AL, 'P'
    JNE  SPS_NOT_UPPER_P
    JMP  SPS_RESUME
SPS_NOT_UPPER_P:
    CMP  AL, 1Bh
    JE   SPS_QUIT
    JMP  SPS_WAIT

SPS_RESUME:
    POP  SI
    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET

SPS_QUIT:
    POP  SI
    POP  DX
    POP  CX
    POP  BX
    POP  AX
    MOV  AL, 1
    RET
SHOW_PAUSE_SCREEN ENDP

;========================================================================
; PG_HANDLE_INPUT
;========================================================================
PG_HANDLE_INPUT PROC
    PUSH BX
    PUSH CX
    PUSH DX

    MOV  AH, 01h
    INT  16h
    JZ   PG_NO_KEY

    MOV  AH, 00h
    INT  16h

    CMP  AL, 1Bh
    JNE  PG_CHK_SPACE
    MOV  AL, 2
    JMP  PG_DONE

PG_CHK_SPACE:
    CMP  AL, ' '
    JNE  PG_CHK_P
    MOV  ballLaunched, 1
    JMP  PG_NO_KEY

PG_CHK_P:
    CMP  AL, 'p'
    JE   PG_DO_PAUSE
    CMP  AL, 'P'
    JE   PG_DO_PAUSE
    JMP  PG_CHK_LEFT

PG_DO_PAUSE:
    CALL SHOW_PAUSE_SCREEN
    CMP  AL, 1
    JNE  PG_RESUME
    MOV  AL, 2
    JMP  PG_DONE

PG_RESUME:
    CALL DRAW_GAME_SCREEN
    CALL DRAW_PADDLE
    CALL DRAW_BALL
    MOV  prevScore, 0FFFFh
    MOV  prevLives, 0FFh
    CALL UPDATE_HUD
    MOV  leftPressed, 0
    MOV  rightPressed, 0
    JMP  PG_NO_KEY

PG_CHK_LEFT:
    CMP  AH, 4Bh
    JNE  PG_CHK_RIGHT
    MOV  leftPressed, 1
    MOV  rightPressed, 0
    JMP  PG_NO_KEY

PG_CHK_RIGHT:
    CMP  AH, 4Dh
    JNE  PG_NO_KEY
    MOV  rightPressed, 1
    MOV  leftPressed, 0
    JMP  PG_NO_KEY

PG_NO_KEY:
    CMP  leftPressed, 1
    JNE  PG_TRY_RIGHT

    CMP  paddleX, 2
    JBE  PG_LEFT_BOUND
    CALL ERASE_PADDLE
    DEC  paddleX
    JMP  PG_AFTER_MOVE
PG_LEFT_BOUND:
    MOV  paddleX, 1
    JMP  PG_AFTER_MOVE

PG_TRY_RIGHT:
    CMP  rightPressed, 1
    JNE  PG_NO_MOVE

    MOV  AL, paddleX
    ADD  AL, paddleWidth
    CMP  AL, 78
    JAE  PG_NO_MOVE
    CALL ERASE_PADDLE
    INC  paddleX

PG_AFTER_MOVE:
    CMP  ballLaunched, 0
    JNE  PG_REDRAW_PADDLE
    CALL ERASE_BALL
    MOV  AL, paddleX
    ADD  AL, (PADDLE_WIDTH / 2) and 0FFh
    MOV  ballX, AL
    CALL DRAW_BALL

PG_REDRAW_PADDLE:
    CALL DRAW_PADDLE
    MOV  leftPressed, 0
    MOV  rightPressed, 0

PG_NO_MOVE:
    XOR  AL, AL

PG_DONE:
    POP  DX
    POP  CX
    POP  BX
    RET
PG_HANDLE_INPUT ENDP

;========================================================================
; PG_MOVE_BALL
;========================================================================
PG_MOVE_BALL PROC
    PUSH BX
    PUSH CX
    PUSH DX

    CMP  ballLaunched, 0
    JNE  PGMB_CHECK_THROTTLE
    XOR  AL, AL
    JMP  PGMB_DONE

PGMB_CHECK_THROTTLE:
    INC  ballCounter
    MOV  AL, ballCounter
    CMP  AL, ball_speed
    JAE  PGMB_DO_MOVE
    XOR  AL, AL
    JMP  PGMB_DONE

PGMB_DO_MOVE:
    MOV  ballCounter, 0
    CALL ERASE_BALL

    MOV  AL, ballX
    ADD  AL, ballDX
    MOV  ballX, AL

    MOV  AL, ballY
    ADD  AL, balldy
    MOV  ballY, AL

    CMP  ballX, 1
    JA   PGMB_CHK_R_WALL
    MOV  ballX, 1
    NEG  ballDX
    JMP  PGMB_CHK_TOP

PGMB_CHK_R_WALL:
    CMP  ballX, 78
    JB   PGMB_CHK_TOP
    MOV  ballX, 78
    NEG  ballDX

PGMB_CHK_TOP:
    CMP  ballY, 3
    JA   PGMB_CHK_PADDLE
    MOV  ballY, 3
    NEG  balldy
    JMP  PGMB_CHK_BRICK

PGMB_CHK_PADDLE:
    CMP  ballY, PADDLE_ROW
    JE   PGMB_ON_PADDLE_ROW
    JMP  PGMB_CHK_FALL

PGMB_ON_PADDLE_ROW:
    MOV  AL, ballX
    CMP  AL, paddleX
    JAE  PGMB_NOT_LEFT_OF_PADDLE
    JMP  PGMB_CHK_FALL
PGMB_NOT_LEFT_OF_PADDLE:
    MOV  AH, paddleX
    ADD  AH, paddleWidth
    dec  ah
    CMP  AL, AH
    JA   PGMB_CHK_FALL

    MOV  balldy, 0FFh
    MOV  ballY, PADDLE_ROW - 1

    MOV  AL, ballX
    SUB  AL, paddleX
    CMP  AL, 4
    JA   PGMB_PAD_MID
    MOV  ballDX, 0FFh
    JMP  PGMB_CHK_BRICK
PGMB_PAD_MID:
    CMP  AL, 8
    JA   PGMB_PAD_RIGHT
    JMP  PGMB_CHK_BRICK
PGMB_PAD_RIGHT:
    MOV  ballDX, 1
    JMP  PGMB_CHK_BRICK

PGMB_CHK_FALL:
    CMP  ballY, PADDLE_ROW + 1
    JB   PGMB_CHK_BRICK

    DEC  lives
    CALL UPDATE_HUD

    CMP  lives, 0
    JNE  PGMB_RESET_BALL
    MOV  AL, 1
    JMP  PGMB_DONE

PGMB_RESET_BALL:
    CALL RESET_BALL
    CALL DRAW_PADDLE
    CALL DRAW_BALL
    XOR  AL, AL
    JMP  PGMB_DONE

PGMB_CHK_BRICK:
    CALL CHECK_BRICK_COLLISION
    CALL COUNT_ALIVE
    CMP  AX, 0
    JNE  PGMB_DRAW_BALL
    MOV  AL, 2
    JMP  PGMB_DONE

PGMB_DRAW_BALL:
    CALL DRAW_BALL
    XOR  AL, AL

PGMB_DONE:
    POP  DX
    POP  CX
    POP  BX
    RET
PG_MOVE_BALL ENDP

;========================================================================
; NEXT_LEVEL - advance to next level
; Returns AL=1 if game completed, AL=0 otherwise
;========================================================================
NEXT_LEVEL PROC
    PUSH AX
    PUSH BX
    PUSH CX
    
    MOV  AL, currentLevel
    CMP  AL, 3
    JE   NL_WIN
    
    INC  currentLevel
    
    ; Reset power-ups
    MOV  powerUpActive, 0
    MOV  powerUpFalling, 0
    mov paddleWidth, 12          ; Reset paddle width for new level
    
    ; Initialize new level bricks
    CALL INIT_BRICKS_FOR_LEVEL
    
    ; Reset ball position
    MOV  paddleX, 34
    CALL RESET_BALL
    MOV  ballLaunched, 0
    
    ; Redraw screen
    CALL DRAW_GAME_SCREEN
    CALL DRAW_PADDLE
    CALL DRAW_BALL
    
    XOR  AL, AL
    JMP  NL_DONE
    
NL_WIN:
    MOV  AL, 1
    
NL_DONE:
    POP  CX
    POP  BX
    POP  AX
    RET
NEXT_LEVEL ENDP

;========================================================================
; SHOW_GAME_OVER
; Returns AL=1 if restart, AL=0 for menu
;========================================================================
SHOW_GAME_OVER PROC
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    CALL UPDATE_HIGH_SCORES
    ; CALL SAVE_HIGH_SCORES
    CALL CLEAR_SCREEN

    MOV  CH, 1
    MOV  CL, 2
    MOV  DH, 23
    MOV  DL, 77
    MOV  BL, 0Ch
    CALL CALL_BOX

    LEA  SI, goTitle
    MOV  DH, 7
    MOV  DL, 35
    MOV  BL, 0Ch
    CALL PRINT_STRING

    MOV  DH, 8
    MOV  DL, 35
    MOV  CX, 9
    MOV  AL, '='
    MOV  BL, 0Ch
    CALL DRAW_HLINE

    LEA  SI, goNameMsg
    MOV  DH, 11
    MOV  DL, 30
    MOV  BL, 0Fh
    CALL PRINT_STRING

    LEA  SI, playerName
    MOV  DH, 11
    MOV  DL, 38
    MOV  BL, 0Eh
    CALL PRINT_STRING

    LEA  SI, goScoreMsg
    MOV  DH, 13
    MOV  DL, 30
    MOV  BL, 0Fh
    CALL PRINT_STRING

    CALL SCORE_TO_STR
    LEA  SI, scoreStr
    MOV  DH, 13
    MOV  DL, 43
    MOV  BL, 0Eh
    CALL PRINT_STRING

    LEA  SI, goPrompt
    MOV  DH, 17
    MOV  DL, 20
    MOV  BL, 07h
    CALL PRINT_STRING

GO_WAIT:
    MOV  AH, 00h
    INT  16h
    CMP  AL, 'r'
    JE   GO_RESTART
    CMP  AL, 'R'
    JE   GO_RESTART
    CMP  AL, 'm'
    JE   GO_MENU
    CMP  AL, 'M'
    JE   GO_MENU
    JMP  GO_WAIT

GO_RESTART:
    MOV  AL, 1
    JMP  GO_DONE

GO_MENU:
    MOV  AL, 0

GO_DONE:
    POP  SI
    POP  DX
    POP  CX
    POP  BX
    RET
SHOW_GAME_OVER ENDP

;========================================================================
; SHOW_WIN_SCREEN
;========================================================================
SHOW_WIN_SCREEN PROC
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    CALL UPDATE_HIGH_SCORES
    ; CALL SAVE_HIGH_SCORES
    CALL CLEAR_SCREEN

    MOV  CH, 1
    MOV  CL, 2
    MOV  DH, 23
    MOV  DL, 77
    MOV  BL, 0Ah
    CALL CALL_BOX

    LEA  SI, winTitle
    MOV  DH, 7
    MOV  DL, 35
    MOV  BL, 0Ah
    CALL PRINT_STRING

    MOV  DH, 8
    MOV  DL, 35
    MOV  CX, 8
    MOV  AL, '='
    MOV  BL, 0Ah
    CALL DRAW_HLINE

    LEA  SI, winMsg
    MOV  DH, 11
    MOV  DL, 18
    MOV  BL, 0Fh
    CALL PRINT_STRING

    LEA  SI, winScoreMsg
    MOV  DH, 13
    MOV  DL, 30
    MOV  BL, 0Fh
    CALL PRINT_STRING

    CALL SCORE_TO_STR
    LEA  SI, scoreStr
    MOV  DH, 13
    MOV  DL, 43
    MOV  BL, 0Eh
    CALL PRINT_STRING

    LEA  SI, winPrompt
    MOV  DH, 17
    MOV  DL, 30
    MOV  BL, 07h
    CALL PRINT_STRING

WS_WAIT:
    MOV  AH, 00h
    INT  16h
    CMP  AL, 'm'
    JE   WS_DONE
    CMP  AL, 'M'
    JE   WS_DONE
    JMP  WS_WAIT

WS_DONE:
    POP  SI
    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
SHOW_WIN_SCREEN ENDP

;========================================================================
; SHOW_LEVEL_COMPLETE
;========================================================================
SHOW_LEVEL_COMPLETE PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    CALL CLEAR_SCREEN

    MOV  CH, 1
    MOV  CL, 2
    MOV  DH, 23
    MOV  DL, 77
    MOV  BL, 0Ah
    CALL CALL_BOX

    LEA  SI, lcTitle
    MOV  DH, 8
    MOV  DL, 32
    MOV  BL, 0Ah
    CALL PRINT_STRING

    MOV  DH, 9
    MOV  DL, 32
    MOV  CX, 15
    MOV  AL, '='
    MOV  BL, 0Ah
    CALL DRAW_HLINE

    LEA  SI, lcMsg
    MOV  DH, 12
    MOV  DL, 22
    MOV  BL, 0Fh
    CALL PRINT_STRING

    LEA  SI, lcNextMsg
    MOV  DH, 16
    MOV  DL, 18
    MOV  BL, 07h
    CALL PRINT_STRING

LC_WAIT:
    MOV  AH, 00h
    INT  16h
    CMP  AL, 0
    JE   LC_WAIT

    POP  SI
    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
SHOW_LEVEL_COMPLETE ENDP

;========================================================================
; PLAY_GAME - main game procedure
;========================================================================
PLAY_GAME PROC
    CALL INIT_GAME
    MOV  leftPressed, 0
    MOV  rightPressed, 0
    CALL DRAW_GAME_SCREEN
    CALL DRAW_PADDLE
    CALL DRAW_BALL

PG_FRAME:
    CALL PG_HANDLE_INPUT
    CMP  AL, 2
    JE   PG_EXIT
    CMP  AL, 1
    JE   PG_EXIT

    CALL UPDATE_POWER_UPS
    CALL PG_MOVE_BALL
    CMP  AL, 1
    JE   PG_GAME_OVER
    CMP  AL, 2
    JE   PG_LEVEL_COMPLETE

    CALL UPDATE_HUD
    CALL FRAME_DELAY
    JMP  PG_FRAME

PG_LEVEL_COMPLETE:
    CALL SHOW_LEVEL_COMPLETE
    CALL NEXT_LEVEL
    CMP  AL, 1
    JE   PG_WIN
    JMP  PG_FRAME

PG_WIN:
    CALL SHOW_WIN_SCREEN
    JMP  PG_EXIT

PG_GAME_OVER:
    CALL SHOW_GAME_OVER
    CMP  AL, 1
    JNE  PG_EXIT
    CALL INIT_GAME
    CALL DRAW_GAME_SCREEN
    CALL DRAW_PADDLE
    CALL DRAW_BALL
    JMP  PG_FRAME

PG_EXIT:
    RET
PLAY_GAME ENDP

;========================================================================
; HOME SCREEN
;========================================================================
SHOW_HOME_SCREEN PROC
    CALL CLEAR_SCREEN

    MOV  CH, 1
    MOV  CL, 2
    MOV  DH, 23
    MOV  DL, 77
    MOV  BL, 0Eh
    CALL CALL_BOX

    MOV  CH, 3
    MOV  CL, 6
    MOV  DH, 21
    MOV  DL, 73
    MOV  BL, 0Bh
    CALL CALL_BOX

    LEA  SI, homeTitle1
    MOV  DH, 5
    MOV  DL, 25
    MOV  BL, 0Eh
    CALL PRINT_STRING

    LEA  SI, homeTitle2
    MOV  DH, 6
    MOV  DL, 25
    MOV  BL, 0Eh
    CALL PRINT_STRING

    LEA  SI, homeTitle3
    MOV  DH, 7
    MOV  DL, 25
    MOV  BL, 0Eh
    CALL PRINT_STRING

    LEA  SI, homeTitle4
    MOV  DH, 8
    MOV  DL, 25
    MOV  BL, 0Eh
    CALL PRINT_STRING

    LEA  SI, homeTitle5
    MOV  DH, 9
    MOV  DL, 25
    MOV  BL, 0Eh
    CALL PRINT_STRING

    LEA  SI, homeWord1
    MOV  DH, 11
    MOV  DL, 33
    MOV  BL, 0Ch
    CALL PRINT_STRING

    LEA  SI, homeWord2
    MOV  DH, 11
    MOV  DL, 40
    MOV  BL, 0Ch
    CALL PRINT_STRING

    LEA  SI, homeSub
    MOV  DH, 13
    MOV  DL, 23
    MOV  BL, 0Fh
    CALL PRINT_STRING

    MOV  DH, 16
    MOV  DL, 15
    MOV  CX, 50
    MOV  AL, 0DBh
    MOV  BL, 4Eh
    CALL DRAW_HLINE

    MOV  DH, 17
    MOV  DL, 15
    MOV  CX, 50
    MOV  AL, 0DBh
    MOV  BL, 2Eh
    CALL DRAW_HLINE

    LEA  SI, homePress
    MOV  DH, 19
    MOV  DL, 26
    MOV  BL, 0Fh
    CALL PRINT_STRING

    LEA  SI, homeFooter
    MOV  DH, 22
    MOV  DL, 25
    MOV  BL, 07h
    CALL PRINT_STRING

    MOV  AH, 00h
    INT  16h
    RET
SHOW_HOME_SCREEN ENDP

;========================================================================
; NAME INPUT SCREEN
;========================================================================
SHOW_NAME_INPUT PROC
    CALL CLEAR_SCREEN

    MOV  CH, 1
    MOV  CL, 2
    MOV  DH, 23
    MOV  DL, 77
    MOV  BL, 0Eh
    CALL CALL_BOX

    LEA  SI, nameTitle
    MOV  DH, 4
    MOV  DL, 30
    MOV  BL, 0Eh
    CALL PRINT_STRING

    MOV  DH, 5
    MOV  DL, 30
    MOV  CX, 19
    MOV  AL, '='
    MOV  BL, 0Eh
    CALL DRAW_HLINE

    MOV  DH, 7
    MOV  DL, 15
    MOV  CX, 50
    MOV  AL, 0DBh
    MOV  BL, 4Eh
    CALL DRAW_HLINE

    LEA  SI, namePrompt
    MOV  DH, 10
    MOV  DL, 22
    MOV  BL, 0Fh
    CALL PRINT_STRING

    MOV  CH, 11
    MOV  CL, 22
    MOV  DH, 13
    MOV  DL, 56
    MOV  BL, 0Bh
    CALL CALL_BOX

    LEA  SI, nameHint
    MOV  DH, 15
    MOV  DL, 19
    MOV  BL, 07h
    CALL PRINT_STRING

    MOV  DH, 20
    MOV  DL, 15
    MOV  CX, 50
    MOV  AL, 0DBh
    MOV  BL, 2Eh
    CALL DRAW_HLINE

    MOV  byte ptr nameLen, 0

    MOV  DH, 12
    MOV  DL, 24
    CALL SET_CURSOR

NI_LOOP:
    MOV  AH, 00h
    INT  16h

    CMP  AL, 0Dh
    JNE  NI_CHK_BS
    JMP  NI_ENTER
NI_CHK_BS:
    CMP  AL, 08h
    JNE  NI_CHK_ESC
    JMP  NI_BACKSPACE
NI_CHK_ESC:
    CMP  AL, 1Bh
    JE   NI_LOOP
    CMP  AL, 32
    JB   NI_LOOP
    CMP  AL, 126
    JA   NI_LOOP

    MOV  BH, 0
    MOV  BL, nameLen
    CMP  BL, nameMaxLen
    JAE  NI_LOOP

    LEA  SI, playerName
    ADD  SI, BX
    MOV  [SI], AL

    PUSH AX
    MOV  DH, 12
    MOV  DL, 24
    ADD  DL, BL
    CALL SET_CURSOR
    MOV  AH, 09h
    MOV  BH, 0
    MOV  BL, 0Eh
    MOV  CX, 1
    INT  10h
    POP  AX

    INC  byte ptr nameLen

    MOV  BH, 0
    MOV  BL, nameLen
    MOV  DH, 12
    MOV  DL, 24
    ADD  DL, BL
    CALL SET_CURSOR
    JMP  NI_LOOP

NI_BACKSPACE:
    CMP  byte ptr nameLen, 0
    JE   NI_LOOP
    DEC  byte ptr nameLen
    MOV  BH, 0
    MOV  BL, nameLen
    LEA  SI, playerName
    ADD  SI, BX
    MOV  byte ptr [SI], 0
    MOV  DH, 12
    MOV  DL, 24
    ADD  DL, BL
    CALL SET_CURSOR
    MOV  AH, 09h
    MOV  AL, ' '
    MOV  BH, 0
    MOV  BL, 0Fh
    MOV  CX, 1
    INT  10h
    MOV  DH, 12
    MOV  DL, 24
    ADD  DL, BYTE PTR nameLen
    CALL SET_CURSOR
    JMP  NI_LOOP

NI_ENTER:
    CMP  byte ptr nameLen, 0
    JNE  NI_NAME_OK
    JMP  NI_LOOP
NI_NAME_OK:
    MOV  BH, 0
    MOV  BL, nameLen
    LEA  SI, playerName
    ADD  SI, BX
    MOV  byte ptr [SI], 0
    RET
SHOW_NAME_INPUT ENDP

;========================================================================
; MAIN MENU SCREEN
; Returns AL = selected option (0..3)
;========================================================================
SHOW_MAIN_MENU PROC
    MOV  byte ptr selected, 0

MM_REDRAW:
    CALL CLEAR_SCREEN

    MOV  CH, 1
    MOV  CL, 2
    MOV  DH, 23
    MOV  DL, 77
    MOV  BL, 0Eh
    CALL CALL_BOX

    MOV  CH, 3
    MOV  CL, 6
    MOV  DH, 21
    MOV  DL, 73
    MOV  BL, 0Bh
    CALL CALL_BOX

    LEA  SI, menuTitle
    MOV  DH, 5
    MOV  DL, 35
    MOV  BL, 0Eh
    CALL PRINT_STRING

    MOV  DH, 6
    MOV  DL, 35
    MOV  CX, 9
    MOV  AL, '='
    MOV  BL, 0Eh
    CALL DRAW_HLINE

    LEA  SI, welcomeMsg
    MOV  DH, 8
    MOV  DL, 25
    MOV  BL, 0Fh
    CALL PRINT_STRING

    LEA  SI, playerName
    MOV  DH, 8
    MOV  DL, 34
    MOV  BL, 0Eh
    CALL PRINT_STRING

    MOV  DH, 10
    MOV  DL, 15
    MOV  CX, 50
    MOV  AL, 0DBh
    MOV  BL, 4Eh
    CALL DRAW_HLINE

    LEA  SI, menuOpt1
    MOV  DH, 13
    MOV  DL, 32
    MOV  BL, 0Fh
    CMP  byte ptr selected, 0
    JNE  MM_P1
    MOV  BL, 30h
MM_P1:
    CALL PRINT_STRING

    LEA  SI, menuOpt2
    MOV  DH, 15
    MOV  DL, 32
    MOV  BL, 0Fh
    CMP  byte ptr selected, 1
    JNE  MM_P2
    MOV  BL, 30h
MM_P2:
    CALL PRINT_STRING

    LEA  SI, menuOpt3
    MOV  DH, 17
    MOV  DL, 32
    MOV  BL, 0Fh
    CMP  byte ptr selected, 2
    JNE  MM_P3
    MOV  BL, 30h
MM_P3:
    CALL PRINT_STRING

    LEA  SI, menuOpt4
    MOV  DH, 19
    MOV  DL, 32
    MOV  BL, 0Fh
    CMP  byte ptr selected, 3
    JNE  MM_P4
    MOV  BL, 30h
MM_P4:
    CALL PRINT_STRING

    LEA  SI, menuHint
    MOV  DH, 22
    MOV  DL, 22
    MOV  BL, 07h
    CALL PRINT_STRING

MM_KEY:
    MOV  AH, 00h
    INT  16h

    CMP  AL, 0Dh
    JE   MM_SELECT
    CMP  AH, 48h
    JE   MM_UP
    CMP  AH, 50h
    JE   MM_DOWN
    CMP  AL, 1Bh
    JE   MM_ESC
    JMP  MM_KEY

MM_UP:
    CMP  byte ptr selected, 0
    JE   MM_KEY
    DEC  byte ptr selected
    JMP  MM_REDRAW

MM_DOWN:
    CMP  byte ptr selected, 3
    JE   MM_KEY
    INC  byte ptr selected
    JMP  MM_REDRAW

MM_ESC:
    MOV  AL, 3
    RET

MM_SELECT:
    MOV  AL, byte ptr selected
    RET
SHOW_MAIN_MENU ENDP

;========================================================================
; INSTRUCTIONS SCREEN
;========================================================================
SHOW_INSTRUCTIONS PROC
    CALL CLEAR_SCREEN

    MOV  CH, 1
    MOV  CL, 2
    MOV  DH, 23
    MOV  DL, 77
    MOV  BL, 0Eh
    CALL CALL_BOX

    LEA  SI, insTitle
    MOV  DH, 2
    MOV  DL, 34
    MOV  BL, 0Eh
    CALL PRINT_STRING

    MOV  DH, 3
    MOV  DL, 34
    MOV  CX, 11
    MOV  AL, '='
    MOV  BL, 0Eh
    CALL DRAW_HLINE

    LEA  SI, insLine1
    MOV  DH, 5
    MOV  DL, 6
    MOV  BL, 0Ch
    CALL PRINT_STRING

    LEA  SI, insLine2
    MOV  DH, 6
    MOV  DL, 6
    MOV  BL, 0Fh
    CALL PRINT_STRING

    LEA  SI, insLine3
    MOV  DH, 7
    MOV  DL, 6
    MOV  BL, 0Fh
    CALL PRINT_STRING

    LEA  SI, insLine4
    MOV  DH, 8
    MOV  DL, 6
    MOV  BL, 0Fh
    CALL PRINT_STRING

    LEA  SI, insLine5
    MOV  DH, 9
    MOV  DL, 6
    MOV  BL, 0Fh
    CALL PRINT_STRING

    LEA  SI, insLine6
    MOV  DH, 10
    MOV  DL, 6
    MOV  BL, 0Fh
    CALL PRINT_STRING

    LEA  SI, insLine7
    MOV  DH, 12
    MOV  DL, 6
    MOV  BL, 0Ch
    CALL PRINT_STRING

    LEA  SI, insLine8
    MOV  DH, 13
    MOV  DL, 6
    MOV  BL, 0Fh
    CALL PRINT_STRING

    LEA  SI, insLine9
    MOV  DH, 14
    MOV  DL, 6
    MOV  BL, 0Fh
    CALL PRINT_STRING

    LEA  SI, insLine10
    MOV  DH, 16
    MOV  DL, 6
    MOV  BL, 0Ch
    CALL PRINT_STRING

    LEA  SI, insLine11
    MOV  DH, 17
    MOV  DL, 6
    MOV  BL, 0Eh
    CALL PRINT_STRING

    LEA  SI, insLine12
    MOV  DH, 18
    MOV  DL, 6
    MOV  BL, 0Eh
    CALL PRINT_STRING

    LEA  SI, insLine13
    MOV  DH, 19
    MOV  DL, 6
    MOV  BL, 0Eh
    CALL PRINT_STRING

    LEA  SI, insBack
    MOV  DH, 22
    MOV  DL, 24
    MOV  BL, 07h
    CALL PRINT_STRING

INS_WAIT:
    MOV  AH, 00h
    INT  16h
    CMP  AL, 1Bh
    JE   INS_DONE
    JMP  INS_WAIT
INS_DONE:
    RET
SHOW_INSTRUCTIONS ENDP

;========================================================================
; HIGH SCORE SCREEN
;========================================================================
SHOW_HIGHSCORE PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    CALL CLEAR_SCREEN

    ; Draw border
    MOV  CH, 1
    MOV  CL, 2
    MOV  DH, 23
    MOV  DL, 77
    MOV  BL, 0Eh
    CALL CALL_BOX

    ; Title
    LEA  SI, hsTitle
    MOV  DH, 3
    MOV  DL, 34
    MOV  BL, 0Eh
    CALL PRINT_STRING

    MOV  DH, 4
    MOV  DL, 34
    MOV  CX, 11
    MOV  AL, '='
    MOV  BL, 0Eh
    CALL DRAW_HLINE

    ; Header
    LEA  SI, hsHeader
    MOV  DH, 8
    MOV  DL, 22
    MOV  BL, 0Ch
    CALL PRINT_STRING

    LEA  SI, hsLine
    MOV  DH, 9
    MOV  DL, 22
    MOV  BL, 0Bh
    CALL PRINT_STRING

    ; ========== ENTRY 1 (Row 11) ==========
    MOV  SI, OFFSET highScores
    MOV  DH, 11
    
    ; Display rank
    MOV  DL, 22
    CALL SET_CURSOR
    MOV  AL, '1'
    MOV  BL, 0Fh
    CALL PUT_CHAR_AT
    
    ; Display name
    MOV  DL, 24
    CALL SET_CURSOR
    MOV  CX, 10
    PUSH SI
HS_NAME1:
    MOV  AL, [SI]
    CMP  AL, 0
    JE   HS_NAME1_DONE
    MOV  BL, 0Fh
    CALL PUT_CHAR_AT
    INC  SI
    INC  DL
    CALL SET_CURSOR
    LOOP HS_NAME1
HS_NAME1_DONE:
    POP  SI
    
    ; Display score - position at column 42
    MOV  DL, 42
    CALL SET_CURSOR
    MOV  AX, [SI+10]
    CALL DISPLAY_SCORE_VALUE

    ; ========== ENTRY 2 (Row 12) ==========
    ADD  SI, 16
    MOV  DH, 12
    
    MOV  DL, 22
    CALL SET_CURSOR
    MOV  AL, '2'
    MOV  BL, 0Fh
    CALL PUT_CHAR_AT
    
    MOV  DL, 24
    CALL SET_CURSOR
    MOV  CX, 10
    PUSH SI
HS_NAME2:
    MOV  AL, [SI]
    CMP  AL, 0
    JE   HS_NAME2_DONE
    MOV  BL, 0Fh
    CALL PUT_CHAR_AT
    INC  SI
    INC  DL
    CALL SET_CURSOR
    LOOP HS_NAME2
HS_NAME2_DONE:
    POP  SI
    
    MOV  DL, 42
    CALL SET_CURSOR
    MOV  AX, [SI+10]
    CALL DISPLAY_SCORE_VALUE

    ; ========== ENTRY 3 (Row 13) ==========
    ADD  SI, 16
    MOV  DH, 13
    
    MOV  DL, 22
    CALL SET_CURSOR
    MOV  AL, '3'
    MOV  BL, 0Fh
    CALL PUT_CHAR_AT
    
    MOV  DL, 24
    CALL SET_CURSOR
    MOV  CX, 10
    PUSH SI
HS_NAME3:
    MOV  AL, [SI]
    CMP  AL, 0
    JE   HS_NAME3_DONE
    MOV  BL, 0Fh
    CALL PUT_CHAR_AT
    INC  SI
    INC  DL
    CALL SET_CURSOR
    LOOP HS_NAME3
HS_NAME3_DONE:
    POP  SI
    
    MOV  DL, 42
    CALL SET_CURSOR
    MOV  AX, [SI+10]
    CALL DISPLAY_SCORE_VALUE

    ; ========== ENTRY 4 (Row 14) ==========
    ADD  SI, 16
    MOV  DH, 14
    
    MOV  DL, 22
    CALL SET_CURSOR
    MOV  AL, '4'
    MOV  BL, 0Fh
    CALL PUT_CHAR_AT
    
    MOV  DL, 24
    CALL SET_CURSOR
    MOV  CX, 10
    PUSH SI
HS_NAME4:
    MOV  AL, [SI]
    CMP  AL, 0
    JE   HS_NAME4_DONE
    MOV  BL, 0Fh
    CALL PUT_CHAR_AT
    INC  SI
    INC  DL
    CALL SET_CURSOR
    LOOP HS_NAME4
HS_NAME4_DONE:
    POP  SI
    
    MOV  DL, 42
    CALL SET_CURSOR
    MOV  AX, [SI+10]
    CALL DISPLAY_SCORE_VALUE

    ; ========== ENTRY 5 (Row 15) ==========
    ADD  SI, 16
    MOV  DH, 15
    
    MOV  DL, 22
    CALL SET_CURSOR
    MOV  AL, '5'
    MOV  BL, 0Fh
    CALL PUT_CHAR_AT
    
    MOV  DL, 24
    CALL SET_CURSOR
    MOV  CX, 10
    PUSH SI
HS_NAME5:
    MOV  AL, [SI]
    CMP  AL, 0
    JE   HS_NAME5_DONE
    MOV  BL, 0Fh
    CALL PUT_CHAR_AT
    INC  SI
    INC  DL
    CALL SET_CURSOR
    LOOP HS_NAME5
HS_NAME5_DONE:
    POP  SI
    
    MOV  DL, 42
    CALL SET_CURSOR
    MOV  AX, [SI+10]
    CALL DISPLAY_SCORE_VALUE

    ; Footer
    MOV  DH, 18
    MOV  DL, 15
    MOV  CX, 50
    MOV  AL, 0DBh
    MOV  BL, 2Eh
    CALL DRAW_HLINE

    LEA  SI, hsBack
    MOV  DH, 22
    MOV  DL, 24
    MOV  BL, 07h
    CALL PRINT_STRING

HS_WAIT:
    MOV  AH, 00h
    INT  16h
    CMP  AL, 1Bh
    JNE  HS_WAIT

    POP  DI
    POP  SI
    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
SHOW_HIGHSCORE ENDP

;------------------------------------------------------------------------
; DISPLAY_SCORE_VALUE - Display AX as decimal at current cursor position
;------------------------------------------------------------------------
DISPLAY_SCORE_VALUE PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    
    MOV  BX, 10
    MOV  CX, 0
    CMP  AX, 0
    JNE  DSV_CONVERT
    
    ; Display zero
    MOV  AL, '0'
    MOV  BL, 0Eh
    CALL PUT_CHAR_AT
    JMP  DSV_DONE
    
DSV_CONVERT:
    ; Push all digits onto stack
DSV_PUSH:
    MOV  DX, 0
    DIV  BX
    PUSH DX
    INC  CX
    CMP  AX, 0
    JNE  DSV_PUSH
    
    ; Pop and print digits (this preserves cursor position)
    MOV  DL, 42  ; Reset to start column for scores
DSV_PRINT:
    POP  DX
    ADD  DL, '0'
    MOV  AL, DL
    MOV  BL, 0Eh
    CALL PUT_CHAR_AT
    INC  DL       ; Move to next column
    LOOP DSV_PRINT
    
DSV_DONE:
    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
DISPLAY_SCORE_VALUE ENDP

END MAIN