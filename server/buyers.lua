-- Players who want a home: their requests, viewings with the agent and the deal. The buyer always has to say yes on their own screen.
local core, fail, notify, requests = R.core, R.fail, R.notify, R.requests
local asks = {}      -- [src] = a question of an agent that waits for an answer
local askedAt = {}   -- [src] = os.time() of the last request
local nextId = 0

local function newId() nextId = nextId + 1 return nextId end
R.newId = newId

local function openSign(buyer, r, key)
    requests[buyer] = nil
    local h = R.housing()
    if h then h:OpenSign(buyer, r.home) end
    notify(buyer, key, 'info')
    R.sendAll()
end

-- The agent is no longer helping: another one can, or the sign sells.
function R.reopen(buyer)
    local r = requests[buyer]
    if not r then return end
    r.agent, r.at = nil, os.time()
    if #R.agents(buyer) == 0 then openSign(buyer, r, 'sign_open') else notify(buyer, 'agent_gone', 'warn') end
end

local function closeRequest(buyer)
    local r = requests[buyer]
    if not r then return end
    requests[buyer] = nil
    local s = r.agent and R.duty[r.agent]
    if s and s.task and s.task.kind == 'request' and s.task.buyer == buyer then
        s.task = nil
        R.rest(s, R.between())
    end
    R.sendAll()
end

function R.forgetBuyer(src)
    local r = requests[src]
    if r and r.agent then notify(r.agent, 'client_gone', 'warn') end
    closeRequest(src)
    asks[src], askedAt[src] = nil, nil
end

-- Called by rsg-housing, which has checked the player and the home.
exports('Request', function(src, id)
    src = tonumber(src)
    local h, now = R.home(id), os.time()
    if not h then return false, 'err_generic' end
    if requests[src] then return false, 'err_asked' end
    if askedAt[src] and now - askedAt[src] < Config.RequestCooldown then return false, 'err_asked' end
    local agents = R.agents(src)
    if #agents == 0 then return false, 'err_no_agent' end
    askedAt[src] = now
    requests[src] = { id = newId(), home = id, name = h.name, client = R.nameOf(src), at = now }
    for _, agent in ipairs(agents) do notify(agent, 'new_request', 'info', 'phone', requests[src].client, h.name) end
    R.sendAll()
    return true
end)

