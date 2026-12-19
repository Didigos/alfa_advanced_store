-----------------------------------------------------------------------------------------------------------------------------------------
-- alfa_advanced_store · loja do cliente, pedido de pagamento do caixa e caixa (PDV)
-----------------------------------------------------------------------------------------------------------------------------------------
ShopClient = {}

local function fail(result)
    Store.alert("error", type(result) == "table" and result.message or L("no_response"))
end

function ShopClient.open(shopId, locationId, register)
    if Store.open then return end
    local result = Store.call("shop:open", { shopId = shopId, location = locationId, register = register })
    if type(result) ~= "table" or not result.success then return fail(result) end
    Store.show("shop", result.shop)
end

RegisterNetEvent("alfa_advanced_store:openShop", function(view)
    if Store.open then return end
    Store.show("shop", view)
end)

-- o caixa cobrou: aparece o pedido de pagamento por cima de tudo
RegisterNetEvent("alfa_advanced_store:paymentRequest", function(data)
    if Store.open ~= "shop" then Store.open = "payment" end
    Store.focus(true)
    Store.nui("payment", data)
end)

RegisterNUICallback("paymentDone", function(_, cb)
    if Store.open == "payment" then
        Store.open = nil
        Store.focus(false)
    end
    cb({ success = true })
end)

-----------------------------------------------------------------------------------------------------------------------------------------
-- CAIXA (PDV)
-----------------------------------------------------------------------------------------------------------------------------------------
function ShopClient.openPos(shopId, locationId, register)
    if Store.open then return end
    local result = Store.call("pos:open", { shopId = shopId, location = locationId, register = register })
    if type(result) ~= "table" or not result.success then return fail(result) end
    Store.show("pos", result.pos)
end

RegisterNetEvent("alfa_advanced_store:queue", function(list)
    Store.nui("posQueue", list)
end)

RegisterNetEvent("alfa_advanced_store:posUpdate", function(pos)
    if pos then Store.nui("posData", pos) end
end)

RegisterNetEvent("alfa_advanced_store:posClosed", function()
    if Store.open == "pos" then
        Store.open = nil
        Store.focus(false)
        Store.nui("close", true)
    end
end)

-----------------------------------------------------------------------------------------------------------------------------------------
-- TABLET DO DONO
-----------------------------------------------------------------------------------------------------------------------------------------
RegisterNetEvent("alfa_advanced_store:openManage", function(payload)
    if Store.open then return end
    Store.show("manage", payload)
end)
