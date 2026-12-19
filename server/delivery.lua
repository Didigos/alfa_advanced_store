-----------------------------------------------------------------------------------------------------------------------------------------
-- alfa_advanced_store · missão de entrega (funcionário busca as caixas no atacadista com o próprio veículo e leva até a doca)
-----------------------------------------------------------------------------------------------------------------------------------------
Delivery = {}

local function dockOf(shop)
    for _, loc in ipairs(shop.locations) do
        if loc.dock then return loc.dock end
    end
    local first = shop.locations[1]
    return first and S.anchor(first) or nil
end

local function findOrder(shop, orderId)
    for _, order in ipairs(shop.orders) do
        if order.id == orderId then return order end
    end
end

local function release(mission, reason)
    local shop = S.Shops[mission.shop]
    local order = shop and findOrder(shop, mission.order)
    if order and order.status == "delivering" then
        order.status = "waiting"
        order.driver, order.driverName = nil, nil
        S.touch(shop)
    end
    if reason then S.log(mission.shop, "order", mission.id, mission.name, reason) end
end

function Delivery.start(source, id, data)
    local shop = S.Shops[tonumber(data.shopId) or -1]
    if not shop or S.isCity(shop) then return S.fail(L("shop_not_found")) end
    if not S.can(shop, id, source, "delivery") then return S.fail(L("no_permission")) end
    if S.Missions[source] then return S.fail(L("already_delivering")) end
    local order = findOrder(shop, data.orderId)
    if not order or order.mode ~= "mission" or order.status ~= "waiting" then return S.fail(L("order_taken")) end
    local dock = dockOf(shop)
    if not dock then return S.fail(L("no_dock")) end
    local crates = order.crates
    order.status = "delivering"
    order.driver, order.driverName = tostring(id), S.playerName(id)
    S.touch(shop)
    local mission = {
        shop = shop.id, order = order.id, id = id, name = order.driverName, crates = crates, delivered = 0, inVehicle = 0,
        phase = "load", phaseAt = S.now(), trip = 1,
        startedAt = S.now(), deadline = S.now() + (Config.MissionTime or 30) * 60, pay = (shop.restock.perCrate or 0) * crates,
    }
    S.Missions[source] = mission
    local w = Config.Wholesale
    local pile = w.pile or w.coords
    TriggerClientEvent("alfa_advanced_store:mission", source, {
        order = order.id, shopName = shop.name, crates = crates, pay = mission.pay, deadline = Config.MissionTime * 60,
        wholesale = { x = w.coords.x, y = w.coords.y, z = w.coords.z, h = w.coords.w, label = w.label },
        pile = { x = pile.x, y = pile.y, z = pile.z, h = pile.w },
        loadTime = w.loadTime or 8, dock = dock, prop = Config.CrateProp,
    })
    S.log(shop.id, "order", id, mission.name, L("log_mission_start", order.id))
    return S.ok()
end

local function nearWholesale(source)
    local me = S.coordsOf(source)
    local w = Config.Wholesale.pile or Config.Wholesale.coords
    return not me or S.dist(me, { x = w.x, y = w.y, z = w.z }) <= 60.0
end

-- quantas caixas cabem no veículo. Com Config.DeliveryVehicles.models preenchido, só os modelos da lista;
-- vazio, a capacidade vem da classe (o client manda, porque GetVehicleClass só existe no client)
local function capacityOf(vehicle, fromClient)
    local cfg = Config.DeliveryVehicles or {}
    if next(cfg.models or {}) then
        local hash = GetEntityModel(vehicle)
        for model, n in pairs(cfg.models) do
            if joaat(model) == hash then return tonumber(n) or 0 end
        end
        return 0
    end
    local kind = GetVehicleType and GetVehicleType(vehicle)
    if kind and kind ~= "automobile" and kind ~= "trailer" then return 0 end   -- moto, bicicleta, barco, aeronave, trem
    local max = 0
    for _, n in pairs(cfg.classes or {}) do max = math.max(max, tonumber(n) or 0) end
    return math.max(0, math.min(math.floor(tonumber(fromClient) or 0), max))
end

-- veículo que o jogador apontou: existe, é veículo e está perto dele
local function vehicleNear(source, netId, radius)
    if type(netId) ~= "number" then return nil end
    local vehicle = NetworkGetEntityFromNetworkId(netId)
    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) or GetEntityType(vehicle) ~= 2 then return nil end
    local me = S.coordsOf(source)
    if me then
        local v = GetEntityCoords(vehicle)
        if S.dist(me, { x = v.x, y = v.y, z = v.z }) > radius then return nil end
    end
    return vehicle
end

local function step(source, mission, name, extra)
    local data = { step = name, inVehicle = mission.inVehicle, delivered = mission.delivered, capacity = mission.capacity, vehicle = mission.vehicle, trip = mission.trip }
    for k, v in pairs(extra or {}) do data[k] = v end
    TriggerClientEvent("alfa_advanced_store:missionStep", source, data)
end

-- pode pôr caixa neste veículo? (devolve o veículo e a capacidade, ou nil e o motivo)
local function acceptVehicle(source, mission, netId, fromClient)
    local vehicle = vehicleNear(source, netId, 8.0)
    if not vehicle then return nil, L("vehicle_too_far") end
    if mission.inVehicle > 0 and mission.vehicle ~= netId then return nil, L("vehicle_other") end
    local capacity = capacityOf(vehicle, fromClient)
    if capacity <= 0 then return nil, L("vehicle_not_allowed") end
    return vehicle, capacity
