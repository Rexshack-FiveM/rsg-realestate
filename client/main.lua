-- The estate agent job: the office, duty, the map and the panel. The other client files use the table R.
R = {
    player = GetResourceState('rsg-core') == 'started' and exports['rsg-core']:GetPlayerData() or nil,
    state = nil, -- the shift as the server sees it, or nil
}
local goalBlip, goalKey, zone, panelOn = nil, nil, nil, false

AddEventHandler('rsg-core:client:dataChanged', function(data) R.player = data end)

function R.notify(key, kind, ...) exports['rsg-core']:Notify({ description = L(key, ...), type = kind, icon = 'home' }) end

function R.help(key, ...)
    BeginTextCommandDisplayHelp('STRING')
    AddTextComponentSubstringPlayerName(L(key, ...))
    EndTextCommandDisplayHelp(0, false, true, -1)
end

function R.request(name, ...)
    local res = Callback.await(name, ...)
    if not res or not res.ok then
        R.notify(res and res.err or 'err_generic', 'error', table.unpack(res and res.args or {}))
        return nil
    end
    return res
end

function R.task() return R.state and R.state.task end
function R.useTarget() return Config.UseTarget and GetResourceState('rsg-target') == 'started' end

local function vehicle(net)
    if net and NetworkDoesNetworkIdExist(net) then
        local veh = NetworkGetEntityFromNetworkId(net)
        if veh ~= 0 and DoesEntityExist(veh) then return veh end
    end
end

local function hired() return R.player ~= nil and type(R.player.jobs) == 'table' and R.player.jobs[Config.Job] ~= nil end
local function working() return R.player ~= nil and R.player.job ~= nil and R.player.job.name == Config.Job end

---------------------------------------------------------------- map
local function name(blip, text)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandSetBlipName(blip)
end

-- The one blip with a route. key tells the goals apart, so it is only made again when the goal changes.
local function goal(key, pos)
    if key == goalKey then return end
    if goalBlip and DoesBlipExist(goalBlip) then RemoveBlip(goalBlip) end
    goalKey, goalBlip = key, nil
    if not pos then return end
    goalBlip = AddBlipForCoord(pos.x, pos.y, pos.z)
    SetBlipSprite(goalBlip, 1)
    SetBlipColour(goalBlip, 5)
    SetBlipRoute(goalBlip, true)
    SetBlipRouteColour(goalBlip, 5)
    name(goalBlip, L('blip_client'))
end

---------------------------------------------------------------- panel
local function far(m) return m >= 1000 and ('%.1f km'):format(m / 1000) or ('%d m'):format(math.floor(m / 10 + 0.5) * 10) end

