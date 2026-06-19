;========================================================================
; BRICK BREAKER - Iteration 2 (FULLY PLAYABLE LEVEL 1) - FIXED VERSION
; MASM 8086 Assembly - Runs on DOSBox 0.74-3
;
; Page Flow:
;   Home Screen -> [any key] -> Name Input -> [Enter] -> Main Menu
;   Main Menu:
;     1. Start Game    -> PLAY_GAME (Level 1 fully playable)
;     2. Instructions  -> Instructions Screen
;     3. High Scores   -> High Score Screen
;     4. Exit          -> DOS
;
; Game Loop (per frame):
;   1. Read keyboard (non-blocking)
;   2. Update paddle
;   3. Update ball
;   4. Check collisions (walls, paddle, bricks)
;   5. Update score/lives
;   6. Redraw changed cells only
;   7. Delay
;
; Assemble: TASM brick2.asm
; Link:     TLINK brick2.obj
;========================================================================

.MODEL SMALL
.STACK 200h

;========================================================================
; DATA SEGMENT
;========================================================================
.DATA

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
homeFooter   DB 'Assembly Project - Iteration 2', 0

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
insLine5     DB '  ESC         - Pause / Quit', 0
insLine6     DB 'OBJECTIVE:', 0
insLine7     DB '  Break all the bricks using the ball.', 0
insLine8     DB '  Do not let the ball fall below paddle.', 0
insLine9     DB '  Clear all bricks to advance to next level.', 0
insLine10    DB 'BONUSES:', 0
insLine11    DB '  GOLD brick  = +50 points', 0
insLine12    DB '  RED  brick  = Extra life', 0
insLine13    DB '  CYAN brick  = Multi-ball power-up', 0
insBack      DB 'Press ESC to return to Main Menu', 0

;-------------------- HIGH SCORE SCREEN ---------------------------------
hsTitle      DB 'HIGH SCORES', 0
hsHeader     DB 'RANK   PLAYER NAME           SCORE', 0
hsLine       DB '----------------------------------', 0
hs1          DB ' 1     ALICE                 9500', 0
hs2          DB ' 2     BOB                   8200', 0
hs3          DB ' 3     CHARLIE               7100', 0
hs4          DB ' 4     DIANA                 6400', 0
hs5          DB ' 5     EVE                   5050', 0
hsBack       DB 'Press ESC to return to Main Menu', 0

;-------------------- HUD LABELS ----------------------------------------
gScoreLbl    DB 'SCORE:', 0
gLivesLbl    DB 'LIVES:', 0
gLevelLbl    DB 'LEVEL: 1', 0
gPlayerLbl   DB 'PLAYER:', 0

;-------------------- GAME OVER SCREEN ----------------------------------
goTitle      DB  'GAME OVER', 0
goScoreMsg   DB  'Final Score: ', 0
goNameMsg    DB  'Player: ', 0
goPrompt     DB  'Press R to Restart  |  Press M for Menu', 0

;-------------------- LEVEL COMPLETE SCREEN -----------------------------
lcTitle      DB  'LEVEL COMPLETE!', 0
lcMsg        DB  'All bricks destroyed! Great job!', 0
lcPrompt     DB  'Press any key to return to Menu', 0

;-------------------- PAUSED SCREEN ------------------------------------
pauseTitle   DB  '=== PAUSED ===', 0
pauseHint    DB  'R = Resume  |  Q = Quit', 0

;-------------------- GAME FOOTER ---------------------------------------
gFooter      DB 'SPACE=Launch  ARROWS=Move  ESC=Pause', 0

;-------------------- BOX PARAMS ----------------------------------------
boxTop    DB 0
boxLeft   DB 0
boxBot    DB 0
boxRight  DB 0
boxAttr   DB 0

;-------------------- GAME STATE ----------------------------------------
; Ball position and direction
ballX        DB 39          ; current ball column
ballY        DB 18          ; current ball row
ballDX       DB 1           ; +1 = right, -1 = left  (stored as 1 or 0FFh)
balldy       DB 0FFh        ; +1 = down, -1 = up     (0FFh = -1 in 8-bit)
ballLaunched DB 0           ; 0=on paddle, 1=in flight

; Paddle
paddleX      DB 34          ; leftmost column of paddle
PADDLE_WIDTH EQU 12
PADDLE_ROW   EQU 21

