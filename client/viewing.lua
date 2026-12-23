-- The AI client: waits at the door, comes along inside and asks questions. The ped only exists in the agent's own game.
local ped, pedKey, making = nil, nil, false

local function remove()
    if ped and DoesEntityExist(ped) then
        if GetResourceState('rsg-target') == 'started' then exports['rsg-target']:removeLocalEntity(ped, { 'agent_client' }) end
        DeleteEntity(ped)
    end
    ped, pedKey = nil, nil
end

local function use()
    local t = R.task()
    if not t or t.kind ~= 'viewing' then return end
    if t.stage == 'goto' then R.request('begin') else R.talk() end
end

-- Puts the client at a point, a bit to the side or in front of it.
local function spawn(t, at, forward, side, key)
    making = true
    local model = joaat(t.model)
    RequestModel(model)
    local limit = GetGameTimer() + 8000
    while not HasModelLoaded(model) and GetGameTimer() < limit do Wait(0) end
    local now = R.task()
    if HasModelLoaded(model) and now and now.id == t.id and now.stage == t.stage then
        local a = math.rad(at.w)
        local x, y = at.x - math.sin(a) * forward + math.cos(a) * side, at.y + math.cos(a) * forward + math.sin(a) * side
        remove()
        ped = CreatePed(4, model, x, y, at.z - 1.0, (at.w + (forward > 0 and 180.0 or 0.0)) % 360.0, false, false)
        pedKey = key
        SetEntityInvincible(ped, true) -- a ped of this game only
        SetBlockingOfNonTemporaryEvents(ped, true)
        SetPedCanRagdoll(ped, false)
        if t.stage == 'goto' then
            FreezeEntityPosition(ped, true)
            TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_STAND_MOBILE', 0, true)
        else
            TaskFollowToOffsetOfEntity(ped, PlayerPedId(), 0.0, -1.2, 0.0, 1.0, -1, 1.2, true)
        end
        if R.useTarget() then
            exports['rsg-target']:addLocalEntity(ped, { { name = 'agent_client', label = L(t.stage == 'goto' and 'target_meet' or 'target_talk'), icon = 'fa-solid fa-comments', distance = 3.0, onSelect = use } })
        end
    end
    SetModelAsNoLongerNeeded(model)
    making = false
end

function R.taskChanged()
    local t = R.task()
    if not t or t.kind ~= 'viewing' or (pedKey and pedKey ~= t.id .. (t.stage == 'goto' and 'door' or 'home')) then remove() end
end

CreateThread(function()
    while true do
        local wait, t = 1000, R.task()
        if t and t.kind == 'viewing' and not making then
            local me = PlayerPedId()
            local pos = GetEntityCoords(me)
            local at = t.stage == 'goto' and t.door or t.spot
            local key = t.id .. (t.stage == 'goto' and 'door' or 'home')
            local away = #(pos - vector3(at.x, at.y, at.z))
            wait = 300
            if pedKey ~= key and away < 60.0 and IsScreenFadedIn() then
                if t.stage == 'goto' then spawn(t, at, 0.0, 1.4, key) else spawn(t, at, 2.0, 0.0, key) end
            elseif ped and DoesEntityExist(ped) and pedKey == key then
                local gap = #(pos - GetEntityCoords(ped))
                if t.stage == 'goto' and away > 80.0 then remove()
                elseif gap < 2.5 and not R.useTarget() and not IsPedInAnyVehicle(me, false) and not IsNuiFocused() then
                    wait = 0
                    R.help(t.stage == 'goto' and 'prompt_meet' or 'prompt_talk')
                    if IsControlJustPressed(0, 38) then CreateThread(use) end
                end
            end
        end
        Wait(wait)
    end
end)

AddEventHandler('onResourceStop', function(res) if res == GetCurrentResourceName() then remove() end end)
