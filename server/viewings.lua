-- AI clients: they wait at a free home, ask questions about it and may take it when the answers and the price are right.
local core, fail, notify = R.core, R.fail, R.notify
local V = Config.Viewings

local function pick(list) return list[math.random(#list)] end
local function round(n, to) return math.floor(n / to + 0.5) * to end

-- The answers to choose from: the right one and two others, in random order. Returns the list and the place of the right one.
local function options(right, others)
    local list, seen = { right }, { [right] = true }
    while #list < 3 and #others > 0 do
        local v = table.remove(others, math.random(#others))
        if not seen[v] then seen[v] = true list[#list + 1] = v end
    end
    for i = #list, 2, -1 do local j = math.random(i) list[i], list[j] = list[j], list[i] end
    for i, v in ipairs(list) do if v == right then return list, i end end
end

function R.questions(h)
    local price, rent = h.price, h.rent
    local all = {
        { kind = 'garage', right = h.garage, others = { 1, 2, 4, 6, 8, 10, 12 } },
        { kind = 'storage', right = h.weight, others = { 60, 80, 120, 150, 200, 250, 350, 500 } },
        { kind = 'price', right = price, others = { round(price * 0.8, 100), round(price * 0.9, 100), round(price * 1.1, 100), round(price * 1.25, 100) } },
        { kind = 'rent', right = rent, others = { round(rent * 0.8, 5), round(rent * 0.9, 5), round(rent * 1.1, 5), round(rent * 1.25, 5) } },
    }
    local out = {}
    while #out < V.Questions and #all > 0 do
        local q = table.remove(all, math.random(#all))
        local list, at = options(q.right, q.others)
        out[#out + 1] = { kind = q.kind, options = list, right = at }
    end
    return out
end

local function flat(a, b) return #(vector2(a.x, a.y) - vector2(b.x, b.y)) end

local function newViewing(src, s)
    local pos, near = R.posOf(src), {}
    if not pos or GetPlayerRoutingBucket(src) ~= 0 then return R.rest(s, 10) end
    for _, o in ipairs(R.housing():GetHomes()) do
        local d = flat(pos, o)
        if o.status == 'free' and o.id ~= s.last and d >= V.Distance.min and d <= V.Distance.max then near[#near + 1] = o.id end
    end
    if #near == 0 then return R.rest(s, 60) end
    local id = pick(near)
    local h, sex = R.home(id), pick({ 'm', 'f' })
    local km = flat(pos, h.door) / 1000
    s.last = id
    s.task = { id = R.newId(), kind = 'viewing', stage = 'goto', home = id, name = h.name, door = h.door, spot = h.spot, model = pick(V.Models[sex]),
        client = ('%s %s'):format(pick(V.Names[sex]), pick(V.Names.last)), from = pos, km = km, at = os.time(), asked = 0, right = 0, tries = V.Tries,
        questions = R.questions(h), roll = math.random(100), pay = math.floor(Economy.Price('fare', math.floor(V.Pay.base + V.Pay.perKm * km))) }
    R.send(src)
    notify(src, 'viewing_new', 'info', nil, s.task.client, h.name)
end

function R.tickViewings()
    local now = os.time()
    for src, s in pairs(R.duty) do
        local t = s.task
        if not R.available(src) then -- waiting
        elseif t and t.kind == 'viewing' and t.stage == 'goto' then
            local h = R.home(t.home)
            if now - t.at > V.Timeout or not h or h.status ~= 'free' then
                notify(src, 'client_gone', 'warn')
                R.drop(src, s, R.between())
            end
        elseif not t and V.Enabled and now >= s.nextAt and R.housing() then newViewing(src, s) end
    end
end

CreateThread(function()
    while true do
        Wait(1000)
        local ok, err = pcall(R.tickViewings)
        if not ok then print(('^1[rsg-realestate] viewings failed: %s^0'):format(err)) end
    end
end)

local function viewing(name, fn)
    R.agent(name, function(src, s, ...)
        local t = s.task
        if not t or t.kind ~= 'viewing' then return fail('err_no_client') end
        return fn(src, s, t, ...)
    end)
end

-- Meets the client at the door and goes in.
viewing('begin', function(src, s, t)
    if t.stage ~= 'goto' then return fail('err_generic') end
    local pos, door = R.posOf(src), vector3(t.door.x, t.door.y, t.door.z)
    if not pos or #(pos - door) > 7.0 then return fail('err_at_door') end
    if GetVehiclePedIsIn(GetPlayerPed(src), false) ~= 0 then return fail('err_foot') end
    if flat(t.from, door) / math.max(1, os.time() - t.at) > Config.MaxSpeed then
        R.flag(src, 'arrived at a client too fast')
        R.drop(src, s, Config.CancelCooldown)
        return fail('err_client_gone')
    end
    if not R.housing():Show(src, t.home, Config.ViewingMinutes) then return fail('err_taken') end
    t.stage = 'tour'
    R.send(src)
    return { ok = true }
end)

-- What the client says next: a question, or what they think of the price.
local function nextLine(t)
    local q = t.questions[t.asked + 1]
    if q then return { ok = true, client = t.client, kind = q.kind, options = q.options, n = t.asked + 1, of = #t.questions } end
    local h, list = R.home(t.home), {}
    if not h or h.status ~= 'free' then return fail('err_taken') end
    for percent in pairs(V.Bonus) do list[#list + 1] = percent end
    table.sort(list, function(a, b) return a > b end)
    local offers = {}
    for _, p in ipairs(list) do if p < (t.last or 1000) then offers[#offers + 1] = { percent = p, price = math.floor(h.price * p / 100) } end end
    return { ok = true, client = t.client, kind = 'offer', offers = offers, tries = t.tries, mood = t.right == #t.questions and 'good' or t.right > 0 and 'fair' or 'poor' }
end

local function there(src, t) return (t.stage == 'tour' or t.stage == 'offer') and R.housing():GetHomeOf(src) == t.home end

viewing('talk', function(src, _, t)
    if not there(src, t) then return fail('err_generic') end
    return nextLine(t)
end)

viewing('reply', function(src, _, t, n, choice)
    if not there(src, t) or t.stage ~= 'tour' or n ~= t.asked + 1 then return fail('err_generic') end
    local q = t.questions[n]
    local right = choice == q.right
    t.asked, t.right = n, t.right + (right and 1 or 0)
    if t.asked >= #t.questions then t.stage = 'offer' end
    R.send(src)
    local line = nextLine(t)
    line.said = right and 'client_right' or 'client_wrong'
    return line
end)

local function finish(src, s, t, percent)
    s.task = nil -- before paying, so one client can never be paid twice
    R.rest(s, R.between())
    local sum = t.pay + (percent and V.Bonus[percent] or 0)
    R.pay(src, s, sum, 'job:realestate', percent and 'client_took' or 'client_left', sum)
    R.reputation(src, percent and 'deal' or 'viewing')
    R.send(src)
    R.log(Config.LogViewings, 'viewing', { src = src, title = percent and 'Client took a home' or 'Client saw a home', level = 'info', fields = {
        { name = 'Home', value = t.name }, { name = 'Right answers', value = tostring(t.right) }, { name = 'Paid', value = '$' .. sum } } })
end

viewing('quote', function(src, s, t, percent)
    if not there(src, t) or t.stage ~= 'offer' then return fail('err_generic') end
    if not V.Bonus[percent] or percent >= (t.last or 1000) then return fail('err_price') end
    t.last, t.tries = percent, t.tries - 1
    if t.roll <= V.Chance[percent] + V.Right * t.right then
        finish(src, s, t, percent)
        return { ok = true, done = true }
    end
    local line = nextLine(t)
    if t.tries <= 0 or not line.ok or #line.offers == 0 then
        finish(src, s, t)
        return { ok = true, done = true }
    end
    line.said = 'client_too_much'
    return line
end)

-- Walked out on the client.
AddEventHandler('rsg-housing:server:left', function(src, home)
    local s = R.duty[src]
    local t = s and s.task
    if t and t.kind == 'viewing' and t.stage ~= 'goto' and t.home == home then
        notify(src, 'client_gone', 'warn')
        R.drop(src, s, Config.CancelCooldown)
    end
end)
