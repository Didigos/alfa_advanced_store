-----------------------------------------------------------------------------------------------------------------------------------------
-- alfa_advanced_store · client: ponte com a NUI e chamadas ao servidor
-----------------------------------------------------------------------------------------------------------------------------------------
Store = {
    open = nil,     -- "shop" | "pos" | "manage" | "admin" | "payment" | nil
    ui = nil,       -- idioma, moeda e marca
}

function Store.nui(action, payload)
    SendNUIMessage({ Action = "alfa/store:" .. action, Payload = payload })
end

function Store.focus(value)
    SetNuiFocus(value, value)
    SetNuiFocusKeepInput(false)
end

local pending, nextRequest = {}, 0

function Store.call(name, data)
    nextRequest = nextRequest + 1
    local requestId = nextRequest
    local p = promise.new()
    pending[requestId] = p
    TriggerServerEvent("alfa_advanced_store:call", requestId, name, data or {})
    SetTimeout(15000, function()
        if pending[requestId] then
            pending[requestId] = nil
            p:resolve({ success = false, message = L("no_response") })
        end
    end)
    return Citizen.Await(p)
end

RegisterNetEvent("alfa_advanced_store:reply", function(requestId, result)
    local p = pending[requestId]
    if not p then return end
    pending[requestId] = nil
    p:resolve(result)
end)

RegisterNetEvent("alfa_advanced_store:ui", function(ui)
    Store.ui = ui
    Store.nui("ui", ui)
end)

CreateThread(function()
    Wait(1500)
    TriggerServerEvent("alfa_advanced_store:requestState")
end)

-- abre uma tela da NUI
function Store.show(kind, payload)
    Store.open = kind
    Store.focus(true)
    Store.nui("open", { screen = kind, data = payload })
end

function Store.hide()
    if Store.open == "pos" then Store.call("pos:close", {}) end
    Store.open = nil
    Store.focus(false)
    Store.nui("close", true)
end

-----------------------------------------------------------------------------------------------------------------------------------------
-- NUI CALLBACKS
-----------------------------------------------------------------------------------------------------------------------------------------
RegisterNUICallback("close", function(_, cb)
    local was = Store.open
    Store.open = nil
    Store.focus(false)
    if was == "pos" then Store.call("pos:close", {}) end
    if was == "shop" then Store.call("shop:leaveQueue", {}) end
    cb({ success = true })
end)

-- toda ação da tela passa por aqui; o servidor confere permissão e distância
RegisterNUICallback("call", function(data, cb)
    local name = type(data) == "table" and tostring(data.name or "") or ""
    if name:sub(1, 6) == "admin:" and Store.open ~= "admin" then return cb({ success = false }) end
    local result = Store.call(name, type(data.data) == "table" and data.data or {})
    cb(result or false)
    if type(result) == "table" and result.success then Store.afterCall(name, result) end
end)

-- algumas ações mudam o jogo depois de dar certo
function Store.afterCall(name, result)
    if name == "manage:startDelivery" then
        Store.open = nil
        Store.focus(false)
        Store.nui("close", true)
    end
end

-- tecla de fechar dentro da NUI é tratada no React (Esc); aqui só garante que o foco não prende
AddEventHandler("onResourceStop", function(resource)
    if resource == GetCurrentResourceName() and Store.open then Store.focus(false) end
end)

function Store.notify(kind, text)
    Store.nui("toast", { kind = kind, text = text })
end

-- aviso fora da NUI (sem tela aberta): notificação da base
function Store.alert(kind, text)
    if Store.open then return Store.notify(kind, text) end
    local function on(res) return GetResourceState(res) == "started" end
    if on("qbx_core") then
        exports.qbx_core:Notify(text, kind == "info" and "inform" or kind)
    elseif on("qb-core") then
        TriggerEvent("QBCore:Notify", text, kind == "info" and "primary" or kind)
    elseif on("es_extended") then
        TriggerEvent("esx:showNotification", text)
    elseif on("vrp") then
        local colors = { success = "verde", error = "vermelho", info = "azul", warning = "amarelo" }
        TriggerEvent("Notify", colors[kind] or "azul", text, 5000)
    else
        BeginTextCommandThefeedPost("STRING")
        AddTextComponentSubstringPlayerName(text)
        EndTextCommandThefeedPostTicker(false, false)
    end
end
