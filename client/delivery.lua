-----------------------------------------------------------------------------------------------------------------------------------------
-- alfa_advanced_store · missão de entrega
--   fornecedor -> leva as caixas da pilha até o porta-malas do próprio veículo (ou barra rápida com o veículo parado no ponto)
--   -> dirige até a doca -> tira caixa por caixa do veículo e coloca na doca -> se faltar caixa, volta ao fornecedor
-----------------------------------------------------------------------------------------------------------------------------------------
Delivery = {
    mission = nil, step = nil, vehicle = nil, crate = nil, blip = nil, carrying = false, prompting = false,
    delivered = 0, inVehicle = 0, capacity = 0, trip = 1, busy = false, pile = {}, docked = {},
}

local function hud()
    local m = Delivery.mission
    if not m then return Store.nui("mission", false) end
    Store.nui("mission", {
        order = m.order, shopName = m.shopName, crates = m.crates, delivered = Delivery.delivered, loaded = Delivery.inVehicle,
        capacity = Delivery.capacity, trip = Delivery.trip, pay = m.pay, step = Delivery.step, endsAt = m.endsAt, now = GetGameTimer(), cancelKey = Config.DeliveryCancelKey or "F7",
    })
end

local function setBlip(p, label)
    if Delivery.blip then RemoveBlip(Delivery.blip) end
    Delivery.blip = AddBlipForCoord(p.x, p.y, p.z)
    SetBlipSprite(Delivery.blip, 478)
    SetBlipColour(Delivery.blip, 5)
    SetBlipRoute(Delivery.blip, true)
    SetBlipRouteColour(Delivery.blip, 5)
    BeginTextCommandSetBlipName("STRING")
    AddTextComponentString(label)
    EndTextCommandSetBlipName(Delivery.blip)
end

local function marker(p)
    local m = Config.DeliveryMarker or { type = 1, size = 1.2, color = { 45, 127, 197, 140 } }
    local c = m.color or { 45, 127, 197, 140 }
    DrawMarker(m.type or 1, p.x, p.y, p.z - 0.98, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, m.size or 1.2, m.size or 1.2, 0.6, c[1], c[2], c[3], c[4], false, false, 2, false, nil, nil, false)
end

-----------------------------------------------------------------------------------------------------------------------------------------
-- ANIMAÇÕES E A CAIXA NA MÃO
-----------------------------------------------------------------------------------------------------------------------------------------
local function loadDict(dict)
    if not DoesAnimDictExist(dict) then return false end
    RequestAnimDict(dict)
    local timeout = GetGameTimer() + 2000
    while not HasAnimDictLoaded(dict) and GetGameTimer() < timeout do Wait(10) end
    return HasAnimDictLoaded(dict)
end

-- toca uma animação curta e espera ela acabar (se o dicionário não existir, só espera o tempo)
local function playOnce(name)
    local anim = (Config.DeliveryAnims or {})[name]
    if not anim then return end
    local ped = PlayerPedId()
    if loadDict(anim.dict) then TaskPlayAnim(ped, anim.dict, anim.clip, 4.0, 4.0, anim.time or 1200, 48, 0, false, false, false) end
    Wait(anim.time or 1200)
end

local function keepCarry()
    local anim = (Config.DeliveryAnims or {}).carry
    if not anim then return end
    local ped = PlayerPedId()
    if not IsEntityPlayingAnim(ped, anim.dict, anim.clip, 3) and loadDict(anim.dict) then
        TaskPlayAnim(ped, anim.dict, anim.clip, 3.0, 3.0, -1, 49, 0, false, false, false)
    end
end

local function crateModel()
    return World.loadModel(Delivery.mission and Delivery.mission.prop or Config.CrateProp or "prop_cs_cardbox_01")
end