; Lives and score
lives        DB 3
score        DW 0
prevLives    DB 0FFh        ; force first HUD draw
prevScore    DW 0FFFFh

; Bricks: 5 rows x 10 cols = 50 bricks
; Index = row*10 + col
; 1 = alive, 0 = dead
brickState   DB 50 DUP(1)

BRICK_ROWS   EQU 5
BRICK_COLS   EQU 10
; Row screen positions: 4, 6, 8, 10, 12
; Col start: 10, spacing 6

; Score digits buffer
scoreStr     DB '0000', 0
livesStr     DB '3', 0

; Game flags
gameRunning  DB 0           ; 1 while in game loop
paused       DB 0

; Temporary storage for 8-bit register operations (8086 cannot push/pop 8-bit regs)
tempRow      DB 0
tempCol      DB 0

; ball movement throttle
ballCounter db 0  ; counts frames between ball moves
ball_speed  equ 5 ; move ball every 5 frames

; Keyboard state for smooth continuous movement
leftPressed  DB 0     ; 1 = left arrow currently held
rightPressed DB 0     ; 1 = right arrow currently held

; Pause screen backup (5 rows x 30 columns = 150 bytes)
pauseBackup DB 150 DUP(0)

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
    CALL CLEAR_SCREEN
    MOV  AH, 4Ch
    INT  21h
MAIN ENDP

;========================================================================
; UTILITY PROCEDURES
;========================================================================

;------------------------------------------------------------------------
; CLEAR_SCREEN
;------------------------------------------------------------------------
CLEAR_SCREEN PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    MOV  AH, 06h
    MOV  AL, 0
    MOV  BH, 07h
    MOV  CX, 0000h
    MOV  DX, 184Fh
    INT  10h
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

    ; Top-left corner
    MOV  DH, boxTop
    MOV  DL, boxLeft
    MOV  AL, '+'
    MOV  BL, boxAttr
    CALL PUT_CHAR_AT

    ; Top edge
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

    ; Top-right corner
    MOV  DH, boxTop
    MOV  DL, boxRight
    MOV  AL, '+'
    MOV  BL, boxAttr
    CALL PUT_CHAR_AT

    ; Bottom-left corner
    MOV  DH, boxBot
    MOV  DL, boxLeft
    MOV  AL, '+'
    MOV  BL, boxAttr
    CALL PUT_CHAR_AT

    ; Bottom edge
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

    ; Bottom-right corner
    MOV  DH, boxBot
    MOV  DL, boxRight
    MOV  AL, '+'
    MOV  BL, boxAttr
    CALL PUT_CHAR_AT

    ; Left vertical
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

    ; Right vertical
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

    ; digit 3 (ones)
    MOV  DX, 0
    DIV  BX
    ADD  DL, '0'
    MOV  scoreStr+3, DL

    ; digit 2 (tens)
    MOV  DX, 0
    DIV  BX
    ADD  DL, '0'
    MOV  scoreStr+2, DL

    ; digit 1 (hundreds)
    MOV  DX, 0
    DIV  BX
    ADD  DL, '0'
    MOV  scoreStr+1, DL

    ; digit 0 (thousands)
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

    ; Check if score changed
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
; DRAW GAME SCREEN (static parts + initial bricks)
;========================================================================
DRAW_GAME_SCREEN PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    CALL CLEAR_SCREEN

    ; Outer border
    MOV  CH, 0
    MOV  CL, 0
    MOV  DH, 24
    MOV  DL, 79
    MOV  BL, 0Eh
    CALL CALL_BOX

    ; HUD bar row 1
    MOV  DH, 1
    MOV  DL, 1
    MOV  CX, 78
    MOV  AL, ' '
    MOV  BL, 70h
    CALL DRAW_HLINE

    ; "SCORE:"
    LEA  SI, gScoreLbl
    MOV  DH, 1
    MOV  DL, 2
    MOV  BL, 70h
    CALL PRINT_STRING

    ; Score digits
    CALL SCORE_TO_STR
    LEA  SI, scoreStr
    MOV  DH, 1
    MOV  DL, 9
    MOV  BL, 70h
    CALL PRINT_STRING

    ; "LIVES:"
    LEA  SI, gLivesLbl
    MOV  DH, 1
    MOV  DL, 22
    MOV  BL, 74h
    CALL PRINT_STRING

    ; Lives digit
    MOV  AL, lives
    ADD  AL, '0'
    MOV  DH, 1
    MOV  DL, 30
    MOV  BL, 74h
    CALL PUT_CHAR_AT

    ; "LEVEL: 1"
    LEA  SI, gLevelLbl
    MOV  DH, 1
    MOV  DL, 38
    MOV  BL, 71h
    CALL PRINT_STRING

    ; "PLAYER:"
    LEA  SI, gPlayerLbl
    MOV  DH, 1
    MOV  DL, 54
    MOV  BL, 70h
    CALL PRINT_STRING

    ; Player name
    LEA  SI, playerName
    MOV  DH, 1
    MOV  DL, 62
    MOV  BL, 74h
    CALL PRINT_STRING

    ; Separator under HUD
    MOV  DH, 2
    MOV  DL, 1
    MOV  CX, 78
    MOV  AL, '='
    MOV  BL, 0Eh
    CALL DRAW_HLINE

    ; Draw all bricks
    CALL DRAW_ALL_BRICKS

    ; Footer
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
; DRAW_ALL_BRICKS - draw entire brick grid from brickState array
;========================================================================
DRAW_ALL_BRICKS PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    MOV  SI, 0              ; brick index 0..49

    ; Row 0 -> screen row 4,  color 14h (red)
    ; Row 1 -> screen row 6,  color 12h (green)
    ; Row 2 -> screen row 8,  color 16h (brown)
    ; Row 3 -> screen row 10, color 13h (cyan)
    ; Row 4 -> screen row 12, color 15h (magenta)

    MOV  DH, 4              ; start screen row
    MOV  BL, 14h            ; first row color

