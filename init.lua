-- lua_queue_freeze: 2b2t-style join queue for Luanti
-- lua_queue_freeze: очередь на вход в стиле 2b2t для Luanti

local max_slots = 30
local queue = {}
local frozen = {}
local saved = {}
local hud_ids = {}

local function is_frozen(name)
    return frozen[name] == true
end

local function count_active_players()
    local count = 0
    for _, player in ipairs(minetest.get_connected_players()) do
        if not is_frozen(player:get_player_name()) then
            count = count + 1
        end
    end
    return count
end

local function add_black_screen(player)
    local name = player:get_player_name()
    local id = player:hud_add({
        hud_elem_type = "image",
        position = {x = 0.5, y = 0.5},
        offset = {x = 0, y = 0},
        text = "blank.png^[colorize:#000000:255",
        scale = {x = -100, y = -100}, -- процент от размера экрана
        alignment = {x = 0, y = 0},
        z_index = 1000,
    })
    hud_ids[name] = id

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

local function freeze_player(player)
    local name = player:get_player_name()
    if frozen[name] then return end
    frozen[name] = true

    saved[name] = {
        armor = player:get_armor_groups(),
    }

    local privs = minetest.get_player_privs(name)
    privs.interact = nil
    minetest.set_player_privs(name, privs)

    player:set_physics_override({speed = 0, jump = 0, gravity = 0})
    player:set_velocity({x = 0, y = 0, z = 0})
    player:set_acceleration({x = 0, y = 0, z = 0})
    player:set_armor_groups({immortal = 1})

    add_black_screen(player)
end

local function unfreeze_player(player)
    local name = player:get_player_name()
    if not frozen[name] then return end
    frozen[name] = nil

    player:set_physics_override({speed = 1, jump = 1, gravity = 1})
    local armor = saved[name] and saved[name].armor or {fleshy = 100}
    player:set_armor_groups(armor)

    local privs = minetest.get_player_privs(name)
    privs.interact = true
    minetest.set_player_privs(name, privs)

    remove_black_screen(player)
    saved[name] = nil

    minetest.chat_send_player(name, "Вы вышли из очереди. Добро пожаловать! / You left the queue. Welcome!")
end

local function queue_position(name)
    for i, n in ipairs(queue) do
        if n == name then return i end
    end
    return nil
end

local function remove_from_queue(name)
    for i = #queue, 1, -1 do
        if queue[i] == name then
            table.remove(queue, i)
            return
        end
    end
end

local function process_queue()
    while #queue > 0 and count_active_players() < max_slots do
        local name = table.remove(queue, 1)
        local player = minetest.get_player_by_name(name)
        if player and is_frozen(name) then
            unfreeze_player(player)
        end
    end
end

minetest.register_on_joinplayer(function(player)
    local name = player:get_player_name()
    local active = count_active_players()

    if active > max_slots or #queue > 0 then
        table.insert(queue, name)
        freeze_player(player)

        local pos = #queue
        minetest.chat_send_player(
            name,
            "Сервер полон. Вы в очереди. Позиция: " .. pos ..
            " / Server is full. You are in queue. Position: " .. pos
        )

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

minetest.register_on_leaveplayer(function(player)
    local name = player:get_player_name()
    remove_from_queue(name)
    frozen[name] = nil
    hud_ids[name] = nil
    saved[name] = nil
    minetest.after(0, process_queue)
end)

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

minetest.register_on_player_hpchange(function(player, hp_change, reason)
    if is_frozen(player:get_player_name()) then
        return 0
    end
end, true)

minetest.after(1, function()
    local function tick()
        process_queue()
        minetest.after(1, tick)
    end
    tick()
end)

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