local function attachCrate()
    local ped = PlayerPedId()
    local hash = crateModel()
    if not hash then return end
    local c = GetEntityCoords(ped)
    Delivery.crate = CreateObject(hash, c.x, c.y, c.z, true, true, false)
    AttachEntityToEntity(Delivery.crate, ped, GetPedBoneIndex(ped, 28422), 0.0, -0.03, -0.1, 5.0, 0.0, 0.0, true, true, false, true, 1, true)
    Delivery.carrying = true
    keepCarry()
end

local function dropCrate()
    if Delivery.crate and DoesEntityExist(Delivery.crate) then DeleteEntity(Delivery.crate) end
    Delivery.crate = nil
    Delivery.carrying = false
    ClearPedTasks(PlayerPedId())
end

-- vira de frente para o ponto antes da animação
local function face(p)
    local ped = PlayerPedId()
    TaskTurnPedToFaceCoord(ped, p.x, p.y, p.z, 600)
    Wait(600)
end

-----------------------------------------------------------------------------------------------------------------------------------------
-- PILHA DE CAIXAS NO FORNECEDOR E CAIXAS DEIXADAS NA DOCA (só aparência, cada jogador vê as suas)
-----------------------------------------------------------------------------------------------------------------------------------------
local function clearProps(list)
    for _, obj in ipairs(list) do
        if DoesEntityExist(obj) then DeleteEntity(obj) end
    end
    for i = #list, 1, -1 do list[i] = nil end
end

local function stackPosition(base, index, heading)
    -- 3 por camada, até 4 camadas, depois recomeça
    local slot = (index - 1) % 12
    local layer = math.floor(slot / 3)
    local col = slot % 3
    local rad = math.rad(heading or 0.0)
    local side = (col - 1) * 0.55
    return vector3(base.x + math.cos(rad) * side, base.y + math.sin(rad) * side, base.z - 0.98 + layer * 0.42)
end

-- caixas que ainda estão no fornecedor
local function remaining()
    local m = Delivery.mission
    return m and math.max(0, m.crates - Delivery.delivered - Delivery.inVehicle) or 0
end

