-- lua_queue_freeze: 2b2t-style join queue for Luanti
-- lua_queue_freeze: очередь на вход в стиле 2b2t для Luanti

-- Max active (non-frozen) players / Максимум активных (не замороженных) игроков
local max_slots = 30

-- Queue of player names / Очередь имён игроков
local queue = {}

-- Frozen state: frozen[name] = true / Состояние заморозки
local frozen = {}

-- Saved data per player / Сохранённые данные игроков
local saved = {}
local hud_ids = {}

-- Check if player is frozen / Проверка, заморожен ли игрок
local function is_frozen(name)
    return frozen[name] == true
end

-- Count active (not frozen) players / Считаем только активных игроков
local function count_active_players()
    local count = 0
    for _, player in ipairs(minetest.get_connected_players()) do
        if not is_frozen(player:get_player_name()) then
            count = count + 1
        end
    end
    return count
end

-- Add fullscreen black HUD overlay / Добавить чёрный экран на весь экран
local function add_black_screen(player)
    local name = player:get_player_name()
    local id = player:hud_add({
        hud_elem_type = "image",
        position = {x = 0.5, y = 0.5},
        offset = {x = 0, y = 0},
        text = "blank.png^[colorize:#000000:255",
        scale = {x = -100, y = -100},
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

-- Remove black HUD overlay and restore default flags / Убрать чёрный экран и вернуть HUD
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

    saved[name] = {
        armor = player:get_armor_groups(),
    }

    -- Remove interact priv / Забираем право interact
    local privs = minetest.get_player_privs(name)
    privs.interact = nil
    minetest.set_player_privs(name, privs)

    -- Stop movement / Останавливаем движение
    player:set_physics_override({speed = 0, jump = 0, gravity = 0})
    player:set_velocity({x = 0, y = 0, z = 0})
    player:set_acceleration({x = 0, y = 0, z = 0})

    -- Immortal: no damage / Неуязвимость
    player:set_armor_groups({immortal = 1})

    add_black_screen(player)
end

-- Reset player to default state and unfreeze / Вернуть игрока в дефолтное состояние и разморозить
local function unfreeze_player(player)
    local name = player:get_player_name()
    if not frozen[name] then return end
    frozen[name] = nil

    -- Restore default physics / Возвращаем стандартную физику
    player:set_physics_override({speed = 1, jump = 1, gravity = 1})
    player:set_velocity({x = 0, y = 0, z = 0})
    player:set_acceleration({x = 0, y = 0, z = 0})

    -- Restore default armor groups / Возвращаем стандартную броню (обычный урон)
    player:set_armor_groups({fleshy = 100})

    -- Restore interact priv / Возвращаем право interact
    local privs = minetest.get_player_privs(name)
    privs.interact = true
    minetest.set_player_privs(name, privs)

    -- Full health and breath, like a fresh join / Полное здоровье и воздух, как при первом входе
    local props = player:get_properties() or {}
    player:set_hp(props.hp_max or 20)
    if player.set_breath then
        player:set_breath(props.breath_max or 10)
    end

    -- Remove black screen and restore HUD flags / Убираем чёрный экран и возвращаем HUD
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
    minetest.after(0, process_queue)
end)

-- Cancel punches involving frozen players / Отменяем удары, если цель или бьющий заморожены
minetest.register_on_punchplayer(function(player, hitter)
    local name = player:get_player_name()
    if is_frozen(name) then
        return true
    end
    if hitter and hitter:is_player() then
        if is_frozen(hitter:get_player_name()) then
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
    return hp_change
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