DAB_ROW_LOOP:
    MOV  DL, 10             ; start col

DAB_COL_LOOP:
    ; Is brick alive?
    CMP  byte ptr brickState[SI], 1
    JNE  DAB_DEAD

    MOV  AL, 0DBh
    MOV  CX, 5
    CALL DRAW_HLINE
    JMP  DAB_NEXT_COL

DAB_DEAD:
    ; Draw spaces (erase)
    MOV  AL, ' '
    MOV  CX, 5
    mov bl, 00h
    CALL DRAW_HLINE

DAB_NEXT_COL:
    ADD  DL, 6
    INC  SI
    MOV  AX, SI
    MOV  CL, 10
    DIV  CL
    CMP  AH, 0              ; if SI mod 10 == 0, next row
    JNE  DAB_COL_LOOP

    ; Next row
    ADD  DH, 2              ; rows spaced 2 apart

    ; Check if done all 5 rows
    CMP  SI, 50
    JGE  DAB_DONE

    ; Advance color
    CMP  BL, 14h
    JNE  DAB_C2
    MOV  BL, 12h
    JMP  DAB_ROW_LOOP
DAB_C2:
    CMP  BL, 12h
    JNE  DAB_C3
    MOV  BL, 16h
    JMP  DAB_ROW_LOOP
DAB_C3:
    CMP  BL, 16h
    JNE  DAB_C4
    MOV  BL, 13h
    JMP  DAB_ROW_LOOP
DAB_C4:
    MOV  BL, 15h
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
; BRICK_ROW_SCREEN - given brick row index (0..4), return screen row in DH
; Input: AL = brick row (0..4)
; Output: DH = screen row
;========================================================================
BRICK_ROW_SCREEN PROC
    PUSH AX
    MOV  AH, 0
    MOV  DL, 2
    MUL  DL           ; AX = row * 2
    ADD  AL, 4        ; + 4
    MOV  DH, AL
    POP  AX
    RET
BRICK_ROW_SCREEN ENDP

;========================================================================
; BRICK_COL_SCREEN - given brick col index (0..9), return screen col in DL
; Input: AL = brick col (0..9)
; Output: DL = screen col
;========================================================================
BRICK_COL_SCREEN PROC
    PUSH AX
    MOV  AH, 0
    MOV  DL, 6
    MUL  DL           ; AX = col * 6
    ADD  AL, 10       ; + 10
    MOV  DL, AL
    POP  AX
    RET
BRICK_COL_SCREEN ENDP

