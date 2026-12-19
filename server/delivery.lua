-----------------------------------------------------------------------------------------------------------------------------------------
-- alfa_advanced_store · missão de entrega (funcionário busca o caminhão no atacadista e leva as caixas até a doca)
-----------------------------------------------------------------------------------------------------------------------------------------
Delivery = {}

local function truckFor(crates)
    local list = Config.Trucks or {}
    for _, truck in ipairs(list) do
        if truck.crates >= crates then return truck end
    end
    return list[#list]
end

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
    local truck = truckFor(order.crates)
    local crates = math.min(order.crates, truck and truck.crates or order.crates)
    order.status = "delivering"
    order.driver, order.driverName = tostring(id), S.playerName(id)
    S.touch(shop)
    local mission = {
        shop = shop.id, order = order.id, id = id, name = order.driverName, crates = crates, delivered = 0, loaded = false,
        startedAt = S.now(), deadline = S.now() + (Config.MissionTime or 30) * 60, pay = (shop.restock.perCrate or 0) * crates,
    }
    S.Missions[source] = mission
    local w = Config.Wholesale
    TriggerClientEvent("alfa_advanced_store:mission", source, {
        order = order.id, shopName = shop.name, crates = crates, pay = mission.pay, deadline = Config.MissionTime * 60,
        wholesale = { x = w.coords.x, y = w.coords.y, z = w.coords.z, h = w.coords.w, label = w.label },
        spawn = { x = w.spawn.x, y = w.spawn.y, z = w.spawn.z, h = w.spawn.w },
        truck = truck and truck.model or "speedo", loadTime = w.loadTime or 8, dock = dock, prop = Config.CrateProp,
    })
    S.log(shop.id, "order", id, mission.name, L("log_mission_start", order.id))
    return S.ok()
end

local function nearWholesale(source)
    local me = S.coordsOf(source)
    local w = Config.Wholesale.coords
    return not me or S.dist(me, { x = w.x, y = w.y, z = w.z }) <= 60.0
end

-- caminhão criado pelo client: libera o motor (nation-garages desliga veículo sem state.unlocked) e chama o gancho da config
RegisterNetEvent("alfa_advanced_store:mission:truck", function(netId)
    local source = source
    local mission = S.Missions[source]
    if not mission or type(netId) ~= "number" then return end
    if mission.truckUnlocked and mission.truckUnlocked >= 3 then return end   -- no máximo 3 caminhões por entrega
    local vehicle = NetworkGetEntityFromNetworkId(netId)
    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) or GetEntityType(vehicle) ~= 2 then return end
    if NetworkGetEntityOwner(vehicle) ~= source then return end
    if not nearWholesale(source) then return end
    mission.truckUnlocked = (mission.truckUnlocked or 0) + 1
    Entity(vehicle).state:set("unlocked", true, true)
    if Config.OnTruckSpawn then
        local ok, err = pcall(Config.OnTruckSpawn, source, vehicle, GetVehicleNumberPlateText(vehicle))
        if not ok then print(("[alfa_advanced_store] Config.OnTruckSpawn: %s"):format(err)) end
    end
end)

-- carregamento rápido (Config.Wholesale.manualLoad = false): uma barra só
RegisterNetEvent("alfa_advanced_store:mission:loaded", function()
    local source = source
    local mission = S.Missions[source]
    if not mission or mission.loaded or Config.Wholesale.manualLoad then return end
    if not nearWholesale(source) then return end
    if S.now() - mission.startedAt < (Config.Wholesale.loadTime or 8) - 2 then return end
    mission.loaded = true
    TriggerClientEvent("alfa_advanced_store:missionStep", source, { step = "drive" })
end)

-- carregamento manual: cada caixa posta no caminhão
RegisterNetEvent("alfa_advanced_store:mission:loadCrate", function()
    local source = source
    local mission = S.Missions[source]
    if not mission or mission.loaded or not Config.Wholesale.manualLoad then return end
    if not nearWholesale(source) then return end
    local now = GetGameTimer()
    if mission.lastLoad and now - mission.lastLoad < 1500 then return end   -- uma caixa por vez
    mission.lastLoad = now
    mission.loadedCrates = (mission.loadedCrates or 0) + 1
    if mission.loadedCrates < mission.crates then
        TriggerClientEvent("alfa_advanced_store:missionStep", source, { step = "load", loaded = mission.loadedCrates })
        return
    end
    mission.loaded = true
    TriggerClientEvent("alfa_advanced_store:missionStep", source, { step = "drive" })
end)

RegisterNetEvent("alfa_advanced_store:mission:crate", function()
    local source = source
    local mission = S.Missions[source]
    if not mission or not mission.loaded then return end
    local shop = S.Shops[mission.shop]
    local dock = shop and dockOf(shop)
    local me = S.coordsOf(source)
    if not dock or (me and S.dist(me, dock) > 8.0) then return end
    local now = GetGameTimer()
    if mission.lastCrate and now - mission.lastCrate < 1500 then return end   -- uma caixa por vez
    mission.lastCrate = now
    mission.delivered = mission.delivered + 1
    if mission.delivered < mission.crates then
        TriggerClientEvent("alfa_advanced_store:missionStep", source, { step = "unload", delivered = mission.delivered })
        return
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
            end
        end
    end
end)

function Delivery.dropped(source)
    local mission = S.Missions[source]
    if mission then cancel(source, L("log_mission_cancel", mission.order)) end
end
