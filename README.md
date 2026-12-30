# lua_queue_freeze

Luanti mod: freezes players in a join queue when the server is full.

Мод для Luanti: замораживает игроков в очереди, когда сервер полон.

Очередь в стиле 2b2t.

A queue in the style of 2b2t.
## EN

### Features
- Players stay connected but frozen.
- No movement and no interaction with the world.
- Black screen and hidden HUD while in queue.
- Frozen players cannot be hit and cannot hit others.
- Queue position is shown in chat.
- When an active player leaves, the first queued player is unfrozen.
- Command: /queue

### Install
1. Put the lua_queue_freeze folder into mods/
2. Add load_mod_lua_queue_freeze = true to world.mt
3. Recommended in minetest.conf: disable_anticheat = true
4. Restart the server.

### Settings
In init.lua:
- max_slots — max active players (default 30)

## RU

### Возможности
- Игрок остаётся на сервере, но заморожен.
- Не может двигаться и взаимодействовать с миром.
- Пока стоит в очереди: чёрный экран и скрытый HUD.
- Замороженного нельзя ударить, и он сам никого не бьёт.
- Позиция в очереди пишется в чат.
- Когда активный игрок выходит, первый из очереди размораживается.
- Команда: /queue

### Установка
1. Положи папку lua_queue_freeze в mods/
2. В world.mt добавь load_mod_lua_queue_freeze = true
3. Желательно в minetest.conf: disable_anticheat = true
4. Перезапусти сервер.

### Настройки
В init.lua:
- max_slots — максимум активных игроков (по умолчанию 30)

## License
MIT

### AI
Created with the help of AI

Сделано с помощью ИИ