;========================================================================
; ERASE_BRICK - erase one brick by index
; Input: BX = brick index (0..49)
;========================================================================
ERASE_BRICK PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX

    ; Calculate row and col from index
    MOV  AX, BX
    MOV  CL, 10
    DIV  CL           ; AL = row, AH = col

    ; Save to temp variables
    MOV  tempRow, AL
    MOV  tempCol, AH

    ; Get screen row
    CALL BRICK_ROW_SCREEN   ; DH = screen row
    MOV  tempRow, DH        ; save screen row

    ; Get screen col
    MOV  AL, tempCol        ; AL = brick col
    CALL BRICK_COL_SCREEN   ; DL = screen col

    ; Restore screen row
    MOV  DH, tempRow

    MOV  AL, ' '
    MOV  CX, 5
    MOV  BL, 00h
    CALL DRAW_HLINE

    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
ERASE_BRICK ENDP

;========================================================================
; DRAW_PADDLE
;========================================================================
DRAW_PADDLE PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    MOV  DH, PADDLE_ROW
    MOV  DL, paddleX
    MOV  CX, PADDLE_WIDTH
    MOV  AL, 0DBh
    MOV  BL, 0Fh
    CALL DRAW_HLINE
    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
DRAW_PADDLE ENDP

;========================================================================
; ERASE_PADDLE
;========================================================================
ERASE_PADDLE PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    MOV  DH, PADDLE_ROW
    MOV  DL, paddleX
    MOV  CX, PADDLE_WIDTH
    MOV  AL, ' '
    MOV  BL, 07h
    CALL DRAW_HLINE
    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
ERASE_PADDLE ENDP

;========================================================================
; DRAW_BALL
;========================================================================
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

;========================================================================
; ERASE_BALL
;========================================================================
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
; FRAME_DELAY - ~50ms delay using INT 15h AH=86h (microseconds)
; This gives ~20 FPS
;------------------------------------------------------------------------
FRAME_DELAY PROC
    PUSH AX
    PUSH CX
    PUSH DX
    ; INT 15h AH=86h: CX:DX = microseconds to wait
    ; 50000 us = 0000:C350h
    MOV  AH, 86h
    MOV  CX, 0000h
    MOV  DX, 80E8h     ; ~120,000 microseconds = 120ms (even slower)
    INT  15h
    POP  DX
    POP  CX
    POP  AX
    RET
FRAME_DELAY ENDP

;========================================================================
; COUNT_ALIVE_BRICKS - returns count in AX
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

;========================================================================
; RESET_BALL - put ball back above paddle center, not launched
;========================================================================
RESET_BALL PROC
    PUSH AX
    PUSH DX
    ; Ball sits on paddle
    MOV  AL, paddleX
    ADD  AL, PADDLE_WIDTH / 2
    MOV  ballX, AL
    MOV  ballY, PADDLE_ROW - 1   ; one row above paddle
    MOV  ballDX, 1
    MOV  balldy, 0FFh            ; -1 (upward)
    MOV  ballLaunched, 0
    POP  DX
    POP  AX
    RET
RESET_BALL ENDP

;========================================================================
; INIT_GAME - reset all game state for fresh start
;========================================================================
INIT_GAME PROC
    PUSH AX
    PUSH CX
    PUSH BX

    MOV  lives, 3
    MOV  score, 0
    MOV  prevScore, 0FFFFh
    MOV  prevLives, 0FFh
    MOV  paddleX, 34
    MOV  ballCounter, 0
    MOV  leftPressed, 0
    MOV  rightPressed, 0


    ; Reset all bricks alive
    MOV  CX, 50
    MOV  BX, 0
IG_LOOP:
    MOV  byte ptr brickState[BX], 1
    INC  BX
    LOOP IG_LOOP

    CALL RESET_BALL

    POP  BX
    POP  CX
    POP  AX
    RET
INIT_GAME ENDP

;========================================================================
; CHECK_BRICK_COLLISION
; Checks if ball (ballX, ballY) hits any alive brick.
; If hit: marks brick dead, erases it, adds 10 to score, reverses balldy
; Returns: AL=1 if hit, AL=0 if not
;========================================================================
CHECK_BRICK_COLLISION PROC
    PUSH BX
    PUSH CX
    PUSH DX

    MOV  BX, 0          ; brick index
    MOV  AL, 0          ; return value

