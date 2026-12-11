-----------------------------------------------------------------------------------------------------------------------------------------
-- alfa_advanced_store · missão de entrega: atacadista -> caminhão -> doca da loja -> caixa por caixa
-----------------------------------------------------------------------------------------------------------------------------------------
Delivery = { mission = nil, step = nil, truck = nil, crate = nil, blip = nil, carrying = false, prompting = false, delivered = 0 }

local function hud()
    local m = Delivery.mission
    if not m then return Store.nui("mission", false) end
    Store.nui("mission", {
        order = m.order, shopName = m.shopName, crates = m.crates, delivered = Delivery.delivered, pay = m.pay,
        step = Delivery.step, endsAt = m.endsAt, now = GetGameTimer(),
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

local function dropCrate()
    if Delivery.crate and DoesEntityExist(Delivery.crate) then DeleteEntity(Delivery.crate) end
    Delivery.crate = nil
    Delivery.carrying = false
    ClearPedTasks(PlayerPedId())
end

local function finish(keepTruck)
    dropCrate()
    if Delivery.blip then RemoveBlip(Delivery.blip) end
    Delivery.blip = nil
    local truck = Delivery.truck
    Delivery.mission, Delivery.step, Delivery.truck, Delivery.delivered = nil, nil, nil, 0
    Delivery.prompting = false
    World.setPrompt(nil)
    hud()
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
    Delivery.delivered = 0
    setBlip(data.wholesale, data.wholesale.label or "Atacadista")
    hud()
end)

RegisterNetEvent("alfa_advanced_store:missionStep", function(data)
    if not Delivery.mission then return end
    if data.step == "drive" then
        Delivery.step = "drive"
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

local function cancelMission()
    if not Delivery.mission then return end
    TriggerServerEvent("alfa_advanced_store:mission:cancel")
end
RegisterCommand("cancelarentrega", cancelMission, false)
RegisterKeyMapping("cancelarentrega", "Lojas: cancelar entrega", "keyboard", "F6")

local function spawnTruck()
    local m = Delivery.mission
    local hash = World.loadModel(m.truck)
    if not hash then return nil end
    local truck = CreateVehicle(hash, m.spawn.x, m.spawn.y, m.spawn.z, m.spawn.h or 0.0, true, false)
    SetVehicleOnGroundProperly(truck)
    SetEntityAsMissionEntity(truck, true, true)
    SetVehicleNumberPlateText(truck, "ENTREGA")
    SetModelAsNoLongerNeeded(hash)
    return truck
end

local function carryCrate()
    local ped = PlayerPedId()
    local hash = World.loadModel(Delivery.mission.prop or "prop_cs_cardbox_01")
    if not hash then return end
    local c = GetEntityCoords(ped)
    Delivery.crate = CreateObject(hash, c.x, c.y, c.z, true, true, false)
    AttachEntityToEntity(Delivery.crate, ped, GetPedBoneIndex(ped, 28422), 0.0, -0.03, -0.1, 5.0, 0.0, 0.0, true, true, false, true, 1, true)
    RequestAnimDict("anim@heists@box_carry@")
    local timeout = GetGameTimer() + 2000
    while not HasAnimDictLoaded("anim@heists@box_carry@") and GetGameTimer() < timeout do Wait(10) end
    TaskPlayAnim(ped, "anim@heists@box_carry@", "idle", 3.0, 3.0, -1, 49, 0, false, false, false)
    Delivery.carrying = true
end

local function prompt(key, text, sub)
    Delivery.prompting = true
    World.setPrompt({ key = key, text = text, sub = sub })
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
            if GetGameTimer() > m.endsAt then
                cancelMission()
            elseif Delivery.step == "go" then
                local w = vector3(m.wholesale.x, m.wholesale.y, m.wholesale.z)
                if #(here - w) < 3.0 then
                    sleep, wanted = 0, true
                    prompt("E", L("prompt_load", m.crates), m.wholesale.label)
                    if IsControlJustPressed(0, Config.InteractKey) then
                        World.setPrompt(nil)
                        Delivery.truck = spawnTruck()
                        Delivery.step = "loading"
                        hud()
                        FreezeEntityPosition(ped, true)
                        Store.nui("progress", { text = L("loading_truck"), time = m.loadTime })
                        Wait(m.loadTime * 1000)
                        FreezeEntityPosition(ped, false)
                        Store.nui("progress", false)
                        TriggerServerEvent("alfa_advanced_store:mission:loaded")
                    end
                end
            elseif Delivery.step == "drive" then
                local dock = vector3(m.dock.x, m.dock.y, m.dock.z)
                local truck = Delivery.truck
                if #(here - dock) < 40.0 and truck and DoesEntityExist(truck) and not IsPedInAnyVehicle(ped, false) then
                    sleep = 0
                    if Delivery.carrying then
                        if #(here - dock) < 3.0 then
                            wanted = true
                            prompt("E", L("prompt_deliver_crate"), ("%d/%d"):format(Delivery.delivered, m.crates))
                            if IsControlJustPressed(0, Config.InteractKey) then
                                dropCrate()
                                TriggerServerEvent("alfa_advanced_store:mission:crate")
                                Wait(600)
                            end
                        end
                    else
                        local min = GetModelDimensions(GetEntityModel(truck))
                        local rear = GetOffsetFromEntityInWorldCoords(truck, 0.0, min.y - 0.6, 0.0)
                        if #(here - rear) < 2.5 then
                            wanted = true
                            prompt("E", L("prompt_take_crate"), ("%d/%d"):format(Delivery.delivered, m.crates))
                            if IsControlJustPressed(0, Config.InteractKey) then carryCrate() end
                        end
                    end
                    if Delivery.carrying then
                        DisableControlAction(0, 21, true)   -- correr
                        DisableControlAction(0, 22, true)   -- pular
                        DisableControlAction(0, 24, true)
                        DisableControlAction(0, 25, true)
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
    if resource == GetCurrentResourceName() and Delivery.mission then finish(false) end
end)
