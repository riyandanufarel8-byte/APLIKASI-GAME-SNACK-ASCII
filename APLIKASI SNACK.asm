; =====================================================================
; GAME SNAKE - 8086 ASSEMBLY (16-BIT DOS .COM EVENT-DRIVEN)
; Fitur:
;   - Pergerakan Ular Real-time (Kontrol: W, A, S, D)
;   - Sistem Skor & Update Level Kecepatan
;   - Spawn Makanan Acak (Random Food Generator)
;   - Deteksi Tabrakan (Dinding & Tubuh Sendiri)
;   - Layar Game Over & Reset Game
; =====================================================================

.MODEL TINY
.CODE
ORG 100h

START:
    JMP MAIN_INIT

; =====================================================================
; DATA SEGMENT (Disimpan di awal untuk kemudahan addressing .COM)
; =====================================================================
MSG_TITLE       DB "=== ASSEMBLY SNAKE GAME ===", 0Dh, 0Ah, "$"
MSG_CONTROLS    DB "Kontrol: W (Atas), S (Bawah), A (Kiri), D (Kanan)", 0Dh, 0Ah, "$"
MSG_START       DB "Tekan sembarang tombol untuk MULAI...", 0Dh, 0Ah, "$"
MSG_GAMEOVER    DB "GAME OVER! Kamu Menabrak!", 0Dh, 0Ah, "$"
MSG_SCORE       DB "Skor Akhir Anda: $"
MSG_RESTART     DB "Tekan 'R' untuk main lagi, atau 'Q' untuk keluar.$"

; Game State Variables
SNAKE_X         DW 240 DUP(0)       ; Array posisi X tubuh ular (Max panjang 240)
SNAKE_Y         DW 240 DUP(0)       ; Array posisi Y tubuh ular
SNAKE_LEN       DW 4                ; Panjang awal ular

FOOD_X          DW 0
FOOD_Y          DW 0

CURRENT_DIR     DB 'd'              ; d=Kanan, a=Kiri, w=Atas, s=Bawah
PREV_DIR        DB 'd'
GAME_TICK       DW 0                ; Untuk kontrol delay/kecepatan
SNAKE_SPEED     DW 2                ; Makin kecil makin cepat (delay tick)
SCORE           DW 0
RANDOM_SEED     DW 0A35Fh

SCREEN_WIDTH    EQU 80
SCREEN_HEIGHT   EQU 25

; =====================================================================
; MAIN INITIALIZATION
; =====================================================================
MAIN_INIT:
    ; Ambil seed awal dari timer sistem (INT 1Ah)
    MOV AH, 00h
    INT 1Ah
    MOV RANDOM_SEED, DX

SHOW_MENU:
    ; Set Mode Teks 80x25 standar
    MOV AX, 0003h
    INT 10h

    ; Sembunyikan Kursor Text
    MOV CH, 32
    MOV AH, 01h
    INT 10h

    ; Tampilkan Pesan Menu
    MOV DX, OFFSET MSG_TITLE
    MOV AH, 09h
    INT 21h
    MOV DX, OFFSET MSG_CONTROLS
    MOV AH, 09h
    INT 21h
    MOV DX, OFFSET MSG_START
    MOV AH, 09h
    INT 21h

WAIT_START:
    MOV AH, 00h                     ; Tunggu keypress
    INT 16h
    
    ; Reset data game jika restart
    MOV SNAKE_LEN, 4
    MOV SCORE, 0
    MOV CURRENT_DIR, 'd'
    MOV PREV_DIR, 'd'
    MOV SNAKE_SPEED, 3

    ; Set posisi awal ular (di tengah layar)
    MOV SNAKE_X[0], 20
    MOV SNAKE_Y[0], 12
    MOV SNAKE_X[2], 19
    MOV SNAKE_Y[2], 12
    MOV SNAKE_X[4], 18
    MOV SNAKE_Y[4], 12
    MOV SNAKE_X[6], 17
    MOV SNAKE_Y[6], 12

    ; Spawn makanan pertama
    CALL GENERATE_FOOD

