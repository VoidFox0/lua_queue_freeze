-- lua_queue_freeze: 2b2t-style join queue for Luanti
-- lua_queue_freeze: очередь на вход в стиле 2b2t для Luanti

-- Max active (non-frozen) players / Максимум активных (не замороженных) игроков
local max_slots = 30

-- Queue of player names / Очередь имён игроков
local queue = {}

-- Frozen state: frozen[name] = true / Состояние заморозки: frozen[name] = true
local frozen = {}

-- Saved data per player / Сохранённые данные по игрокам
local saved = {}       -- [name] = { armor = ..., pos = ..., hud = ... }
local hud_ids = {}     -- [name] = id чёрного экрана

-- Check if player is frozen / Проверка, заморожен ли игрок
local function is_frozen(name)
    return frozen[name] == true
end

-- Count only active (not frozen) players / Считаем только активных (не замороженных) игроков
local function count_active_players()
    local count = 0
    for _, player in ipairs(minetest.get_connected_players()) do
        local name = player:get_player_name()
        if not is_frozen(name) then
            count = count + 1
        end
    end
    return count
end

-- Add fullscreen black HUD / Добавить чёрный экран на весь экран
local function add_black_screen(player)
    local name = player:get_player_name()
    local id = player:hud_add({
        hud_elem_type = "image",
        position = {x = 0.5, y = 0.5},
        offset = {x = 0, y = 0},
        text = "blank.png^[colorize:#000000:255",
        scale = {x = 4000, y = 4000},
        alignment = {x = 0, y = 0},
        z_index = 1000,
    })
    hud_ids[name] = id

    -- Hide default HUD elements / Скрываем стандартные элементы HUD
    player:hud_set_flags({
        hotbar = false,
        healthbar = false,
        crosshair = false,
        wielditem = false,
        breathbar = false,
        minimap = false,
        basic_debug = false,
    })
end

-- Remove black HUD / Убрать чёрный экран
local function remove_black_screen(player)
    local name = player:get_player_name()
    if hud_ids[name] then
        player:hud_remove(hud_ids[name])
        hud_ids[name] = nil
    end
    player:hud_set_flags({
        hotbar = true,
        healthbar = true,
        crosshair = true,
        wielditem = true,
        breathbar = true,
        minimap = true,
        basic_debug = true,
    })
end

-- Freeze player / Заморозить игрока
local function freeze_player(player)
    local name = player:get_player_name()
    if frozen[name] then return end
    frozen[name] = true

    -- Save current state / Сохраняем текущее состояние
    saved[name] = {
        armor = player:get_armor_groups(),
        pos = player:get_pos(),
    }

    -- Remove interact priv / Забираем право interact
    local privs = minetest.get_player_privs(name)
    privs.interact = nil
    minetest.set_player_privs(name, privs)

    -- Stop movement, jumping and gravity / Останавливаем движение, прыжки и гравитацию
    player:set_physics_override({speed = 0, jump = 0, gravity = 0})
    player:set_velocity({x = 0, y = 0, z = 0})
    player:set_acceleration({x = 0, y = 0, z = 0})

    -- Immortal: no damage / Неуязвимость: никакого урона
    player:set_armor_groups({immortal = 1})

    -- Hide world rendering / Скрываем отрисовку мира
    player:set_sky({
        type = "plain",
        base_color = "#000000",
        clouds = false,
        sun = false,
        moon = false,
        stars = false,
    })
    player:set_fog({
        fog_distance = 0,
        fog_start = 0,
        fog_color = "#000000",
    })
    player:set_clouds({
        density = 0,
        color = "#000000",
    })
    add_black_screen(player)

    -- Force position and velocity every 0.2s / Принудительно держим позицию и скорость каждые 0.2с
    local function keep_frozen()
        if not frozen[name] then return end
        local p = minetest.get_player_by_name(name)
        if p and saved[name] then
            p:set_velocity({x = 0, y = 0, z = 0})
            p:set_acceleration({x = 0, y = 0, z = 0})
            p:set_pos(saved[name].pos)
        end
        minetest.after(0.2, keep_frozen)
    end
    keep_frozen()
end

