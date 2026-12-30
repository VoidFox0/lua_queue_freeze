-- Lua_queue_freeze: 2b2t-style join queue for Luanti
-- Lua_queue_freeze: очередь на вход в стиле 2b2t для Luanti

-- Max active (non-frozen) players / Максимум активных (не замороженных) игроков
local max_slots = 30

-- Queue of player names / Очередь имён игроков
local queue = {}

-- Frozen state: frozen[name] = true / Состояние заморозки: frozen[name] = true
local frozen = {}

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

-- Freeze player / Заморозить игрока
local function freeze_player(player)
    local name = player:get_player_name()
    if frozen[name] then return end
    frozen[name] = true

    -- Remove interact priv so player cannot dig/place/use / Забираем interact, чтобы нельзя было копать и ставить блоки
    local privs = minetest.get_player_privs(name)
    privs.interact = nil
    minetest.set_player_privs(name, privs)

    -- Stop movement and jumping / Останавливаем движение и прыжки
    player:set_physics_override({speed = 0, jump = 0})
    player:set_velocity({x = 0, y = 0, z = 0})

    -- Keep resetting velocity to prevent sliding/anticheat rubberband / Постоянно сбрасываем скорость, чтобы игрока не тащило
    local function reset_velocity()
        if not frozen[name] then return end
        local p = minetest.get_player_by_name(name)
        if p then
            p:set_velocity({x = 0, y = 0, z = 0})
        end
        minetest.after(0.2, reset_velocity)
    end
    reset_velocity()
end

-- Unfreeze player / Разморозить игрока
local function unfreeze_player(player)
    local name = player:get_player_name()
    if not frozen[name] then return end
    frozen[name] = nil

    -- Restore normal movement / Возвращаем обычное движение
    player:set_physics_override({speed = 1, jump = 1})

    -- Restore interact priv / Возвращаем право interact
    local privs = minetest.get_player_privs(name)
    privs.interact = true
    minetest.set_player_privs(name, privs)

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
    process_queue()
end)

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