CreateThread(function()
    while true do
        Wait(2000)
        local now = os.time()
        for buyer, r in pairs(requests) do
            if not r.agent and (now - r.at >= Config.AnswerSeconds or #R.agents(buyer) == 0) then openSign(buyer, r, 'sign_open')
            elseif r.agent and now - r.at >= Config.HelpSeconds then
                local agent = r.agent
                closeRequest(buyer)
                openSign(buyer, r, 'sign_open')
                notify(agent, 'client_gone', 'warn')
            end
        end
        for src, a in pairs(asks) do
            if now > a.till then
                asks[src] = nil
                TriggerClientEvent('rsg-realestate:client:ask', src, nil)
                if R.duty[a.agent] then notify(a.agent, 'no_answer', 'warn') end
            end
        end
    end
end)

R.agent('accept', function(src, s, id)
    if s.task and (s.task.kind ~= 'viewing' or s.task.stage ~= 'goto') then return fail('err_has_client') end
    for buyer, r in pairs(requests) do
        if r.id == id and buyer ~= src then
            if r.agent then return fail('err_request_taken') end
            local h = R.home(r.home)
            if not h then return fail('err_generic') end
            r.agent, r.at = src, os.time()
            s.task = { id = newId(), kind = 'request', stage = 'help', buyer = buyer, client = r.client, home = r.home, name = h.name, door = h.door }
            notify(buyer, 'agent_coming', 'success', nil, R.nameOf(src))
            R.sendAll()
            return { ok = true, msg = 'request_yours' }
        end
    end
    return fail('err_client_gone')
end)

---------------------------------------------------------------- the tablet
local function close(a, b, limit)
    local p, q = R.posOf(a), R.posOf(b)
    return p ~= nil and q ~= nil and GetPlayerRoutingBucket(a) == GetPlayerRoutingBucket(b) and #(p - q) <= limit
end

local function people(src)
    local list = {}
    for _, p in ipairs(GetPlayers()) do
        p = tonumber(p)
        if p ~= src and core:GetCitizenId(p) and close(src, p, Config.PersonDistance) then list[#list + 1] = { id = p, name = R.nameOf(p) } end
    end
    return list
end

R.agent('tablet', function(src, s)
    local h = R.housing()
    if not h then return fail('err_generic') end
    local out = { ok = true, homes = {}, requests = {}, people = people(src), range = Config.PriceRange, commission = Config.Commission, home = s.task and s.task.home or nil }
    for _, o in ipairs(h:GetHomes()) do if o.status ~= 'taken' then out.homes[#out.homes + 1] = o end end
    for buyer, r in pairs(requests) do
        if buyer ~= src and (not r.agent or r.agent == src) then
            out.requests[#out.requests + 1] = { id = r.id, client = r.client, name = r.name, home = r.home, mine = r.agent == src }
        end
    end
    table.sort(out.requests, function(a, b) return a.id < b.id end)
    return out
end)

-- What a home costs through an agent, or nil when it cannot be sold that way.
local function priceOf(h, kind, percent)
    percent = math.tointeger(percent)
    if not h or h.status == 'taken' then return nil end
    if h.status == 'listed' then return kind == 'buy' and h.price or nil end
    if not percent or percent < Config.PriceRange.min or percent > Config.PriceRange.max then return nil end
    if kind == 'buy' then return math.floor(h.price * percent / 100) end
    if kind == 'rent' then return math.floor(h.rent * percent / 100) end
end

local function ask(src, target, data)
    if asks[target] then return fail('err_person_busy') end
    data.agent, data.till, data.id = src, os.time() + Config.AskSeconds, newId()
    asks[target] = data
    TriggerClientEvent('rsg-realestate:client:ask', target, { id = data.id, kind = data.kind, deal = data.deal, home = data.name, price = data.price, mortgage = data.mortgage, agent = R.nameOf(src), seconds = Config.AskSeconds })
    return { ok = true, msg = 'asked' }
end

local function person(src, target)
    target = math.tointeger(target)
    if not target or target == src or not core:GetCitizenId(target) or core:IsDead(target) ~= false or not close(src, target, Config.PersonDistance + 2.0) then return nil end
    return target
end

R.agent('offer', function(src, _, target, id, kind, percent)
    target = person(src, target)
    if not target then return fail('err_person') end
    local h = R.home(id)
    local price = priceOf(h, kind, percent)
    if not price then return fail('err_price') end
    if h.seller == core:GetCitizenId(target) then return fail('err_person') end
    local mortgage -- the buyer can choose one instead of paying at once
    if kind == 'buy' and h.status == 'free' then
        local ok, q = pcall(function() return R.housing():Quote(core:GetCitizenId(target), price) end)
        mortgage = ok and q or nil
        if not person(src, target) then return fail('err_person') end
    end
    return ask(src, target, { mortgage = mortgage, kind = 'deal', deal = kind, home = id, name = h.name, price = price, listed = h.status == 'listed' })
end)

local function atDoor(src, h)
    local pos = R.posOf(src)
    return pos ~= nil and GetPlayerRoutingBucket(src) == 0 and #(pos - vector3(h.door.x, h.door.y, h.door.z)) <= 10.0
end

R.agent('show', function(src, _, target, id)
    target = person(src, target)
    if not target then return fail('err_person') end
    local h = R.home(id)
    if not h or h.status == 'taken' then return fail('err_taken') end
    if not atDoor(src, h) or not atDoor(target, h) then return fail('err_at_door') end
    return ask(src, target, { kind = 'show', home = id, name = h.name })
end)

local function deal(src, a, term)
    local agent, s = a.agent, R.duty[a.agent]
    local h = R.home(a.home)
    if not h or (h.status == 'listed') ~= a.listed or h.status == 'taken' or (a.listed and h.price ~= a.price) then return fail('err_taken') end
    local rate = a.deal == 'rent' and Config.Commission.rent or Config.Commission.sale
    local sum = math.floor(a.price * rate / 100)
    local max = Config.Commission.max or 0
    if max > 0 then sum = math.min(sum, math.floor(max)) end
    local ok, err = R.housing():Deal(src, a.home, term and 'mortgage' or a.deal, a.price, sum, term)
    if not ok then
        notify(agent, 'deal_failed', 'warn')
        return fail(err == 'err_limit' and 'err_too_many' or err, term and a.mortgage.deposit or a.price) -- err_limit is about jobs here
    end
    R.pay(agent, s, sum, a.listed and 'transfer:commission' or 'job:realestate', 'commission', sum)
    if R.mayRepute(agent, src) then R.reputation(agent, 'deal') end
    closeRequest(src)
    R.send(agent)
    R.log(Config.LogDeals, 'deal', { src = agent, target = src, title = a.deal == 'rent' and 'Home rented out' or term and 'Home sold with a mortgage' or 'Home sold by an agent', level = 'success', fields = {
        { name = 'Home', value = a.name }, { name = 'Price', value = '$' .. a.price }, { name = 'Commission', value = '$' .. sum } } })
    return { ok = true }
end

R.guarded('answer', function(src, id, yes, term)
    local a = asks[src]
    if not a or a.id ~= id then return fail('err_too_late') end
    asks[src] = nil
    if yes ~= true then
        if R.duty[a.agent] then notify(a.agent, 'said_no', 'info') end
        return { ok = true }
    end
    if core:IsDead(src) ~= false or not R.available(a.agent) or not close(src, a.agent, Config.PersonDistance + 4.0) then return fail('err_agent_far') end
    if a.kind == 'deal' then
        if term ~= nil and not (a.mortgage and math.type(term) == 'integer' and a.mortgage.terms[term]) then return fail('err_generic') end
        return deal(src, a, term)
    end
    local h = R.home(a.home)
    if not h or not atDoor(src, h) or not atDoor(a.agent, h) then return fail('err_agent_far') end
    local housing = R.housing()
    if not housing:Show(a.agent, a.home, Config.ViewingMinutes) then return fail('err_generic') end
    if not housing:Show(src, a.home, Config.ViewingMinutes) then
        housing:Leave(a.agent)
        return fail('err_generic')
    end
    return { ok = true }
end)
