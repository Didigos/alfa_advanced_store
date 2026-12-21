-----------------------------------------------------------------------------------------------------------------------------------------
-- alfa_advanced_store · roubo (caixa registradora e cofre). Desligável loja por loja no painel da staff.
-----------------------------------------------------------------------------------------------------------------------------------------
Robbery = {}

-- cofre do local ou registradora número n (cada registradora tem o seu tempo de espera)
local function point(shop, locationId, kind, register)
    for _, loc in ipairs(shop.locations) do
        if loc.id == locationId then
            if kind == "safe" then return loc.safe, loc end
            return S.register(loc, register), loc
        end
    end
end

local function cooldownKey(shopId, locationId, kind, register)
    if kind == "safe" then return ("%s:%s:safe"):format(shopId, locationId) end
    return ("%s:%s:register%s"):format(shopId, locationId, register or 1)
end

function Robbery.start(source, id, data)
    local shop = S.Shops[tonumber(data.shopId) or -1]
    local kind = data.kind == "safe" and "safe" or "register"
    if not shop or not shop.active or not shop.robbery.enabled then return S.fail(L("cant_rob")) end
    local register = kind == "register" and (tonumber(data.register) or 1) or nil
    local spot = point(shop, tonumber(data.location), kind, register)
    if not spot then return S.fail(L("cant_rob")) end
    local me = S.coordsOf(source)
    if me and S.dist(me, spot) > 4.0 then return S.fail(L("too_far")) end
    if S.Robbing[source] then return S.fail(L("already_robbing")) end
    local key = cooldownKey(shop.id, tonumber(data.location), kind, register)
    local free = S.Cooldowns[key] or GetResourceKvpInt("cd:" .. key)
    if free > S.now() then return S.fail(L("rob_cooldown", math.ceil((free - S.now()) / 60))) end
    local police = Bridge.policeSources()
    if #police < shop.robbery.minPolice then return S.fail(L("rob_police", shop.robbery.minPolice)) end
    for _, hook in ipairs(Api.hooks.beforeRobbery) do
        local ok, allowed, message = pcall(hook, { source = source, id = id, shop = shop.id, kind = kind })
        if ok and allowed == false then return S.fail(message or L("blocked")) end
    end
    local time = kind == "safe" and shop.robbery.safeTime or shop.robbery.registerTime
    local until_ = S.now() + shop.robbery.cooldown * 60
    S.Cooldowns[key] = until_
    SetResourceKvpInt("cd:" .. key, until_)
    S.Robbing[source] = { shop = shop.id, location = tonumber(data.location), kind = kind, register = register, spot = spot, endsAt = S.now() + time, id = id }
    if shop.robbery.alert then
        pcall(Config.PoliceAlert, vector3(spot.x, spot.y, spot.z), { id = shop.id, name = shop.name }, kind, police)
        -- alarme do jogo tocando na loja (cada jogador por perto ouve)
        local alarm = S.cleanAlarm(shop.robbery.alarm)   -- som que saiu da lista volta para o padrão
        local sound = alarm.enabled and S.alarmById(alarm.sound)
        if sound then
            S.alarmSeq = (S.alarmSeq or 0) + 1
            S.Robbing[source].alarm = S.alarmSeq
            TriggerClientEvent("alfa_advanced_store:alarm", -1, {
                key = S.alarmSeq, x = spot.x, y = spot.y, z = spot.z, name = sound.name, ref = sound.ref, bank = sound.bank, file = sound.file, volume = sound.volume,
                duration = alarm.duration, range = alarm.range,
            })
        end
    end
    S.log(shop.id, "robbery", id, S.playerName(id), L("log_rob_start", kind == "safe" and L("safe") or L("register")))
    TriggerEvent("alfa_advanced_store:robbery", { shop = shop.id, source = source, id = id, kind = kind, register = register, stage = "start", coords = spot })
    return S.ok({ time = time, kind = kind })
end

function Robbery.finish(source, id)
    local rob = S.Robbing[source]
    S.Robbing[source] = nil
    if not rob then return S.fail(L("cant_rob")) end
    local shop = S.Shops[rob.shop]
    if not shop then return S.fail(L("cant_rob")) end
    local me = S.coordsOf(source)
    if S.now() < rob.endsAt - 1 or (me and S.dist(me, rob.spot) > 6.0) then return S.fail(L("rob_failed")) end
    local range = shop.robbery[rob.kind] or { 0, 0 }
    local amount = math.random(range[1], math.max(range[1], range[2]))
    if shop.robbery.takeVault and not S.isCity(shop) then
        amount = math.min(amount, shop.vault or 0)
        shop.vault = (shop.vault or 0) - amount
        S.touch(shop)
    end
    if amount > 0 then Bridge.pay(id, source, amount, "dirty") end
    S.log(shop.id, "robbery", id, S.playerName(id), L("log_rob_done", S.money(amount)))
    TriggerEvent("alfa_advanced_store:robbery", { shop = shop.id, source = source, id = id, kind = rob.kind, stage = "done", amount = amount })
    return S.ok({ amount = amount })
end

function Robbery.cancel(source)
    local rob = S.Robbing[source]
    if rob and rob.alarm then TriggerClientEvent("alfa_advanced_store:alarmStop", -1, rob.alarm) end
    S.Robbing[source] = nil
    return S.ok()
end