; =====================================================================
; MAIN GAME LOOP
; =====================================================================
GAME_LOOP:
    ; 1. Gambar Seluruh Frame Layar
    CALL CLEAR_SCREEN
    CALL DRAW_BORDER
    CALL DRAW_SNAKE
    CALL DRAW_FOOD
    CALL DRAW_SCORE_BOARD

    ; 2. Delay Berdasarkan Kecepatan (Game Tick)
    MOV CX, SNAKE_SPEED
DELAY_OUTER:
    PUSH CX
    MOV CX, 0FFFFh
DELAY_INNER:
    LOOP DELAY_INNER
    POP CX
    LOOP DELAY_OUTER

    ; 3. Handle Input Pengguna (Asinkron)
    MOV AH, 01h                     ; Cek apakah ada tombol ditekan
    INT 16h
    JZ UPDATE_LOGIC                 ; Jika tidak ada, langsung update logika

    MOV AH, 00h                     ; Ambil tombol dari buffer
    INT 16h
    
    ; Validasi arah agar tidak bisa berbalik arah 180 derajat langsung
    CMP AL, 'w'
    JE KEY_UP
    CMP AL, 's'
    JE KEY_DOWN
    CMP AL, 'a'
    JE KEY_LEFT
    CMP AL, 'd'
    JE KEY_RIGHT
    CMP AL, 'q'                     ; Quit Game
    JE QUIT_GAME
    JMP UPDATE_LOGIC

KEY_UP:
    CMP PREV_DIR, 's'
    JE UPDATE_LOGIC
    MOV CURRENT_DIR, 'w'
    JMP UPDATE_LOGIC
KEY_DOWN:
    CMP PREV_DIR, 'w'
    JE UPDATE_LOGIC
    MOV CURRENT_DIR, 's'
    JMP UPDATE_LOGIC
KEY_LEFT:
    CMP PREV_DIR, 'd'
    JE UPDATE_LOGIC
    MOV CURRENT_DIR, 'a'
    JMP UPDATE_LOGIC
KEY_RIGHT:
    CMP PREV_DIR, 'a'
    JE UPDATE_LOGIC
    MOV CURRENT_DIR, 'd'

; =====================================================================
; GAME LOGIC UPDATE
; =====================================================================
UPDATE_LOGIC:
    MOV AL, CURRENT_DIR
    MOV PREV_DIR, AL

    ; Simpan posisi ekor terakhir (jika memakan makanan, ekor bertambah)
    MOV BX, SNAKE_LEN
    DEC BX
    SHL BX, 1                       ; Multiplier 2 karena Word (DW)
    MOV DX, SNAKE_X[BX]             ; Simpan X ekor terakhir
    MOV CX, SNAKE_Y[BX]             ; Simpan Y ekor terakhir
    PUSH CX                         ; Push Y ke stack
    PUSH DX                         ; Push X ke stack

    ; Geser posisi tubuh ular (Ular berjalan maju)
    MOV BX, SNAKE_LEN
    DEC BX
    SHL BX, 1
SHIFT_LOOP:
    CMP BX, 0
    JE SHIFT_DONE
    MOV AX, SNAKE_X[BX-2]
    MOV SNAKE_X[BX], AX
    MOV AX, SNAKE_Y[BX-2]
    MOV SNAKE_Y[BX], AX
    SUB BX, 2
    JMP SHIFT_LOOP

SHIFT_DONE:
    ; Update posisi kepala berdasarkan arah saat ini
    CMP CURRENT_DIR, 'w'
    JE MOVE_UP
    CMP CURRENT_DIR, 's'
    JE MOVE_DOWN
    CMP CURRENT_DIR, 'a'
    JE MOVE_LEFT
    CMP CURRENT_DIR, 'd'
    JE MOVE_RIGHT
    JMP COLLISION_CHECK

MOVE_UP:
    DEC SNAKE_Y[0]
    JMP COLLISION_CHECK
MOVE_DOWN:
    INC SNAKE_Y[0]
    JMP COLLISION_CHECK
MOVE_LEFT:
    DEC SNAKE_X[0]
    JMP COLLISION_CHECK
MOVE_RIGHT:
    INC SNAKE_X[0]

