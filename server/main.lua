-- The estate agent job: duty, the company car and pay. The server owns every client, price and deal; the clients only show them.
R = {
    core = exports['rsg-core'],
    duty = {},      -- [src] = the agent's shift
    requests = {},  -- [src of the buyer] = a player who wants a home
}
local core, duty = R.core, R.duty
local busy, startedAt, vehicleAt = {}, {}, {} -- cleared on logout: Enhanced reuses server IDs
local helped = {} -- [agent citizenid .. customer citizenid] = os.time() of the last deal that gave reputation

function R.fail(err, ...) return { ok = false, err = err, args = select('#', ...) > 0 and { ... } or nil } end
local fail = R.fail
function R.notify(src, key, kind, icon, ...) core:Notify(src, { description = L(key, ...), type = kind, icon = icon or 'home' }) end
local notify = R.notify
function R.log(on, event, data) if on then core:Log('realestate', event, data) end end
local function exists(ent) return ent ~= nil and ent ~= 0 and DoesEntityExist(ent) end
local function remove(ent) if exists(ent) then DeleteEntity(ent) end end

function R.posOf(src)
    local ped = GetPlayerPed(src)
    if ped and ped ~= 0 then return GetEntityCoords(ped) end
end
local posOf = R.posOf

local function atOffice(src)
    local pos = posOf(src)
    return pos ~= nil and #(pos - Config.Office) <= Config.DoorDistance + 3.0
end

local function working(src)
    local job = core:GetJob(src)
    return type(job) == 'table' and job.name == Config.Job
end

-- An agent who can work: on duty, still working the job and not down.
function R.available(src) return duty[src] ~= nil and core:IsDead(src) == false and working(src) end