CBC_LOOP:
    CMP  BX, 50
    JGE  CBC_DONE

    ; Is brick alive?
    CMP  byte ptr brickState[BX], 1
    JNE  CBC_NEXT

    ; Calculate brick screen row and col
    MOV  AX, BX
    MOV  CL, 10
    DIV  CL             ; AL = brick_row, AH = brick_col

    ; Save to temp variables
    MOV  tempRow, AL    ; brick row
    MOV  tempCol, AH    ; brick col

    ; Get screen row
    CALL BRICK_ROW_SCREEN   ; DH = screen row of brick
    MOV  tempRow, DH        ; save screen row

    ; Get screen col
    MOV  AL, tempCol        ; AL = brick col
    CALL BRICK_COL_SCREEN   ; DL = screen col of brick left edge

    ; Restore screen row
    MOV  DH, tempRow

    ; Check row match: ballY == brick screen row?
    MOV  AL, ballY
    CMP  AL, DH
    JNE  CBC_NEXT

    ; Check col range: ballX >= DL AND ballX <= DL+4
    MOV  AL, ballX
    CMP  AL, DL
    JB   CBC_NEXT
    MOV  AH, DL
    ADD  AH, 4
    CMP  AL, AH
    JA   CBC_NEXT

    ; HIT!
    MOV  byte ptr brickState[BX], 0

    ; Erase brick
    PUSH BX
    CALL ERASE_BRICK
    POP  BX

    ; Add 10 to score
    ADD  score, 10

    ; Reverse balldy
    NEG  balldy

    MOV  AL, 1          ; hit flag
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
; SHOW_PAUSE_OVERLAY - shows pause menu
;========================================================================
SHOW_PAUSE_OVERLAY PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    ; Draw pause box border
    MOV  CH, 9
    MOV  CL, 24
    MOV  DH, 15
    MOV  DL, 55
    MOV  BL, 0Fh
    CALL CALL_BOX

    ; Fill inside with black spaces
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

    ; Draw pause box border again (to be on top)
    MOV  CH, 9
    MOV  CL, 24
    MOV  DH, 15
    MOV  DL, 55
    MOV  BL, 0Fh
    CALL CALL_BOX

    ; Draw pause title
    LEA  SI, pauseTitle
    MOV  DH, 11
    MOV  DL, 34
    MOV  BL, 0Eh
    CALL PRINT_STRING

    ; Draw pause hint
    LEA  SI, pauseHint
    MOV  DH, 13
    MOV  DL, 28
    MOV  BL, 0Fh
    CALL PRINT_STRING

    POP  SI
    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
SHOW_PAUSE_OVERLAY ENDP
;========================================================================
; GAME LOGIC PROCEDURES (broken out from PLAY_GAME to avoid jump range issues)
;========================================================================
;------------------------------------------------------------------------
; PG_HANDLE_INPUT - handle keyboard via BIOS (clean & reliable)
; Returns AL=1 if quit requested, AL=0 otherwise
;------------------------------------------------------------------------
PG_HANDLE_INPUT PROC
    PUSH BX
    PUSH CX
    PUSH DX

    ; --- Non-blocking keyboard check via BIOS ---
    MOV  AH, 01h
    INT  16h
    JZ   PG_NO_KEY              ; ZF=1 => no key in buffer

    ; A key is waiting -> consume it
    MOV  AH, 00h
    INT  16h
    ; AL = ASCII, AH = scan code

    ; ESC (ASCII 1Bh) -> pause
    CMP  AL, 1Bh
    JNE  PG_CHK_SPACE
    JMP  PG_DO_PAUSE

PG_CHK_SPACE:
    CMP  AL, ' '                ; SPACE = launch ball
    JNE  PG_CHK_LEFT
    MOV  ballLaunched, 1
    JMP  PG_NO_KEY

PG_CHK_LEFT:
    CMP  AH, 4Bh                ; left-arrow scan code
    JNE  PG_CHK_RIGHT
    MOV  leftPressed, 1
    MOV  rightPressed, 0
    JMP  PG_NO_KEY

PG_CHK_RIGHT:
    CMP  AH, 4Dh                ; right-arrow scan code
    JNE  PG_NO_KEY
    MOV  rightPressed, 1
    MOV  leftPressed, 0
    JMP  PG_NO_KEY