local function panel()
    local s, d = R.state, nil
    if s and not IsPauseMenuActive() then
        local t = s.task
        d = { action = 'panel', position = Config.PanelPosition, title = L('panel_title'), rows = {}, status = L('duty_wait') }
        if t then
            d.status = L(t.kind == 'request' and 'stage_help' or 'stage_' .. t.stage)
            d.rows[1] = { L('panel_client'), t.client }
            d.rows[2] = { L('panel_home'), t.name }
            if t.kind == 'request' or t.stage == 'goto' then
                d.rows[#d.rows + 1] = { L('panel_distance'), far(#(GetEntityCoords(PlayerPedId()) - vector3(t.door.x, t.door.y, t.door.z))) }
            end
            if t.kind == 'viewing' then
                if t.stage == 'tour' then d.rows[#d.rows + 1] = { L('panel_questions'), ('%d / %d'):format(t.asked, t.questions) } end
                d.rows[#d.rows + 1] = { L('panel_pay'), '$' .. t.pay }
            end
        end
        if s.waiting > 0 then d.hint = L('panel_waiting', s.waiting) else d.hint = L('panel_tablet', '/' .. Config.Tablet.command) end
        d.foot = { { L('panel_done'), tostring(s.done) }, { L('panel_total'), '$' .. s.total } }
    end
    if d then SendNUIMessage(d) elseif panelOn then SendNUIMessage({ action = 'hide' }) end
    panelOn = d ~= nil
end

CreateThread(function()
    while true do
        Wait(500)
        if R.state or panelOn then panel() end
    end
end)

RegisterNetEvent('rsg-realestate:client:duty', function(new)
    local car = R.state and vehicle(R.state.car)
    R.state = new
    if not new then
        R.closePage()
        if car and IsPedInVehicle(PlayerPedId(), car, false) then TaskLeaveVehicle(PlayerPedId(), car, 0) end
    end
    local t = R.task()
    if t and (t.kind == 'request' or t.stage == 'goto') then goal(t.id, t.door) else goal(nil) end
    R.taskChanged()
    panel()
end)

---------------------------------------------------------------- engine
-- Cars made by the server do not always start by themselves.
CreateThread(function()
    local tries = 0
    while true do
        local wait, veh = 500, R.state and vehicle(R.state.car)
        if veh and GetPedInVehicleSeat(veh, -1) == PlayerPedId() then
            wait = 200
            if GetIsVehicleEngineRunning(veh) then
                tries = 15 -- started; from now on the driver may switch it off
            elseif tries < 15 or IsControlPressed(0, 71) then -- 71: accelerate
                tries = tries + 1
                local fuel = tonumber(Entity(veh).state.fuel)
                if not (fuel and fuel <= 0) and GetVehicleEngineHealth(veh) > 0 then
                    SetVehicleNeedsToBeHotwired(veh, false)
                    SetVehicleUndriveable(veh, false)
                    SetVehicleEngineOn(veh, true, false, false)
                end
            end
        else
            tries = 0
        end
        Wait(wait)
    end
end)

---------------------------------------------------------------- the office
local function hire() R.request('hire') end
local function startDuty() R.request('start') end
local function endDuty() R.request('stop') end
local function newVehicle() R.request('vehicle') end
local function browse(view) pcall(function() exports['rsg-housing']:Open(view) end) end

local function removeZone()
    if zone and GetResourceState('rsg-target') == 'started' then exports['rsg-target']:removeZone(zone) end
    zone = nil
end

local function registerTarget()
    if not R.useTarget() then return end
    removeZone()
    local dist = Config.DoorDistance
    zone = exports['rsg-target']:addSphereZone({ coords = Config.Office, radius = 1.5, name = 'rsg-realestate:office', options = {
        { name = 'agent_homes', label = L('target_homes'), icon = 'fa-solid fa-building', distance = dist, onSelect = function() browse('homes') end },
        { name = 'agent_mine', label = L('target_mine'), icon = 'fa-solid fa-box-open', distance = dist, onSelect = function() browse('mine') end },
        { name = 'agent_hire', label = L('target_hire'), icon = 'fa-solid fa-briefcase', distance = dist, canInteract = function() return Config.OpenHiring and not hired() end, onSelect = hire },
        { name = 'agent_start', label = L('target_start'), icon = 'fa-solid fa-key', distance = dist, canInteract = function() return hired() and not R.state end, onSelect = startDuty },
        { name = 'agent_car', label = L('target_vehicle'), icon = 'fa-solid fa-car', distance = dist, canInteract = function() return R.state ~= nil end, onSelect = newVehicle },
        { name = 'agent_stop', label = L('target_stop'), icon = 'fa-solid fa-flag-checkered', distance = dist, canInteract = function() return R.state ~= nil end, onSelect = endDuty },
    } })
end
AddEventHandler('onClientResourceStart', function(res) if res == 'rsg-target' then zone = nil registerTarget() end end)

function R.marker(pos, size)
    DrawMarker(1, pos.x, pos.y, pos.z - 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, size, size, 0.6, 96, 165, 250, 140, false, false, 2, false, nil, nil, false)
end

CreateThread(function()
    if Config.Blip then
        local b = AddBlipForCoord(Config.Office.x, Config.Office.y, Config.Office.z)
        SetBlipSprite(b, Config.Blip.sprite)
        SetBlipColour(b, Config.Blip.colour)
        SetBlipScale(b, Config.Blip.scale)
        SetBlipAsShortRange(b, true)
        name(b, L('blip_office'))
    end
    local tries = 0
    while Config.UseTarget and GetResourceState('rsg-target') ~= 'started' and tries < 100 do Wait(100) tries = tries + 1 end
    if not zone then registerTarget() end
    while true do
        local wait, ped = 1000, PlayerPedId()
        local away = #(GetEntityCoords(ped) - Config.Office)
        if away < 20.0 and not IsPedInAnyVehicle(ped, false) and not IsEntityDead(ped) then
            wait = 0
            R.marker(Config.Office, 1.2)
            if not R.useTarget() and away < Config.DoorDistance and not IsNuiFocused() then
                R.help(R.state and 'prompt_on_duty' or working() and 'prompt_start' or hired() and 'err_switch' or 'prompt_hire')
                if IsControlJustPressed(0, 38) then CreateThread(R.state and newVehicle or hired() and startDuty or hire) end
                if IsControlJustPressed(0, 47) then browse('mine') end -- 47: G
            end
        end
        Wait(wait)
    end
end)

---------------------------------------------------------------- commands
if Config.DutyCommand then RegisterCommand(Config.DutyCommand, function() if R.state then endDuty() else startDuty() end end, false) end
if Config.DropCommand then RegisterCommand(Config.DropCommand, function() if R.state then R.request('drop') end end, false) end

exports('IsOnDuty', function() return R.state ~= nil end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    if goalBlip and DoesBlipExist(goalBlip) then RemoveBlip(goalBlip) end
    removeZone()
end)