end

-- carregamento rápido (Config.Wholesale.manualLoad = false): para o veículo no fornecedor e uma barra só
RegisterNetEvent("alfa_advanced_store:mission:loaded", function(netId, fromClient)
    local source = source
    local mission = S.Missions[source]
    if not mission or mission.phase ~= "load" or Config.Wholesale.manualLoad then return end
    if not nearWholesale(source) then return end
    if S.now() - mission.phaseAt < (Config.Wholesale.loadTime or 8) - 2 then return end
    local vehicle, capacity = acceptVehicle(source, mission, netId, fromClient)
    if not vehicle then
        S.notify(source, "error", capacity)
        return step(source, mission, "load", { reject = true })
    end
    mission.vehicle, mission.capacity = netId, capacity
    mission.inVehicle = math.min(capacity, mission.crates - mission.delivered)
    mission.phase = "drive"
    step(source, mission, "drive")
end)

-- carregamento manual: cada caixa posta no veículo
RegisterNetEvent("alfa_advanced_store:mission:loadCrate", function(netId, fromClient)
    local source = source
    local mission = S.Missions[source]
    if not mission or mission.phase ~= "load" or not Config.Wholesale.manualLoad then return end
    if not nearWholesale(source) then return end
    local now = GetGameTimer()
    if mission.lastLoad and now - mission.lastLoad < 1500 then return end   -- uma caixa por vez
    local vehicle, capacity = acceptVehicle(source, mission, netId, fromClient)
    if not vehicle then
        S.notify(source, "error", capacity)
        return step(source, mission, "load", { reject = true })
    end
    if mission.inVehicle >= capacity then return step(source, mission, "load", { reject = true }) end
    mission.lastLoad = now
    mission.vehicle, mission.capacity = netId, capacity
    mission.inVehicle = mission.inVehicle + 1
    local remaining = mission.crates - mission.delivered - mission.inVehicle
    if mission.inVehicle < capacity and remaining > 0 then return step(source, mission, "load") end
    mission.phase = "drive"
    step(source, mission, "drive")
end)

-- na doca: cada caixa tirada do veículo e colocada no chão
RegisterNetEvent("alfa_advanced_store:mission:crate", function()
    local source = source
    local mission = S.Missions[source]
    if not mission or mission.phase ~= "drive" or mission.inVehicle <= 0 then return end
    local shop = S.Shops[mission.shop]
    local dock = shop and dockOf(shop)
    local me = S.coordsOf(source)
    if not dock or (me and S.dist(me, dock) > 8.0) then return end
    if not vehicleNear(source, mission.vehicle, 45.0) then return S.notify(source, "error", L("vehicle_too_far")) end
    local now = GetGameTimer()
    if mission.lastCrate and now - mission.lastCrate < 1500 then return end   -- uma caixa por vez
    mission.lastCrate = now
    mission.delivered = mission.delivered + 1
    mission.inVehicle = mission.inVehicle - 1
    if mission.delivered < mission.crates then
        if mission.inVehicle > 0 then return step(source, mission, "unload") end
        -- o veículo esvaziou e ainda falta caixa: volta ao fornecedor
        mission.phase, mission.phaseAt, mission.trip = "load", S.now(), mission.trip + 1
        S.notify(source, "info", L("delivery_next_trip", mission.crates - mission.delivered))
        return step(source, mission, "next")
    end
    -- terminou
    S.Missions[source] = nil
    local order = findOrder(shop, mission.order)
    if order then
        order.driver, order.driverName = mission.id, mission.name
        Manage.deliver(shop, order)
    end
    local pay = math.min(mission.pay, shop.vault or 0)
    if pay > 0 then
        shop.vault = shop.vault - pay
        Bridge.pay(mission.id, source, pay, "bank")
        S.touch(shop)
    end
    S.notify(source, "success", L("delivery_done", S.money(pay)))
    TriggerClientEvent("alfa_advanced_store:missionStep", source, { step = "done", pay = pay })
end)

local function cancel(source, reason)
    local mission = S.Missions[source]
    if not mission then return end
    S.Missions[source] = nil
    release(mission, reason)
    TriggerClientEvent("alfa_advanced_store:missionStep", source, { step = "cancel" })
end

-- o veículo com as caixas foi destruído (o client avisa) ou sumiu (o servidor confere): as caixas se perdem
local function lost(source, mission)
    S.notify(source, "error", L("delivery_lost"))
    cancel(source, L("log_mission_lost", mission.order))
end

RegisterNetEvent("alfa_advanced_store:mission:lost", function()
    local source = source
    local mission = S.Missions[source]
    if mission and mission.inVehicle > 0 then lost(source, mission) end
end)

RegisterNetEvent("alfa_advanced_store:mission:cancel", function()
    local source = source
    local mission = S.Missions[source]
    if mission then cancel(source, L("log_mission_cancel", mission.order)) end
end)

CreateThread(function()
    while true do
        Wait(10000)
        local now = S.now()
        for source, mission in pairs(S.Missions) do
            if now > mission.deadline then
                S.notify(source, "error", L("delivery_late"))
                cancel(source, L("log_mission_late", mission.order))
            elseif mission.inVehicle > 0 and mission.vehicle then
                local vehicle = NetworkGetEntityFromNetworkId(mission.vehicle)
                if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then lost(source, mission) end
            end
        end
    end
end)

function Delivery.dropped(source)
    local mission = S.Missions[source]
    if mission then cancel(source, L("log_mission_cancel", mission.order)) end
end