; =====================================================================
; DETEKSI TABRAKAN (COLLISION CHECK)
; =====================================================================
COLLISION_CHECK:
    ; 1. Tabrakan dengan Dinding Luar Area Kerja Game (X: 1-78, Y: 1-22)
    CMP SNAKE_X[0], 0
    JE TRIGGER_GAMEOVER
    CMP SNAKE_X[0], 79
    JE TRIGGER_GAMEOVER
    CMP SNAKE_Y[0], 0
    JE TRIGGER_GAMEOVER
    CMP SNAKE_Y[0], 23
    JE TRIGGER_GAMEOVER

    ; 2. Tabrakan dengan Tubuh Sendiri
    MOV CX, SNAKE_LEN
    MOV BX, 2                       ; Mulai dari index tubuh ke-1 (bukan kepala)
SELF_COL_LOOP:
    CMP BX, CX
    JGE EAT_FOOD_CHECK
    SHL BX, 1
    MOV AX, SNAKE_X[0]
    CMP AX, SNAKE_X[BX]
    NE_NEXT:
    MOV AX, SNAKE_Y[0]
    CMP AX, SNAKE_Y[BX]
    BNE_NEXT:
    SHR BX, 1
    INC BX
    JMP SELF_COL_LOOP

    ; Jika koordinat X dan Y sama dengan salah satu tubuh -> Mati
    MOV AX, SNAKE_X[0]
    SHL BX, 1
    CMP AX, SNAKE_X[BX]
    JNE RE_INDEX
    MOV AX, SNAKE_Y[0]
    CMP AX, SNAKE_Y[BX]
    JE TRIGGER_GAMEOVER

RE_INDEX:
    SHR BX, 1
    INC BX
    MOV DX, SNAKE_LEN
    CMP BX, DX
    JL SELF_COL_LOOP

; =====================================================================
; DETEKSI MAKANAN (EAT FOOD CHECK)
; =====================================================================
EAT_FOOD_CHECK:
    POP DX                          ; Ambil kembali koordinat X ekor lama
    POP CX                          ; Ambil kembali koordinat Y ekor lama

    MOV AX, SNAKE_X[0]
    CMP AX, FOOD_X
    JNE NO_EAT
    MOV AX, SNAKE_Y[0]
    CMP AX, FOOD_Y
    JNE NO_EAT

    ; Kasus Ular Makan Makanan
    INC SCORE
    INC SNAKE_LEN                   ; Panjang bertambah

    ; Tambahkan ekor baru di posisi terakhir sebelum bergeser
    MOV BX, SNAKE_LEN
    DEC BX
    SHL BX, 1
    MOV SNAKE_X[BX], DX
    MOV SNAKE_Y[BX], CX

    ; Tingkatkan Kecepatan secara bertahap setiap kelipatan 5 skor
    MOV AX, SCORE
    MOV DX, 0
    MOV CX, 5
    DIV CX
    CMP DX, 0
    JNE SPAWN_NEW_FOOD
    CMP SNAKE_SPEED, 1              ; Kecepatan maksimum batas aman
    JLE SPAWN_NEW_FOOD
    DEC SNAKE_SPEED

SPAWN_NEW_FOOD:
    CALL GENERATE_FOOD
    JMP LOOP_END

NO_EAT:
    ; Jika tidak makan apa-apa, data stack yang di-pop tadi dibuang saja
    JMP LOOP_END

LOOP_END:
    JMP GAME_LOOP

TRIGGER_GAMEOVER:
    POP DX                          ; Amankan stack pointers sebelum lompat
    POP CX
    JMP GAME_OVER_SCREEN

; =====================================================================
; GRAPHICS RENDERING ROUTINES
; =====================================================================
CLEAR_SCREEN PROC
    MOV AX, 0600h                   ; Scroll up window function
    MOV BH, 07h                     ; Atribut warna hitam/putih standar
    MOV CX, 0000h                   ; Koordinat kiri atas (0,0)
    MOV DX, 184Fh                   ; Koordinat kanan bawah (24,79)
    INT 10h
    RET
CLEAR_SCREEN ENDP

DRAW_BORDER PROC
    ; Menggambar dinding batas game menggunakan karakter ASCII ASCII 178 (¦)
    ; Dinding Atas
    MOV DH, 0                       ; Row 0
    MOV DL, 0                       ; Col 0
    CALL SET_CURSOR