;------------------- Pause handler -------------------
PG_DO_PAUSE:
    CALL SHOW_PAUSE_OVERLAY

PG_PAUSE_WAIT:
    MOV  AH, 00h                ; wait for key (blocking)
    INT  16h
    ; AL = ASCII

    CMP  AL, 'r'
    JE   PG_RESUME
    CMP  AL, 'R'
    JE   PG_RESUME
    CMP  AL, 'q'
    JE   PG_QUIT
    CMP  AL, 'Q'
    JE   PG_QUIT
    JMP  PG_PAUSE_WAIT

; PG_RESUME:
;     ; Redraw the whole game state cleanly
;     CALL DRAW_GAME_SCREEN       ; redraws border, HUD, bricks, footer
;     CALL DRAW_PADDLE
;     CALL DRAW_BALL
;         ;CALL RESTORE_GAME_AREA

;     ; Force HUD refresh next frame (so score/lives show again)
;     MOV  prevScore, 0FFFFh
;     MOV  prevLives, 0FFh
;     CALL UPDATE_HUD

;     ; Clear stuck-key flags so the paddle doesn't drift after resume
;     MOV  leftPressed, 0
;     MOV  rightPressed, 0

;     JMP  PG_NO_KEY
PG_RESUME:
    ; Just erase the pause overlay by drawing black over it
    ; Don't redraw the entire game screen
    
    ; Draw black box to cover the pause overlay
    MOV  CH, 9
    MOV  CL, 24
    MOV  DH, 15
    MOV  DL, 55
    MOV  BL, 00h                    ; Black on black
    CALL CALL_BOX
    
    ; Fill inside with black spaces
    MOV  DH, 10
    MOV  DL, 25
    MOV  CX, 30
    MOV  AL, ' '
    MOV  BL, 00h
    CALL DRAW_HLINE
    
    MOV  DH, 11
    MOV  DL, 25
    MOV  CX, 30
    MOV  AL, ' '
    MOV  BL, 00h
    CALL DRAW_HLINE
    
    MOV  DH, 12
    MOV  DL, 25
    MOV  CX, 30
    MOV  AL, ' '
    MOV  BL, 00h
    CALL DRAW_HLINE
    
    MOV  DH, 13
    MOV  DL, 25
    MOV  CX, 30
    MOV  AL, ' '
    MOV  BL, 00h
    CALL DRAW_HLINE
    
    MOV  DH, 14
    MOV  DL, 25
    MOV  CX, 30
    MOV  AL, ' '
    MOV  BL, 00h
    CALL DRAW_HLINE

    ; Redraw ball and paddle (they might have been partially covered)
    CALL DRAW_BALL
    CALL DRAW_PADDLE

    ; Force HUD refresh
    MOV  prevScore, 0FFFFh
    MOV  prevLives, 0FFh
    CALL UPDATE_HUD

    ; Clear stuck-key flags
    MOV  leftPressed, 0
    MOV  rightPressed, 0

    JMP  PG_NO_KEY

PG_QUIT:
    MOV  AL, 1                  ; signal "quit to menu"
    JMP  PG_DONE

;------------------- Continuous paddle movement -------------------
PG_NO_KEY:
    ; Move paddle if a direction flag is held
    CMP  leftPressed, 1
    JNE  PG_TRY_RIGHT

    ; --- Move left ---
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

    ; --- Move right ---
    MOV  AL, paddleX
    ADD  AL, PADDLE_WIDTH
    CMP  AL, 78
    JAE  PG_NO_MOVE
    CALL ERASE_PADDLE
    INC  paddleX

PG_AFTER_MOVE:
    ; If ball is still on paddle, keep it centered
    CMP  ballLaunched, 0
    JNE  PG_REDRAW_PADDLE
    CALL ERASE_BALL
    MOV  AL, paddleX
    ADD  AL, PADDLE_WIDTH / 2
    MOV  ballX, AL
    CALL DRAW_BALL

PG_REDRAW_PADDLE:
    CALL DRAW_PADDLE

    ; Once we've moved, clear the flag so the key must be pressed again.
    ; (BIOS gives no key-up events, so this prevents runaway sliding.)
    MOV  leftPressed, 0
    MOV  rightPressed, 0

PG_NO_MOVE:
    XOR  AL, AL                 ; not quitting

