-----------------------------------------------------------------------------------------------------------------------------------------
-- alfa_advanced_store · chamadas da NUI, comandos e início
-----------------------------------------------------------------------------------------------------------------------------------------
-- qualquer jogador (cada função confere a permissão na loja)
local Public = {
    ["shop:open"] = Shop.open,
    ["shop:checkout"] = Shop.checkout,
    ["shop:leaveQueue"] = function(source) return Shop.leaveQueue(source) end,
    ["shop:sell"] = Shop.sell,
    ["shop:buyShop"] = Shop.buyShop,
    ["payment:respond"] = Shop.paymentRespond,
    ["pos:open"] = Shop.posOpen,
    ["pos:close"] = function(source) return Shop.posClose(source) end,
    ["pos:data"] = function(source) return Shop.posData(source) end,
    ["pos:can"] = function(source, id, data)
        local shop = S.Shops[tonumber(data.shopId) or -1]
        return S.ok({ sell = shop ~= nil and shop.pos.enabled and S.can(shop, id, source, "sell") or false })
    end,
    ["pos:charge"] = Shop.posCharge,
    ["pos:release"] = Shop.posRelease,
    ["manage:list"] = function(source, id) return S.ok({ shops = S.list(Manage.list(source, id)) }) end,
    ["manage:data"] = Manage.data,
    ["manage:setPrice"] = Manage.setPrice,
    ["manage:setPromo"] = Manage.setPromo,
    ["manage:order"] = Manage.order,
    ["manage:cancelOrder"] = Manage.cancelOrder,
    ["manage:hire"] = Manage.hire,
    ["manage:updateEmployee"] = Manage.updateEmployee,
    ["manage:fire"] = Manage.fire,
    ["manage:saveRoles"] = Manage.saveRoles,
    ["manage:setCommission"] = Manage.setCommission,
    ["manage:vault"] = Manage.vault,
    ["manage:giveBack"] = Manage.giveBack,
    ["manage:finance"] = Manage.finance,
    ["manage:startDelivery"] = Delivery.start,
    ["rob:start"] = Robbery.start,
    ["rob:finish"] = Robbery.finish,
    ["rob:cancel"] = function(source) return Robbery.cancel(source) end,
}

-- só staff
local Staff = {
    ["admin:data"] = Admin.data,
    ["admin:shop"] = Admin.shop,
    ["admin:save"] = Admin.save,
    ["admin:create"] = Admin.create,
    ["admin:delete"] = Admin.delete,
    ["admin:setOwner"] = Admin.setOwner,
    ["admin:position"] = function(source) return Admin.position(source) end,
    ["admin:logs"] = Admin.logs,
    ["admin:teleport"] = Admin.teleport,
    ["admin:saveSettings"] = Admin.saveSettings,
}

local busy = {}

RegisterNetEvent("alfa_advanced_store:call", function(requestId, name, data)
    local source = source
    local id = Bridge.getId(source)
    local handler = Public[name] or Staff[name]
    local result

    if not S.Ready then
        result = S.fail(L("loading"))
    elseif not handler or not id then
        result = S.fail(L("invalid_action"))
    elseif Staff[name] and not S.isAdmin(source, id) then
        result = S.fail(L("no_permission"))
    elseif busy[source] and name ~= "payment:respond" and name ~= "pos:can" then
        result = S.fail(L("wait"))
    else
        local lock = name ~= "pos:can"
        if lock then busy[source] = true end
        local ok, response = pcall(handler, source, id, type(data) == "table" and data or {})
        if lock then busy[source] = nil end
        if ok then
            result = response
        else
            print(("[alfa_advanced_store] erro em %s: %s"):format(name, response))
            result = S.fail(L("server_error"))
        end
    end

    TriggerClientEvent("alfa_advanced_store:reply", source, requestId, result)
end)

AddEventHandler("playerDropped", function()
    local source = source
    Shop.dropped(source)
    Delivery.dropped(source)
    S.Robbing[source] = nil
    S.Pending[source] = nil
    busy[source] = nil
end)

local function ui() return { locale = LocaleUi(), currency = Config.Currency, brand = Config.Brand } end

RegisterCommand(Config.AdminCommand, function(source)
    if source == 0 then return end
    local id = Bridge.getId(source)
    if not id or not S.isAdmin(source, id) then return end
    if not S.Ready then return S.notify(source, "error", L("loading")) end
    TriggerClientEvent("alfa_advanced_store:openAdmin", source, Admin.payload(id))
end)

RegisterCommand(Config.ManageCommand, function(source)
    if source == 0 then return end
    local id = Bridge.getId(source)
    if not id or not S.Ready then return end
    local list = Manage.list(source, id)
    if #list == 0 then return S.notify(source, "error", L("no_shops")) end
    TriggerClientEvent("alfa_advanced_store:openManage", source, { shops = S.list(list) })
end)

-----------------------------------------------------------------------------------------------------------------------------------------
-- INÍCIO
-----------------------------------------------------------------------------------------------------------------------------------------
local function sendState(source)
    TriggerClientEvent("alfa_advanced_store:ui", source, ui())
    TriggerClientEvent("alfa_advanced_store:world", source, S.worldData())
end

CreateThread(function()
    math.randomseed(os.time())
    for _, query in ipairs(S.Schema) do MySQL.query.await(query) end
    S.loadAll()
    S.Ready = true
    for _, player in ipairs(GetPlayers()) do sendState(tonumber(player)) end
    local count = 0
    for _ in pairs(S.Shops) do count = count + 1 end
    print(("[alfa_advanced_store] pronto. %d loja(s)."):format(count))
end)

Bridge.onPlayerLoaded(function(source)
    if S.Ready and source then sendState(source) end
end)

RegisterNetEvent("alfa_advanced_store:requestState", function()
    local source = source
    if S.Ready then sendState(source) end
end)
