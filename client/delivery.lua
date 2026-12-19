-----------------------------------------------------------------------------------------------------------------------------------------
-- alfa_advanced_store · missão de entrega
--   fornecedor (marker) -> pega o caminhão -> leva as caixas da pilha até o caminhão (ou barra rápida)
--   -> dirige até a doca -> tira caixa por caixa do caminhão e coloca na doca
-----------------------------------------------------------------------------------------------------------------------------------------
Delivery = {
    mission = nil, step = nil, truck = nil, crate = nil, blip = nil, carrying = false, prompting = false,
    delivered = 0, loaded = 0, busy = false, pile = {}, docked = {},
}

local function hud()
    local m = Delivery.mission
    if not m then return Store.nui("mission", false) end
    Store.nui("mission", {
        order = m.order, shopName = m.shopName, crates = m.crates, delivered = Delivery.delivered, loaded = Delivery.loaded,
        pay = m.pay, step = Delivery.step, endsAt = m.endsAt, now = GetGameTimer(), cancelKey = Config.DeliveryCancelKey or "F7",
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

local function buildPile()
    clearProps(Delivery.pile)
    local p = Config.Wholesale.pile
    local hash = crateModel()
    if not p or not hash then return end
    local visible = math.min(Delivery.mission.crates - Delivery.loaded, 12)
    for i = 1, visible do
        local pos = stackPosition(p, i, p.w)
        local obj = CreateObject(hash, pos.x, pos.y, pos.z, false, false, false)
        SetEntityHeading(obj, p.w or 0.0)
        FreezeEntityPosition(obj, true)
        Delivery.pile[#Delivery.pile + 1] = obj
    end
end

local function takeFromPile()
    local obj = table.remove(Delivery.pile)
    if obj and DoesEntityExist(obj) then DeleteEntity(obj) end
    -- ainda falta caixa mas a pilha visível acabou: repõe
    if #Delivery.pile == 0 and Delivery.mission and Delivery.loaded + 1 < Delivery.mission.crates then buildPile() end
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
-- CAMINHÃO
-----------------------------------------------------------------------------------------------------------------------------------------
local function spawnTruck()
    local m = Delivery.mission
    local hash = World.loadModel(m.truck)
    if not hash then return nil end
    local truck = CreateVehicle(hash, m.spawn.x, m.spawn.y, m.spawn.z, m.spawn.h or 0.0, true, false)
    SetVehicleOnGroundProperly(truck)
    SetEntityAsMissionEntity(truck, true, true)
    SetVehicleNumberPlateText(truck, "ENTREGA")
    SetVehicleDoorsLocked(truck, 1)
    SetVehicleNeedsToBeHotwired(truck, false)
    SetModelAsNoLongerNeeded(hash)
    -- servidor marca state.unlocked (nation-garages só deixa o motor ligar com essa marca)
    local timeout = GetGameTimer() + 3000
    while not NetworkGetEntityIsNetworked(truck) and GetGameTimer() < timeout do Wait(0) end
    TriggerServerEvent("alfa_advanced_store:mission:truck", VehToNet(truck))
    timeout = GetGameTimer() + 3000
    while not Entity(truck).state.unlocked and GetGameTimer() < timeout do Wait(50) end
    SetVehicleEngineOn(truck, true, true, false)
    return truck
end

-- ponto atrás do caminhão (onde põe e tira as caixas)
local function truckRear(truck)
    local min = GetModelDimensions(GetEntityModel(truck))
    return GetOffsetFromEntityInWorldCoords(truck, 0.0, min.y - 0.7, 0.0)
end

local function rearDoors(truck, open)
    for _, door in ipairs({ 2, 3, 5 }) do
        if open then SetVehicleDoorOpen(truck, door, false, false) else SetVehicleDoorShut(truck, door, false) end
    end
end

-----------------------------------------------------------------------------------------------------------------------------------------
-- COMEÇO, PASSOS E FIM
-----------------------------------------------------------------------------------------------------------------------------------------
local function finish(keepTruck)
    dropCrate()
    clearProps(Delivery.pile)
    if Delivery.blip then RemoveBlip(Delivery.blip) end
    Delivery.blip = nil
    local truck = Delivery.truck
    local docked = {}
    for i, obj in ipairs(Delivery.docked) do docked[i] = obj end
    Delivery.docked = {}
    Delivery.mission, Delivery.step, Delivery.truck, Delivery.delivered, Delivery.loaded = nil, nil, nil, 0, 0
    Delivery.prompting, Delivery.busy = false, false
    World.setPrompt(nil)
    hud()
    SetTimeout(8000, function() clearProps(docked) end)   -- as caixas da doca somem depois de um tempo
    if truck and DoesEntityExist(truck) and not keepTruck then
        SetTimeout(4000, function()
            if DoesEntityExist(truck) then
                SetEntityAsMissionEntity(truck, true, true)
                DeleteVehicle(truck)
            end
        end)
    end
end

RegisterNetEvent("alfa_advanced_store:mission", function(data)
    if Delivery.mission then return end
    data.endsAt = GetGameTimer() + (data.deadline or 1800) * 1000
    Delivery.mission = data
    Delivery.step = "go"
    Delivery.delivered, Delivery.loaded = 0, 0
    setBlip(data.wholesale, data.wholesale.label or "Atacadista")
    hud()
end)

RegisterNetEvent("alfa_advanced_store:missionStep", function(data)
    if not Delivery.mission then return end
    if data.step == "load" then
        Delivery.loaded = data.loaded or Delivery.loaded
    elseif data.step == "drive" then
        Delivery.step = "drive"
        Delivery.loaded = Delivery.mission.crates
        clearProps(Delivery.pile)
        if Delivery.truck and DoesEntityExist(Delivery.truck) then rearDoors(Delivery.truck, false) end
        setBlip(Delivery.mission.dock, Delivery.mission.shopName)
    elseif data.step == "unload" then
        Delivery.delivered = data.delivered or Delivery.delivered
    elseif data.step == "done" then
        Delivery.delivered = Delivery.mission.crates
        finish(false)
        return
    elseif data.step == "cancel" then
        finish(false)
        return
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
            local truck = Delivery.truck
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
                -- fornecedor: marker e pegar o caminhão
                local w = vector3(m.wholesale.x, m.wholesale.y, m.wholesale.z)
                local d = #(here - w)
                if d < 50.0 then
                    sleep = 0
                    marker(w)
                    if d < 2.0 then
                        wanted = true
                        if Config.Wholesale.manualLoad then
                            prompt("E", L("prompt_start_load"), m.wholesale.label)
                            if pressed() then
                                Delivery.truck = spawnTruck()
                                if Delivery.truck then rearDoors(Delivery.truck, true) end
                                Delivery.step = "loading"
                                buildPile()
                                hud()
                            end
                        else
                            prompt("E", L("prompt_load", m.crates), m.wholesale.label)
                            if pressed() then
                                act(function()
                                    Delivery.truck = spawnTruck()
                                    Delivery.step = "loading"
                                    hud()
                                    FreezeEntityPosition(ped, true)
                                    Store.nui("progress", { text = L("loading_truck"), time = m.loadTime })
                                    Wait(m.loadTime * 1000)
                                    FreezeEntityPosition(ped, false)
                                    Store.nui("progress", false)
                                    TriggerServerEvent("alfa_advanced_store:mission:loaded")
                                end)
                            end
                        end
                    end
                end
            elseif Delivery.step == "loading" and Config.Wholesale.manualLoad and truck and DoesEntityExist(truck) then
                -- pilha -> caminhão, caixa por caixa
                local pile = Config.Wholesale.pile
                local pilePos = vector3(pile.x, pile.y, pile.z)
                local rear = truckRear(truck)
                if #(here - pilePos) < 40.0 then sleep = 0 end
                if Delivery.carrying then
                    marker(rear)
                    if #(here - rear) < 1.8 then
                        wanted = true
                        prompt("E", L("prompt_put_truck"), ("%d/%d"):format(Delivery.loaded, m.crates))
                        if pressed() then
                            act(function()
                                face(GetEntityCoords(truck))
                                playOnce("putVehicle")
                                dropCrate()
                                TriggerServerEvent("alfa_advanced_store:mission:loadCrate")   -- o servidor conta e responde com "load"
                            end)
                        end
                    end
                elseif Delivery.loaded < m.crates then
                    marker(pilePos)
                    if #(here - pilePos) < 1.8 then
                        wanted = true
                        prompt("E", L("prompt_pile"), ("%d/%d"):format(Delivery.loaded, m.crates))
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
                -- doca: caminhão -> doca, caixa por caixa
                local dock = vector3(m.dock.x, m.dock.y, m.dock.z)
                if #(here - dock) < 40.0 and truck and DoesEntityExist(truck) and not IsPedInAnyVehicle(ped, false) then
                    sleep = 0
                    local rear = truckRear(truck)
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
                    else
                        marker(rear)
                        if #(here - rear) < 1.8 then
                            wanted = true
                            prompt("E", L("prompt_take_truck"), ("%d/%d"):format(Delivery.delivered, m.crates))
                            if pressed() then
                                act(function()
                                    rearDoors(truck, true)
                                    face(GetEntityCoords(truck))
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
        finish(false)
    end
end)