-- Unfreeze player / Разморозить игрока
local function unfreeze_player(player)
    local name = player:get_player_name()
    if not frozen[name] then return end
    frozen[name] = nil

    -- Restore physics / Возвращаем физику
    player:set_physics_override({speed = 1, jump = 1, gravity = 1})

    -- Restore armor groups / Возвращаем группу брони
    local armor = saved[name] and saved[name].armor or {fleshy = 100}
    player:set_armor_groups(armor)

    -- Restore interact priv / Возвращаем право interact
    local privs = minetest.get_player_privs(name)
    privs.interact = true
    minetest.set_player_privs(name, privs)

    -- Restore sky, fog, clouds / Возвращаем небо, туман и облака
    player:set_sky({type = "regular"})
    player:set_fog({})
    player:set_clouds({})

    remove_black_screen(player)
    saved[name] = nil

    minetest.chat_send_player(name, "Вы вышли из очереди. Добро пожаловать! / You left the queue. Welcome!")
end

-- Get player's position in queue / Получить позицию игрока в очереди
local function queue_position(name)
    for i, n in ipairs(queue) do
        if n == name then return i end
    end
    return nil
end

-- Remove player from queue / Удалить игрока из очереди
local function remove_from_queue(name)
    for i = #queue, 1, -1 do
        if queue[i] == name then
            table.remove(queue, i)
            return
        end
    end
end

-- Let next queued player in if a slot is free / Пустить следующего из очереди, если есть свободный слот
local function process_queue()
    while #queue > 0 and count_active_players() < max_slots do
        local name = table.remove(queue, 1)
        local player = minetest.get_player_by_name(name)
        if player and is_frozen(name) then
            unfreeze_player(player)
        end
    end
end

-- When player joins / При входе игрока
minetest.register_on_joinplayer(function(player)
    local name = player:get_player_name()
    local active = count_active_players()

    -- If active slots exceeded or someone is already waiting / Если активных больше лимита или очередь не пуста
    if active > max_slots or #queue > 0 then
        table.insert(queue, name)
        freeze_player(player)

        local pos = #queue
        minetest.chat_send_player(
            name,
            "Сервер полон. Вы в очереди. Позиция: " .. pos ..
            " / Server is full. You are in queue. Position: " .. pos
        )

        -- Periodic queue position update in chat / Периодическое обновление позиции в чате
        local function update_position()
            if not is_frozen(name) then return end
            local p = queue_position(name)
            if p then
                minetest.chat_send_player(
                    name,
                    "Ваша позиция в очереди: " .. p .. " / Your queue position: " .. p
                )
                minetest.after(10, update_position)
            end
        end
        minetest.after(10, update_position)
    end
end)

-- When player leaves / При выходе игрока
minetest.register_on_leaveplayer(function(player)
    local name = player:get_player_name()
    remove_from_queue(name)
    frozen[name] = nil
    hud_ids[name] = nil
    saved[name] = nil
    -- Delay queue processing slightly so the leaving player is fully gone / Небольшая задержка, чтобы выходящий игрок успел отключиться
    minetest.after(0, process_queue)
end)

-- Cancel punches involving frozen players / Отменяем удары, если цель или бьющий заморожены
minetest.register_on_punchplayer(function(player, hitter)
    local name = player:get_player_name()
    if is_frozen(name) then
        return true
    end
    if hitter and hitter:is_player() then
        local hitter_name = hitter:get_player_name()
        if is_frozen(hitter_name) then
            return true
        end
    end
    return false
end)

-- Cancel any HP changes for frozen players / Отменяем любые изменения HP у замороженных
minetest.register_on_player_hpchange(function(player, hp_change, reason)
    if is_frozen(player:get_player_name()) then
        return 0
    end
end, true)

-- Periodic queue check every second / Проверка очереди раз в секунду
minetest.after(1, function()
    local function tick()
        process_queue()
        minetest.after(1, tick)
    end
    tick()
end)

-- Chat command: /queue / Команда чата: /queue
minetest.register_chatcommand("queue", {
    description = "Show current queue / Показать текущую очередь",
    func = function()
        local lines = {"Очередь / Queue:"}
        if #queue == 0 then
            table.insert(lines, "пусто / empty")
        else
            for i, n in ipairs(queue) do
                table.insert(lines, i .. ". " .. n)
            end
        end
        return true, table.concat(lines, "\n")
    end,
})