function R.agents(except)
    local list = {}
    for src in pairs(duty) do if src ~= except and R.available(src) then list[#list + 1] = src end end
    return list
end

function R.nameOf(src)
    local d = core:GetPlayerData(src)
    local ci = d and d.charinfo or {}
    local name = ('%s %s'):format(ci.firstname or '', ci.lastname or ''):gsub('^%s+', ''):gsub('%s+$', '')
    return name ~= '' and name or '-'
end

function R.housing() return GetResourceState('rsg-housing') == 'started' and exports['rsg-housing'] or nil end
function R.home(id)
    local h = R.housing()
    return h and h:GetHome(id) or nil
end

function R.flag(src, details)
    if GetResourceState('rsg-anticheat') == 'started' then exports['rsg-anticheat']:Flag(src, 'realestate', details, 2) end
end

-- Honest work: reputation through rsg-reputation when it runs. In its own thread, so the job never waits for it.
function R.reputation(src, kind)
    local rep = Config.Reputation
    local points = rep and rep[kind] or 0
    Employment.Work(src, Config.Job, points) -- counts for the weekly job report of rsg-jobcentre
    if points <= 0 or GetResourceState('rsg-reputation') ~= 'started' then return end
    CreateThread(function()
        local ok, err = pcall(function() exports['rsg-reputation']:Add(src, rep.track, points, 'job_realestate') end)
        if not ok then print(('^1[rsg-realestate] reputation failed: %s^0'):format(err)) end
    end)
end

-- Two friends cannot collect reputation by selling each other homes.
function R.mayRepute(src, customer)
    local now, keep = os.time(), Config.SameCustomerHours * 3600
    for k, at in pairs(helped) do if now - at >= keep then helped[k] = nil end end
    local key = ('%s|%s'):format(core:GetCitizenId(src), core:GetCitizenId(customer))
    if helped[key] then return false end
    helped[key] = now
    return true
end

function R.pay(src, s, sum, reason, key, ...)
    if sum > 0 and not core:AddMoney(src, Config.PayTo, sum, reason) then
        sum = 0
        notify(src, 'err_generic', 'error')
    else
        notify(src, key, 'success', 'money', ...)
    end
    s.done, s.total = s.done + 1, s.total + sum
end

---------------------------------------------------------------- telling the agents
function R.send(src)
    local s = duty[src]
    if not s then return end
    local waiting = 0
    for buyer, r in pairs(R.requests) do if buyer ~= src and not r.agent then waiting = waiting + 1 end end
    local t = s.task
    TriggerClientEvent('rsg-realestate:client:duty', src, { waiting = waiting, done = s.done, total = s.total, car = s.net, task = t and {
        id = t.id, kind = t.kind, stage = t.stage, home = t.home, name = t.name, door = t.door, spot = t.spot, client = t.client, model = t.model, pay = t.pay,
        asked = t.asked, questions = t.kind == 'viewing' and Config.Viewings.Questions or nil } or nil })
end
function R.sendAll() for src in pairs(duty) do R.send(src) end end
function R.rest(s, seconds) s.nextAt = os.time() + seconds end
function R.between() return math.random(Config.Viewings.Next[1], Config.Viewings.Next[2]) end

---------------------------------------------------------------- the company car
local function giveVehicle(src, s)
    if vehicleAt[src] and os.time() - vehicleAt[src] < Config.VehicleCooldown then return 'err_vehicle_cooldown' end
    if exists(s.veh) then
        for seat = -1, 2 do if GetPedInVehicleSeat(s.veh, seat) ~= 0 then return 'err_vehicle_used' end end
        remove(s.veh)
        s.veh, s.net = nil, nil
        Wait(500)
    end
    local B = Config.Bay
    for _, v in ipairs(GetAllVehicles()) do
        if GetEntityRoutingBucket(v) == 0 and #(GetEntityCoords(v) - vector3(B.x, B.y, B.z)) < 3.0 then return 'err_bays' end
    end
    local veh = CreateVehicleServerSetter(joaat(Config.Vehicle.model), 'automobile', B.x, B.y, B.z, B.w)
    local tries = 0
    while not exists(veh) and tries < 40 do Wait(50) tries = tries + 1 end
    if not exists(veh) then return 'err_generic' end
    if duty[src] ~= s then remove(veh) return 'err_generic' end -- went off duty meanwhile
    SetVehicleNumberPlateText(veh, ('%s%04d'):format(Config.Vehicle.plate:sub(1, 4), math.random(0, 9999)))
    SetVehicleDoorsLocked(veh, 1)
    if GetResourceState('rsg-fuel') == 'started' then exports['rsg-fuel']:SetFuel(veh, Config.Vehicle.fuel)
    else Entity(veh).state:set('fuel', Config.Vehicle.fuel, true) end
    s.veh, s.net, vehicleAt[src] = veh, NetworkGetNetworkIdFromEntity(veh), os.time()
    R.send(src)
end

---------------------------------------------------------------- duty
-- One request at a time per player: some of the ones below wait.
function R.guarded(name, fn)
    Callback.register(name, function(src, ...)
        if busy[src] then return fail('err_generic') end
        busy[src] = true
        local ok, res = pcall(fn, src, ...)
        busy[src] = nil
        if not ok then print(('^1[rsg-realestate] %s failed: %s^0'):format(name, res)) return fail('err_generic') end
        return res
    end)
end
local guarded = R.guarded

-- For requests of an agent on duty: fn gets the shift as well.
function R.agent(name, fn)
    guarded(name, function(src, ...)
        if not R.available(src) then return fail('err_not_on_duty') end
        return fn(src, duty[src], ...)
    end)
end

-- now: the player is gone, so nobody has to get out of a car first.
local function endDuty(src, reason, now)
    local s = duty[src]
    if not s then return false end
    R.drop(src, s, 0)
    duty[src] = nil
    if now then
        remove(s.veh)
    else
        TriggerClientEvent('rsg-realestate:client:duty', src, nil)
        notify(src, reason, reason == 'duty_ended' and 'success' or 'warn')
        if s.done > 0 then notify(src, 'duty_summary', 'info', 'money', s.done, s.total) end
        SetTimeout(6000, function() remove(s.veh) end)
    end
    R.log(Config.LogDuty, 'duty', { src = src, title = 'Estate agent went off duty', level = 'info', fields = {
        { name = 'Clients', value = tostring(s.done) }, { name = 'Earned', value = '$' .. s.total },
        { name = 'Minutes', value = tostring((os.time() - s.started) // 60) }, { name = 'End', value = reason } } })
    return true
end

-- Takes the client away from an agent.
function R.drop(src, s, wait)
    local t = s.task
    if not t then return end
    s.task = nil
    R.rest(s, wait)
    if t.kind == 'request' then R.reopen(t.buyer) end
    R.sendAll()
end

guarded('hire', function(src)
    if not core:GetPlayerData(src) then return fail('err_generic') end
    if not Config.OpenHiring then return fail('err_closed') end
    if core:IsDead(src) or not atOffice(src) then return fail('err_office') end
    if core:HasJob(src, Config.Job) then return fail('err_switch') end
    if Employment.Apply(src, Config.Job) then return { ok = true } end -- rsg-jobcentre decides who gets the job
    if core:JobLimitReached(src, Config.Job) then return fail('err_limit') end
    if not core:SetJob(src, Config.Job, Config.Grade) then return fail('err_generic') end
    R.log(Config.LogHire, 'hire', { src = src, title = 'Hired as an estate agent', level = 'info' })
    notify(src, 'hired', 'success', 'briefcase')
    return { ok = true }
end)

guarded('start', function(src)
    if duty[src] then return fail('err_on_duty') end
    if core:IsDead(src) ~= false then return fail('err_generic') end
    if not working(src) then return fail(core:HasJob(src, Config.Job) and 'err_switch' or 'err_job') end
    if not atOffice(src) then return fail('err_office') end
    if not R.housing() then return fail('err_generic') end
    local now = os.time()
    if startedAt[src] and now - startedAt[src] < Config.StartCooldown then return fail('err_duty_cooldown') end
    startedAt[src] = now
    local s = { started = now, done = 0, total = 0, nextAt = now + Config.Viewings.First }
    duty[src] = s
    R.send(src)
    notify(src, 'duty_started', 'success')
    local err = giveVehicle(src, s) -- on duty with or without one
    if err and duty[src] == s then notify(src, err, 'warn') end
    return { ok = true }
end)

guarded('stop', function(src)
    if not endDuty(src, 'duty_ended') then return fail('err_not_on_duty') end
    return { ok = true }
end)

R.agent('vehicle', function(src, s)
    if not atOffice(src) then return fail('err_office') end
    local err = giveVehicle(src, s)
    if err then return fail(err) end
    notify(src, 'vehicle_ready', 'success')
    return { ok = true }
end)

R.agent('drop', function(src, s)
    if not s.task then return fail('err_no_client') end
    notify(src, 'client_dropped', 'info')
    R.drop(src, s, Config.CancelCooldown)
    return { ok = true }
end)

local function gone(src)
    endDuty(src, 'left', true)
    R.forgetBuyer(src)
    busy[src], startedAt[src], vehicleAt[src] = nil, nil, nil
end
AddEventHandler('playerDropped', function() gone(source) end)
AddEventHandler('rsg-core:server:playerUnloaded', function(src)
    gone(src)
    TriggerClientEvent('rsg-realestate:client:duty', src, nil)
end)
AddEventHandler('rsg-core:server:playerDied', function(src) endDuty(tonumber(src), 'duty_died') end)
AddEventHandler('rsg-core:server:jobChanged', function(src, new)
    if duty[src] and (type(new) ~= 'table' or new.name ~= Config.Job) then endDuty(src, 'duty_job') end
end)
AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, s in pairs(duty) do remove(s.veh) end
end)

exports('IsOnDuty', function(src) return duty[tonumber(src)] ~= nil end)
exports('AgentCount', function(except) return #R.agents(tonumber(except)) end)