MOV CX, 80
DRAW_TOP:
    PUSH CX
    MOV AL, 178
    CALL PRINT_CHAR_ATTR
    POP CX
    LOOP DRAW_TOP

    ; Dinding Bawah
    MOV DH, 23                      ; Row 23
    MOV DL, 0                       ; Col 0
    CALL SET_CURSOR
    MOV CX, 80
DRAW_BOTTOM:
    PUSH CX
    MOV AL, 178
    CALL PRINT_CHAR_ATTR
    POP CX
    LOOP DRAW_BOTTOM

    ; Dinding Kiri dan Kanan
    MOV DH, 1
DRAW_SIDES:
    CMP DH, 23
    JE SIDES_DONE
    
    MOV DL, 0                       ; Sisi Kiri
    CALL SET_CURSOR
    MOV AL, 178
    CALL PRINT_CHAR_ATTR

    MOV DL, 79                      ; Sisi Kanan
    CALL SET_CURSOR
    MOV AL, 178
    CALL PRINT_CHAR_ATTR

    INC DH
    JMP DRAW_SIDES
SIDES_DONE:
    RET
DRAW_BORDER ENDP

DRAW_SNAKE PROC
    ; Menggambar Kepala Ular (Karakter ASCII 2)
    MOV DX, SNAKE_X[0]
    MOV DH, BYTE PTR SNAKE_Y[0]
    MOV DL, BYTE PTR SNAKE_X[0]
    CALL SET_CURSOR
    MOV AL, 2                       ; Smiley Face / Kepala Ular
    CALL PRINT_CHAR_GREEN

    ; Menggambar Tubuh Ular (Karakter ASCII 9)
    MOV CX, SNAKE_LEN
    DEC CX
    MOV BX, 2
DRAW_BODY_LOOP:
    PUSH CX
    SHL BX, 1
    MOV DH, BYTE PTR SNAKE_Y[BX]
    MOV DL, BYTE PTR SNAKE_X[BX]
    SHR BX, 1
    CALL SET_CURSOR
    
    MOV AL, 9                       ; Buletan tubuh ular
    CALL PRINT_CHAR_GREEN
    
    INC BX
    POP CX
    LOOP DRAW_BODY_LOOP
    RET
DRAW_SNAKE ENDP

DRAW_FOOD PROC
    MOV DH, BYTE PTR FOOD_Y
    MOV DL, BYTE PTR FOOD_X
    CALL SET_CURSOR
    MOV AL, 4                       ; Diamond / Simbol Makanan (Apel)
    CALL PRINT_CHAR_RED
    RET
DRAW_FOOD ENDP

DRAW_SCORE_BOARD PROC
    ; Tampilkan Skor di Baris ke 24 (Paling Bawah)
    MOV DH, 24
    MOV DL, 2
    CALL SET_CURSOR
    
    ; Print Label "SCORE: "
    MOV AL, 'S'
    CALL PRINT_CHAR_ATTR
    MOV AL, 'K'
    CALL PRINT_CHAR_ATTR
    MOV AL, 'O'
    CALL PRINT_CHAR_ATTR
    MOV AL, 'R'
    CALL PRINT_CHAR_ATTR
    MOV AL, ':'
    CALL PRINT_CHAR_ATTR
    MOV AL, ' '
    CALL PRINT_CHAR_ATTR

    ; Konversi Angka Biner Skor ke Karakter ASCII untuk Dicetak
    MOV AX, SCORE
    CALL PRINT_NUM
    RET
DRAW_SCORE_BOARD ENDP

; =====================================================================
; UTILITY ROUTINES (BIOS INTERFACES)
; =====================================================================
SET_CURSOR PROC
    ; Input: DH = baris, DL = kolom
    MOV BH, 0                       ; Page number
    MOV AH, 02h
    INT 10h
    RET
SET_CURSOR ENDP

PRINT_CHAR_ATTR PROC
    MOV AH, 0Eh                     ; Teletype output
    MOV BL, 07h                     ; Light grey
    INT 10h
    RET
PRINT_CHAR_ATTR ENDP

