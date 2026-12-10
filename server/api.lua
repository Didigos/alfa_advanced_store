-----------------------------------------------------------------------------------------------------------------------------------------
-- alfa_advanced_store · API para outros scripts (server)
-- exports["alfa_advanced_store"]:Nome(...)
-----------------------------------------------------------------------------------------------------------------------------------------
Api = { hooks = { beforeBuy = {}, beforeRobbery = {} } }

-- abre a loja para o jogador, sem conferir distância (ex: abrir pelo celular ou por um NPC de outro script)
exports("OpenShop", function(source, shopId, locationId)
    local shop = S.Shops[tonumber(shopId) or -1]
    local id = Bridge.getId(source)
    if not shop or not id then return false end
    local loc = locationId or (shop.locations[1] and shop.locations[1].id) or 1
    TriggerClientEvent("alfa_advanced_store:openShop", source, Shop.view(shop, source, id, loc))
    return true
end)

-- { id, name, model, owner = { kind, id/group, name }, vault, active }
exports("GetShop", function(shopId)
    local shop = S.Shops[tonumber(shopId) or -1]
    if not shop then return nil end
    return { id = shop.id, name = shop.name, model = shop.model, owner = S.copy(shop.owner), vault = shop.vault, active = shop.active, locations = S.copy(shop.locations) }
end)

exports("GetShops", function()
    local list = {}
    for _, shop in pairs(S.Shops) do list[#list + 1] = { id = shop.id, name = shop.name, model = shop.model, owner = S.copy(shop.owner), active = shop.active } end
    return list
end)

-- soma estoque (respeita o máximo). Devolve o estoque novo ou false
exports("AddStock", function(shopId, item, amount)
    local shop = S.Shops[tonumber(shopId) or -1]
    local product = shop and S.product(shop, item)
    if not product or product.max <= 0 then return false end
    product.stock = math.max(0, math.min(product.max, product.stock + math.floor(tonumber(amount) or 0)))
    Shop.updateEmpty(shop)
    S.touch(shop)
    return product.stock
end)

exports("SetPrice", function(shopId, item, price)
    local shop = S.Shops[tonumber(shopId) or -1]
    local product = shop and S.product(shop, item)
    price = math.floor(tonumber(price) or 0)
    if not product or price <= 0 then return false end
    product.price = price
    S.touch(shop)
    return true
end)

-- cargo do personagem na loja: "owner" | "manager" | "stock" | "cashier" | nil
exports("GetRole", function(shopId, id)
    local shop = S.Shops[tonumber(shopId) or -1]
    if not shop then return nil end
    return S.roleOf(shop, id, Bridge.getSource(id))
end)

exports("AddVault", function(shopId, amount)
    local shop = S.Shops[tonumber(shopId) or -1]
    if not shop then return false end
    shop.vault = math.max(0, (shop.vault or 0) + math.floor(tonumber(amount) or 0))
    S.touch(shop)
    return shop.vault
end)

-- ganchos: a função recebe um contexto e devolve false, "motivo" para bloquear
--   beforeBuy: { source, id, shop, lines, total, method }
--   beforeRobbery: { source, id, shop, kind }
exports("AddHook", function(name, fn)
    if not Api.hooks[name] or type(fn) ~= "function" then return false end
    table.insert(Api.hooks[name], fn)
    return true
end)

-- eventos (server): alfa_advanced_store:purchase, :sold, :restocked, :robbery, :ownerChanged