PG_DONE:
    POP  DX
    POP  CX
    POP  BX
    RET
PG_HANDLE_INPUT ENDP

;------------------------------------------------------------------------
; PG_MOVE_BALL - handles ball movement and collision detection
; Returns AL=1 if life lost, AL=2 if level complete, AL=0 otherwise
;------------------------------------------------------------------------
PG_MOVE_BALL PROC
    PUSH BX
    PUSH CX
    PUSH DX

    ; Only move if launched
    CMP  ballLaunched, 0
    JNE  PGMB_CHECK_THROTTLE
    XOR  AL, AL
    JMP  PGMB_DONE

PGMB_CHECK_THROTTLE:
    inc ballCounter
    mov al, ballCounter
    cmp al, ball_speed
    jae PGMB_DO_MOVE
    xor al, al
    jmp PGMB_DONE

PGMB_DO_MOVE:

    mov ballCounter, 0
    CALL ERASE_BALL

    ; Move ball X
    MOV  AL, ballX
    ADD  AL, ballDX
    MOV  ballX, AL

    ; Move ball Y
    MOV  AL, ballY
    ADD  AL, balldy
    MOV  ballY, AL

    ; --- Wall collisions ---
    ; Left wall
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
    JNE  PGMB_CHK_FALL

    MOV  AL, ballX
    CMP  AL, paddleX
    JB   PGMB_CHK_FALL
    MOV  AH, paddleX
    ADD  AH, PADDLE_WIDTH - 1
    CMP  AL, AH
    JA   PGMB_CHK_FALL

    ; Hit paddle
    MOV  balldy, 0FFh
    MOV  ballY, PADDLE_ROW - 1

    ; Vary direction based on hit position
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

    ; Life lost
    DEC  lives
    CALL UPDATE_HUD

    CMP  lives, 0
    JNE  PGMB_RESET_BALL
    MOV  AL, 1              ; signal game over
    JMP  PGMB_DONE

PGMB_RESET_BALL:
    CALL RESET_BALL
    CALL DRAW_PADDLE
    CALL DRAW_BALL
    XOR  AL, AL
    JMP  PGMB_DONE

PGMB_CHK_BRICK:
    CALL CHECK_BRICK_COLLISION

    ; Check win condition
    CALL COUNT_ALIVE
    CMP  AX, 0
    JNE  PGMB_DRAW_BALL
    MOV  AL, 2              ; signal level complete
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
; PLAY_GAME - main game procedure (restructured to avoid long jumps)
;========================================================================
PLAY_GAME PROC
    CALL INIT_GAME
    MOV  leftPressed, 0
    MOV  rightPressed, 0
    CALL DRAW_GAME_SCREEN
    CALL DRAW_PADDLE
    CALL DRAW_BALL

PG_FRAME:
    ; Handle input
    CALL PG_HANDLE_INPUT
    CMP  AL, 1
    JE   PG_EXIT            ; quit to menu

    ; Move ball and check collisions
    CALL PG_MOVE_BALL
    CMP  AL, 1
    JE   PG_GAME_OVER
    CMP  AL, 2
    JE   PG_LEVEL_COMPLETE

    ; Update HUD
    CALL UPDATE_HUD

    ; Delay
    CALL FRAME_DELAY

    JMP  PG_FRAME

PG_LEVEL_COMPLETE:
    CALL SHOW_LEVEL_COMPLETE
    JMP  PG_EXIT

PG_GAME_OVER:
    CALL SHOW_GAME_OVER
    CMP  AL, 1
    JNE  PG_EXIT
    ; Restart game
    CALL INIT_GAME
    CALL DRAW_GAME_SCREEN
    CALL DRAW_PADDLE
    CALL DRAW_BALL
    JMP  PG_FRAME

PG_EXIT:
    RET
PLAY_GAME ENDP