PRINT_CHAR_GREEN PROC
    MOV AH, 09h                     ; Write char/attribute
    MOV BH, 0
    MOV CX, 1                       ; Repetition
    MOV BL, 02h                     ; Warna Hijau Grafis
    INT 10h
    RET
PRINT_CHAR_GREEN ENDP

PRINT_CHAR_RED PROC
    MOV AH, 09h
    MOV BH, 0
    MOV CX, 1
    MOV BL, 0Ch                     ; Warna Merah Terang
    INT 10h
    RET
PRINT_CHAR_RED ENDP

PRINT_NUM PROC
    ; Mencetak nilai AX (0-999) dalam bentuk teks desimal
    MOV CX, 0
    MOV BX, 10
DIV_LOOP:
    MOV DX, 0
    DIV BX
    PUSH DX                         ; Simpan sisa hasil bagi (digit belakang)
    INC CX
    CMP AX, 0
    JNE DIV_LOOP
PRINT_DIGITS:
    POP DX
    ADD DL, '0'                     ; Ubah ke ASCII angka
    MOV AL, DL
    PUSH CX
    CALL PRINT_CHAR_ATTR
    POP CX
    LOOP PRINT_DIGITS
    RET
PRINT_NUM ENDP

; =====================================================================
; RANDOM FOOD GENERATOR
; =====================================================================
GENERATE_FOOD PROC
RAND_X:
    ; Formula Linear Congruential Generator (LCG) sederhana
    MOV AX, RANDOM_SEED
    MOV BX, 8405h
    MUL BX
    INC AX
    MOV RANDOM_SEED, AX
    
    ; Batasi rentang X agar berada di dalam border (1 sampai 78)
    MOV DX, 0
    MOV CX, 77                      ; Lebar area aman (78-1)
    DIV CX
    INC DX                          ; Hindari dinding kiri (0)
    MOV FOOD_X, DX

RAND_Y:
    MOV AX, RANDOM_SEED
    MOV BX, 3141h
    MUL BX
    INC AX
    MOV RANDOM_SEED, AX
    
    ; Batasi rentang Y agar berada di dalam border (1 sampai 22)
    MOV DX, 0
    MOV CX, 21                      ; Tinggi area aman (22-1)
    DIV CX
    INC DX                          ; Hindari dinding atas (0)
    MOV FOOD_Y, DX

    ; Opsional: Cek apakah makanan muncul tepat di atas tubuh ular
    ; (Untuk kesederhanaan dasar, iterasi ini dilewati kecuali krusial)
    RET
GENERATE_FOOD ENDP

; =====================================================================
; GAME OVER SCREEN & SYSTEM QUIT
; =====================================================================
GAME_OVER_SCREEN:
    CALL CLEAR_SCREEN
    
    ; Tampilkan Pesan Game Over
    MOV DH, 10
    MOV DL, 25
    CALL SET_CURSOR
    MOV DX, OFFSET MSG_GAMEOVER
    MOV AH, 09h
    INT 21h

    ; Tampilkan Skor Akhir
    MOV DH, 12
    MOV DL, 25
    CALL SET_CURSOR
    MOV DX, OFFSET MSG_SCORE
    MOV AH, 09h
    INT 21h
    MOV AX, SCORE
    CALL PRINT_NUM

    ; Navigasi Pilihan Ulang
    MOV DH, 15
    MOV DL, 18
    CALL SET_CURSOR
    MOV DX, OFFSET MSG_RESTART
    MOV AH, 09h
    INT 21h

WAIT_CHOICE:
    MOV AH, 00h
    INT 16h
    CMP AL, 'r'
    JE JMP_SHOW_MENU
    CMP AL, 'R'
    JE JMP_SHOW_MENU
    CMP AL, 'q'
    JE QUIT_GAME
    CMP AL, 'Q'
    JE QUIT_GAME
    JMP WAIT_CHOICE

JMP_SHOW_MENU:
    JMP SHOW_MENU

QUIT_GAME:
    ; Kembalikan Kursor Teks Normal sebelum keluar
    MOV CH, 6
    MOV CL, 7
    MOV AH, 01h
    INT 10h

    ; Clear Screen terakhir
    CALL CLEAR_SCREEN

    ; Terminasi Program Kembali ke DOS Prompt
    MOV AX, 4C00h
    INT 21h

END START