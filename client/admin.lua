-----------------------------------------------------------------------------------------------------------------------------------------
-- alfa_advanced_store · painel da staff: abrir e "Marcar no jogo" (o painel some, a staff anda até o lugar e aperta E)
-----------------------------------------------------------------------------------------------------------------------------------------
RegisterNetEvent("alfa_advanced_store:openAdmin", function(payload)
    if Store.open then return end
    Store.show("admin", payload)
end)

local marking = false

RegisterNUICallback("mark", function(data, cb)
    if Store.open ~= "admin" or marking then return cb({ success = false }) end
    marking = true
    Store.focus(false)
    Store.nui("marking", { label = type(data) == "table" and data.label or "" })
    local result = { success = false }
    while true do
        Wait(0)
        local ped = PlayerPedId()
        local c = GetEntityCoords(ped)
        DrawMarker(25, c.x, c.y, c.z - 0.98, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.8, 0.8, 0.8, 45, 127, 197, 160, false, false, 2, false, nil, nil, false)
        if IsControlJustPressed(0, Config.InteractKey) then
            result = { success = true, pos = { x = c.x, y = c.y, z = c.z - 1.0, h = GetEntityHeading(ped) } }
            break
        end
        if IsControlJustPressed(0, 177) or IsControlJustPressed(0, 200) then break end   -- Backspace / Esc
    end
    marking = false
    Store.nui("marking", false)
    if Store.open == "admin" then Store.focus(true) end
    cb(result)
end)

-- staff: ir até a loja (o servidor confere a permissão e manda o ponto)
RegisterNetEvent("alfa_advanced_store:teleport", function(p)
    if type(p) ~= "table" or not p.x then return end
    if Store.open == "admin" then Store.hide() end
    local ped = PlayerPedId()
    DoScreenFadeOut(300)
    while not IsScreenFadedOut() do Wait(10) end
    if IsPedInAnyVehicle(ped, false) then TaskLeaveVehicle(ped, GetVehiclePedIsIn(ped, false), 16) Wait(100) end
    RequestCollisionAtCoord(p.x, p.y, p.z)
    SetEntityCoords(ped, p.x, p.y, p.z + 1.0, false, false, false, false)
    SetEntityHeading(ped, p.h or 0.0)
    local timeout = GetGameTimer() + 3000
    while not HasCollisionLoadedAroundEntity(ped) and GetGameTimer() < timeout do Wait(10) end
    DoScreenFadeIn(300)
end)
