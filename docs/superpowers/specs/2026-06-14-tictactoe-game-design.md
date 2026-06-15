# Крестики-нолики (Tic-Tac-Toe) — Shindows XP game

Date: 2026-06-14
Status: approved (user asked to implement immediately)

## Goal
Add the first bundled game to the Shindows XP desktop (RoomOS): a classic
3×3 tic-tac-toe against the computer, in the same hand-built XP style as the
other apps. Player is ✕ and always moves first; the computer is ◯.

## Scope
- One game only (tic-tac-toe). Other games (Сапёр, Тетрис, Змейка) deferred.
- Two difficulty levels with a switch: **Легко** (beatable) and **Сложно**
  (unbeatable minimax).
- No horror/VotV "creepy" twist — neutral status messages.

## Where it lives
- New file `tictactoe_app.gd`: `class_name TicTacToeApp extends Control`.
  Self-contained, built entirely in code, no assets (matches `notepad_app.gd`).
- Registered in `desktop_os.gd`:
  - desktop icon "Крестики-нолики" → `_open_tictactoe()`
  - Start-menu entry "Крестики-нолики"
  - `_open_tictactoe()` opens it via `open_window("tictactoe", …)`, reusing the
    window if already open (same pattern as `_open_explorer`).

## Window layout (top → bottom)
1. Status label: «Ваш ход» / «Ход компьютера...» / «Победа!» / «Ничья» /
   «Компьютер выиграл».
2. 3×3 grid of large buttons. Player marks show "X" (blue), computer "O" (red).
   Plain X/O letters are used (guaranteed to render in the default font).
3. Score label: «Вы: N   Ничьи: N   Компьютер: N» (lives while the window is open).
4. Controls row: difficulty `OptionButton` (Легко / Сложно) + «Новая игра» button.

Window ~310×440.

## Game logic (all inside the one script)
- `_board` — 9-cell int array (EMPTY / PLAYER / COMPUTER). Player (X) moves first.
- `_winner_of(board)` — checks the 8 lines, returns the winner or EMPTY.
- Player clicks an empty cell → mark it → check end → if not over, computer
  moves after a ~0.3 s timer (so the move is visible).
- `_choose_computer_move()`:
  - **Легко:** with ~60% chance take an immediate win, else block the player's
    immediate win, otherwise random — makes it beatable.
  - **Сложно:** `minimax` with depth (prefers faster wins / slower losses) —
    unbeatable; the best the player can do is draw.

## Edge cases
- Cannot play an occupied cell or after the game ends (filled cells get
  `disabled`, with `font_disabled_color` set so the X/O stays visible).
- «Новая игра» clears the board but **not** the score.
- Changing difficulty starts a fresh game.
- Player input is ignored while the computer is "thinking" (`_busy` guard).

## Verification
Run the project via the `godot` MCP, read `get_debug_output` to confirm no
parse/runtime errors and that the game opens; play a quick round on each level.