local function buildPile()
    clearProps(Delivery.pile)
    local p = Delivery.mission and Delivery.mission.pile
    local hash = crateModel()
    if not p or not hash then return end
    local visible = math.min(remaining(), 12)
    for i = 1, visible do
        local pos = stackPosition(p, i, p.h)
        local obj = CreateObject(hash, pos.x, pos.y, pos.z, false, false, false)
        SetEntityHeading(obj, p.h or 0.0)
        FreezeEntityPosition(obj, true)
        Delivery.pile[#Delivery.pile + 1] = obj
    end
end

local function takeFromPile()
    local obj = table.remove(Delivery.pile)
    if obj and DoesEntityExist(obj) then DeleteEntity(obj) end
    -- ainda falta caixa mas a pilha visível acabou: repõe
    if #Delivery.pile == 0 and remaining() > 1 then buildPile() end
end

local function leaveOnDock()
    local m = Delivery.mission
    local hash = crateModel()
    if not m or not hash then return end
    local index = #Delivery.docked + 1
    local pos = stackPosition(m.dock, index, m.dock.h)
    local obj = CreateObject(hash, pos.x, pos.y, pos.z, false, false, false)
    SetEntityHeading(obj, m.dock.h or 0.0)
    FreezeEntityPosition(obj, true)
    Delivery.docked[index] = obj
end

-----------------------------------------------------------------------------------------------------------------------------------------
-- VEÍCULO DO JOGADOR
-----------------------------------------------------------------------------------------------------------------------------------------
local modelCapacity
-- quantas caixas cabem (0 = não serve). Mesma regra do servidor: lista de modelos ou classe
local function capacityOf(vehicle)
    local cfg = Config.DeliveryVehicles or {}
    if not modelCapacity then
        modelCapacity = {}
        for model, n in pairs(cfg.models or {}) do modelCapacity[joaat(model)] = tonumber(n) or 0 end
    end
    if next(modelCapacity) then return modelCapacity[GetEntityModel(vehicle)] or 0 end
    return tonumber((cfg.classes or {})[GetVehicleClass(vehicle)]) or 0
end

-- o veículo que já tem as caixas, ou o mais perto do jogador (até 8 m)
local function currentVehicle()
    local v = Delivery.vehicle and NetworkDoesNetworkIdExist(Delivery.vehicle) and NetToVeh(Delivery.vehicle) or 0
    if v ~= 0 and DoesEntityExist(v) then return v end
    return nil
end

local function nearestVehicle(here)
    if Delivery.inVehicle > 0 then return currentVehicle() end
    local best, bestDist = nil, 8.0
    local last = GetVehiclePedIsIn(PlayerPedId(), true)
    if last ~= 0 and DoesEntityExist(last) and #(GetEntityCoords(last) - here) < bestDist then return last end
    for _, v in ipairs(GetGamePool("CVehicle")) do
        local d = #(GetEntityCoords(v) - here)
        if d < bestDist then best, bestDist = v, d end
    end
    return best
end

-- ponto atrás do veículo (onde põe e tira as caixas)
local function vehicleRear(vehicle)
    local min = GetModelDimensions(GetEntityModel(vehicle))
    return GetOffsetFromEntityInWorldCoords(vehicle, 0.0, min.y - 0.7, 0.0)
end

local function rearDoors(vehicle, open)
    for _, door in ipairs({ 2, 3, 5 }) do
        if open then SetVehicleDoorOpen(vehicle, door, false, false) else SetVehicleDoorShut(vehicle, door, false) end
    end
end

-----------------------------------------------------------------------------------------------------------------------------------------
-- COMEÇO, PASSOS E FIM
-----------------------------------------------------------------------------------------------------------------------------------------
local function finish()
    dropCrate()
    clearProps(Delivery.pile)
    if Delivery.blip then RemoveBlip(Delivery.blip) end
    Delivery.blip = nil
    local vehicle = currentVehicle()
    if vehicle then rearDoors(vehicle, false) end
    local docked = {}
    for i, obj in ipairs(Delivery.docked) do docked[i] = obj end
    Delivery.docked = {}
    Delivery.mission, Delivery.step, Delivery.vehicle, Delivery.delivered, Delivery.inVehicle, Delivery.capacity, Delivery.trip = nil, nil, nil, 0, 0, 0, 1
    Delivery.prompting, Delivery.busy = false, false
    World.setPrompt(nil)
    hud()
    SetTimeout(8000, function() clearProps(docked) end)   -- as caixas da doca somem depois de um tempo
end

RegisterNetEvent("alfa_advanced_store:mission", function(data)
    if Delivery.mission then return end
    data.endsAt = GetGameTimer() + (data.deadline or 1800) * 1000
    Delivery.mission = data
    Delivery.step = "go"
    Delivery.delivered, Delivery.inVehicle, Delivery.capacity, Delivery.trip, Delivery.vehicle = 0, 0, 0, 1, nil
    setBlip(data.wholesale, data.wholesale.label or "Atacadista")
    hud()
end)

RegisterNetEvent("alfa_advanced_store:missionStep", function(data)
    local m = Delivery.mission
    if not m then return end
    if data.step == "done" then
        Delivery.delivered = m.crates
        finish()
        return
    elseif data.step == "cancel" then
        finish()
        return
    end
    Delivery.inVehicle = data.inVehicle or Delivery.inVehicle
    Delivery.delivered = data.delivered or Delivery.delivered
    Delivery.capacity = data.capacity or Delivery.capacity
    Delivery.vehicle = data.vehicle or Delivery.vehicle
    Delivery.trip = data.trip or Delivery.trip
    if data.reject and not Delivery.carrying and Config.Wholesale.manualLoad then
        attachCrate()   -- o servidor recusou: a caixa volta para a mão
    end
    if data.step == "drive" then
        Delivery.step = "drive"
        clearProps(Delivery.pile)
        local vehicle = currentVehicle()
        if vehicle then rearDoors(vehicle, false) end
        setBlip(m.dock, m.shopName)
    elseif data.step == "next" then
        -- o veículo esvaziou e falta caixa: volta ao fornecedor
        Delivery.step = "go"
        local vehicle = currentVehicle()
        if vehicle then rearDoors(vehicle, false) end
        setBlip(m.wholesale, m.wholesale.label or "Atacadista")
    end
    hud()
end)

-- desistir: uma tecla (padrão F7) ou /cancelarentrega
local function cancelMission()
    if not Delivery.mission then return end
    TriggerServerEvent("alfa_advanced_store:mission:cancel")
end
RegisterCommand("cancelarentrega", cancelMission, false)
RegisterCommand("lojas_cancelarentrega", cancelMission, false)
RegisterKeyMapping("lojas_cancelarentrega", "Lojas: cancelar entrega", "keyboard", Config.DeliveryCancelKey or "F7")

local function prompt(key, text, sub)
    Delivery.prompting = true
    World.setPrompt({ key = key, text = text, sub = sub })
end

local function pressed() return IsControlJustPressed(0, Config.InteractKey) end

-- uma ação com animação: sem prompt e sem repetir enquanto roda
local function act(fn)
    Delivery.busy = true
    World.setPrompt(nil)
    CreateThread(function()
        fn()
        Delivery.busy = false
    end)
end

CreateThread(function()
    while true do
        local sleep = 1000
        local m = Delivery.mission
        if m then
            sleep = 300
            local ped = PlayerPedId()
            local here = GetEntityCoords(ped)
            local wanted = false
            if Delivery.carrying then
                sleep = 0
                keepCarry()
                DisableControlAction(0, 21, true)   -- correr
                DisableControlAction(0, 22, true)   -- pular
                DisableControlAction(0, 24, true)
                DisableControlAction(0, 25, true)
                DisableControlAction(0, 23, true)   -- entrar em veículo com a caixa
            end

            if GetGameTimer() > m.endsAt then
                cancelMission()
            elseif Delivery.busy then
                sleep = 0
            elseif Delivery.step == "go" then
                -- fornecedor: GPS até lá; perto, aparece a pilha (manual) ou o ponto para parar o veículo (rápido)
                local w = vector3(m.wholesale.x, m.wholesale.y, m.wholesale.z)
                local pilePos = vector3(m.pile.x, m.pile.y, m.pile.z)
                if Config.Wholesale.manualLoad then
                    if #(here - pilePos) < 60.0 then
                        Delivery.step = "loading"
                        buildPile()
                        hud()
                    end
                elseif #(here - w) < 50.0 then
                    sleep = 0
                    marker(w)
                    local vehicle = GetVehiclePedIsIn(ped, false)
                    if #(here - w) < 4.0 and vehicle ~= 0 and GetPedInVehicleSeat(vehicle, -1) == ped then
                        wanted = true
                        if capacityOf(vehicle) <= 0 then
                            prompt("!", L("vehicle_not_allowed"), m.wholesale.label)
                        else
                            prompt("E", L("prompt_load"), ("%d/%d"):format(math.min(capacityOf(vehicle), remaining()), remaining()))
                            if pressed() then
                                act(function()
                                    Delivery.step = "loading"
                                    hud()
                                    FreezeEntityPosition(vehicle, true)
                                    Store.nui("progress", { text = L("loading_truck"), time = m.loadTime })
                                    Wait(m.loadTime * 1000)
                                    FreezeEntityPosition(vehicle, false)
                                    Store.nui("progress", false)
                                    TriggerServerEvent("alfa_advanced_store:mission:loaded", VehToNet(vehicle), capacityOf(vehicle))
                                    if Delivery.step == "loading" then Delivery.step = "go" end   -- se o servidor recusar, tenta de novo
                                end)
                            end
                        end
                    end
                end
            elseif Delivery.step == "loading" and Config.Wholesale.manualLoad then
                -- pilha -> porta-malas, caixa por caixa
                local pilePos = vector3(m.pile.x, m.pile.y, m.pile.z)
                if #(here - pilePos) < 40.0 then sleep = 0 end
                if Delivery.carrying then
                    local vehicle = nearestVehicle(here)
                    if vehicle and not IsPedInAnyVehicle(ped, false) then
                        local rear = vehicleRear(vehicle)
                        marker(rear)
                        if #(here - rear) < 1.8 then
                            wanted = true
                            local capacity = capacityOf(vehicle)
                            if capacity <= 0 then
                                prompt("!", L("vehicle_not_allowed"), nil)
                            elseif Delivery.inVehicle >= capacity then
                                prompt("!", L("vehicle_full"), nil)
                            else
                                prompt("E", L("prompt_put_truck"), ("%d/%d"):format(Delivery.inVehicle, math.min(capacity, Delivery.inVehicle + remaining())))
                                if pressed() then
                                    act(function()
                                        rearDoors(vehicle, true)
                                        face(GetEntityCoords(vehicle))
                                        playOnce("putVehicle")
                                        dropCrate()
                                        -- o servidor confere e responde com "load" ou "drive" (ou recusa e a caixa volta para a mão)
                                        TriggerServerEvent("alfa_advanced_store:mission:loadCrate", VehToNet(vehicle), capacity)
                                    end)
                                end
                            end
                        end
                    elseif #(here - pilePos) < 6.0 then
                        wanted = true
                        prompt("!", L("prompt_no_vehicle"), nil)
                    end
                elseif remaining() > 0 then
                    marker(pilePos)
                    if #(here - pilePos) < 1.8 then
                        wanted = true
                        prompt("E", L("prompt_pile"), ("%d/%d"):format(Delivery.delivered + Delivery.inVehicle, m.crates))
                        if pressed() then
                            act(function()
                                face(pilePos)
                                playOnce("pickupGround")
                                takeFromPile()
                                attachCrate()
                            end)
                        end
                    end
                end
            elseif Delivery.step == "drive" then
                local vehicle = currentVehicle()
                -- veículo destruído com as caixas: perdeu
                if vehicle and Delivery.inVehicle > 0 and IsEntityDead(vehicle) then
                    TriggerServerEvent("alfa_advanced_store:mission:lost")
                    Delivery.inVehicle = 0
                end
                -- doca: veículo -> doca, caixa por caixa
                local dock = vector3(m.dock.x, m.dock.y, m.dock.z)
                if #(here - dock) < 40.0 and vehicle and not IsPedInAnyVehicle(ped, false) then
                    sleep = 0
                    local rear = vehicleRear(vehicle)
                    if Delivery.carrying then
                        marker(dock)
                        if #(here - dock) < 2.0 then
                            wanted = true
                            prompt("E", L("prompt_deliver_crate"), ("%d/%d"):format(Delivery.delivered, m.crates))
                            if pressed() then
                                act(function()
                                    face(dock)
                                    playOnce("putGround")
                                    dropCrate()
                                    leaveOnDock()
                                    TriggerServerEvent("alfa_advanced_store:mission:crate")
                                end)
                            end
                        end
                    elseif Delivery.inVehicle > 0 then
                        marker(rear)
                        if #(here - rear) < 1.8 then
                            wanted = true
                            prompt("E", L("prompt_take_truck"), ("%d/%d"):format(Delivery.delivered, m.crates))
                            if pressed() then
                                act(function()
                                    rearDoors(vehicle, true)
                                    face(GetEntityCoords(vehicle))
                                    playOnce("takeVehicle")
                                    attachCrate()
                                end)
                            end
                        end
                    end
                end
            end
            if not wanted and Delivery.prompting then
                Delivery.prompting = false
                World.setPrompt(nil)
            end
        end
        Wait(sleep)
    end
end)

CreateThread(function()
    while true do
        Wait(1000)
        if Delivery.mission then hud() end
    end
end)

AddEventHandler("onResourceStop", function(resource)
    if resource == GetCurrentResourceName() and Delivery.mission then
        clearProps(Delivery.docked)
        finish()
    end
end)