;========================================================================
; SHOW_GAME_OVER
; Returns AL=1 if player chose Restart, AL=0 for Menu
;========================================================================
SHOW_GAME_OVER PROC
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    CALL CLEAR_SCREEN

    ; Outer border
    MOV  CH, 1
    MOV  CL, 2
    MOV  DH, 23
    MOV  DL, 77
    MOV  BL, 0Ch
    CALL CALL_BOX

    ; Title
    LEA  SI, goTitle
    MOV  DH, 7
    MOV  DL, 35
    MOV  BL, 0Ch
    CALL PRINT_STRING

    ; Underline
    MOV  DH, 8
    MOV  DL, 35
    MOV  CX, 9
    MOV  AL, '='
    MOV  BL, 0Ch
    CALL DRAW_HLINE

    ; Player name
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

    ; Score label
    LEA  SI, goScoreMsg
    MOV  DH, 13
    MOV  DL, 30
    MOV  BL, 0Fh
    CALL PRINT_STRING

    ; Score value
    CALL SCORE_TO_STR
    LEA  SI, scoreStr
    MOV  DH, 13
    MOV  DL, 43
    MOV  BL, 0Eh
    CALL PRINT_STRING

    ; Prompt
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
    MOV  DL, 24
    MOV  BL, 0Fh
    CALL PRINT_STRING

    ; Show final score
    LEA  SI, goScoreMsg
    MOV  DH, 14
    MOV  DL, 30
    MOV  BL, 0Fh
    CALL PRINT_STRING

    CALL SCORE_TO_STR
    LEA  SI, scoreStr
    MOV  DH, 14
    MOV  DL, 43
    MOV  BL, 0Eh
    CALL PRINT_STRING

    LEA  SI, lcPrompt
    MOV  DH, 18
    MOV  DL, 24
    MOV  BL, 07h
    CALL PRINT_STRING

LC_WAIT:
    MOV  AH, 00h
    INT  16h
    CMP  AL, 0
    JE   LC_WAIT
    ; Any key returns to menu

    POP  SI
    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
SHOW_LEVEL_COMPLETE ENDP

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

    ; Option 1
    LEA  SI, menuOpt1
    MOV  DH, 13
    MOV  DL, 32
    MOV  BL, 0Fh
    CMP  byte ptr selected, 0
    JNE  MM_P1
    MOV  BL, 30h
MM_P1:
    CALL PRINT_STRING

    ; Option 2
    LEA  SI, menuOpt2
    MOV  DH, 15
    MOV  DL, 32
    MOV  BL, 0Fh
    CMP  byte ptr selected, 1
    JNE  MM_P2
    MOV  BL, 30h
MM_P2:
    CALL PRINT_STRING

    ; Option 3
    LEA  SI, menuOpt3
    MOV  DH, 17
    MOV  DL, 32
    MOV  BL, 0Fh
    CMP  byte ptr selected, 2
    JNE  MM_P3
    MOV  BL, 30h
MM_P3:
    CALL PRINT_STRING

    ; Option 4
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
    MOV  DH, 11
    MOV  DL, 6
    MOV  BL, 0Ch
    CALL PRINT_STRING

    LEA  SI, insLine7
    MOV  DH, 12
    MOV  DL, 6
    MOV  BL, 0Fh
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
    MOV  BL, 0Ch
    CALL PRINT_STRING

    LEA  SI, insLine13
    MOV  DH, 19
    MOV  DL, 6
    MOV  BL, 0Bh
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
    CALL CLEAR_SCREEN

    MOV  CH, 1
    MOV  CL, 2
    MOV  DH, 23
    MOV  DL, 77
    MOV  BL, 0Eh
    CALL CALL_BOX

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

    MOV  DH, 6
    MOV  DL, 15
    MOV  CX, 50
    MOV  AL, 0DBh
    MOV  BL, 4Eh
    CALL DRAW_HLINE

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

    LEA  SI, hs1
    MOV  DH, 11
    MOV  DL, 22
    MOV  BL, 0Eh
    CALL PRINT_STRING

    LEA  SI, hs2
    MOV  DH, 12
    MOV  DL, 22
    MOV  BL, 0Fh
    CALL PRINT_STRING

    LEA  SI, hs3
    MOV  DH, 13
    MOV  DL, 22
    MOV  BL, 0Fh
    CALL PRINT_STRING

    LEA  SI, hs4
    MOV  DH, 14
    MOV  DL, 22
    MOV  BL, 0Fh
    CALL PRINT_STRING

    LEA  SI, hs5
    MOV  DH, 15
    MOV  DL, 22
    MOV  BL, 0Fh
    CALL PRINT_STRING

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
    JE   HS_DONE
    JMP  HS_WAIT
HS_DONE:
    RET
SHOW_HIGHSCORE ENDP

END MAIN
