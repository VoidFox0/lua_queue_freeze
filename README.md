# lua_queue_freeze**

Luanti mod: freezes players in a join queue when the server is full.

Мод для Luanti: замораживает игроков в очереди, когда сервер полон.

~~*Очередь как на 2b2t*~~

**## EN**

- Players stay connected but frozen (no movement, no `interact`).

- Chat shows current queue position.

- When an active player leaves, the first queued player is unfrozen.

- Command: `/queue` shows the current queue.

**### Install**

1. Put the mod folder into `mods/`.

2. Add `load_mod_lua_queue_freeze = true` to `world.mt`.

3. Restart the server.

**### Settings**

In `init.lua`:

- `max_slots` — max active players (default `30`).

**## RU**

- Игрок остаётся на сервере, но заморожен (не двигается, нет `interact`).

- В чат пишется позиция в очереди.

- Когда активный игрок выходит, первый из очереди размораживается.

- Команда `/queue` показывает очередь.

**### Установка**

1. Положи папку мода в `mods/`.

2. В `world.mt` добавь `load_mod_lua_queue_freeze = true`.

3. Перезапусти сервер.

**### Настройки**

В `init.lua`:

- `max_slots` — максимум активных игроков (по умолчанию `30`).

## License

MIT

### AI
Created with the help of AI
Сделано с помощью ИИ
