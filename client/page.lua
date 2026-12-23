-- The windows: the agent's tablet, the talk with an AI client, and the question a buyer has to answer. The page only asks; the server checks everything.
local open = nil -- 'tablet', 'talk' or 'ask'
local GENERIC = { ok = false, err = 'err_generic' }

local function show(view, data)
    open = view
    SetNuiFocus(true, true)
    SetNuiFocusKeepInput(true)
    SendNUIMessage({ action = 'open', view = view, data = data, labels = LocaleTable() })
    CreateThread(function()
        while open == view do
            DisableAllControlActions(0)
            EnableControlAction(0, 249, true) -- push to talk
            if IsEntityDead(PlayerPedId()) then R.closePage() end
            Wait(0)
        end
    end)
end

function R.closePage()
    if not open then return end
    open = nil
    SetNuiFocusKeepInput(false)
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end

local function blocked() return open ~= nil or IsPauseMenuActive() or IsNuiFocused() or IsEntityDead(PlayerPedId()) end

local function tablet()
    if not R.state or blocked() then return end
    local data = R.request('tablet')
    if data and R.state and not blocked() then show('tablet', data) end
end

function R.talk()
    if blocked() then return end
    local data = R.request('talk')
    if data and not blocked() then show('talk', data) end
end

-- A question of an agent: shown as soon as nothing else is open, nil when it is too late.
local waiting
RegisterNetEvent('rsg-realestate:client:ask', function(data)
    waiting = data
    if not data then
        if open == 'ask' then R.closePage() end
        return
    end
    R.notify('ask_notice', 'info', data.agent)
    while waiting == data and blocked() do Wait(250) end
    if waiting == data then show('ask', data) end
end)

RegisterNUICallback('close', function(_, cb)
    cb({ ok = true })
    local asked = open == 'ask' and waiting
    R.closePage()
    if asked then -- closing the window means no
        waiting = nil
        Callback.await('answer', asked.id, false)
    end
end)

RegisterNUICallback('answer', function(data, cb)
    cb({ ok = true })
    if open ~= 'ask' or not waiting then return end
    local id = waiting.id
    waiting = nil
    R.closePage()
    R.request('answer', id, type(data) == 'table' and data.yes == true, type(data) == 'table' and data.term or nil)
end)

local ASKS = { tablet = {}, accept = { 'id' }, offer = { 'target', 'home', 'kind', 'percent' }, show = { 'target', 'home' }, drop = {}, reply = { 'n', 'choice' }, quote = { 'percent' } }
for name, fields in pairs(ASKS) do
    RegisterNUICallback(name, function(data, cb)
        if not open or type(data) ~= 'table' then return cb(GENERIC) end
        cb(Callback.await(name, data[fields[1]], data[fields[2]], data[fields[3]], data[fields[4]]) or GENERIC)
    end)
end

RegisterCommand(Config.Tablet.command, function()
    if open == 'tablet' then return R.closePage() end
    if IsNuiFocused() then return end
    if not R.state then
        if R.player and R.player.job and R.player.job.name == Config.Job then R.notify('err_not_on_duty', 'warn') end
        return
    end
    tablet()
end, false)
RegisterKeyMapping(Config.Tablet.command, L('key_tablet'), 'keyboard', Config.Tablet.key or '')

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() and open then
        SetNuiFocusKeepInput(false)
        SetNuiFocus(false, false)
    end
end)
