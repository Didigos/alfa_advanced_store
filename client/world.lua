-----------------------------------------------------------------------------------------------------------------------------------------
-- alfa_advanced_store · lojas no mapa: blips, NPCs e os avisos de tecla (abrir loja, caixa, roubo)
-----------------------------------------------------------------------------------------------------------------------------------------
World = { shops = {}, blips = {}, peds = {}, roles = {} }

local function clearBlips()
    for _, blip in ipairs(World.blips) do RemoveBlip(blip) end
    World.blips = {}
end

local function clearPeds()
    for key, ped in pairs(World.peds) do
        if DoesEntityExist(ped) then DeleteEntity(ped) end
        World.peds[key] = nil
    end
end

RegisterNetEvent("alfa_advanced_store:world", function(list)
    clearBlips()
    clearPeds()
    World.shops = list or {}
    World.roles = {}
    for _, shop in ipairs(World.shops) do
        if shop.blip then
            for _, loc in ipairs(shop.locations or {}) do
                local p = loc.npc or (loc.registers and loc.registers[1])
                if p then
                    local blip = AddBlipForCoord(p.x, p.y, p.z)
                    SetBlipSprite(blip, shop.blip.sprite or 52)
                    SetBlipColour(blip, shop.blip.color or 2)
                    SetBlipScale(blip, 0.7)
                    SetBlipAsShortRange(blip, true)
                    BeginTextCommandSetBlipName("STRING")
                    AddTextComponentString(shop.name)
                    EndTextCommandSetBlipName(blip)
                    World.blips[#World.blips + 1] = blip
                end
            end
        end
    end
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end
    clearBlips()
    clearPeds()
end)

local function loadModel(model)
    local hash = type(model) == "number" and model or GetHashKey(model)
    if not IsModelInCdimage(hash) then return nil end
    RequestModel(hash)
    local timeout = GetGameTimer() + 5000
    while not HasModelLoaded(hash) and GetGameTimer() < timeout do Wait(10) end
    return HasModelLoaded(hash) and hash or nil
end
World.loadModel = loadModel

local function spawnPed(key, model, p)
    local hash = loadModel(model)
    if not hash then return end
    local ped = CreatePed(4, hash, p.x, p.y, p.z, p.h or 0.0, false, true)
    SetEntityInvincible(ped, true)
    FreezeEntityPosition(ped, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedCanRagdoll(ped, false)
    SetModelAsNoLongerNeeded(hash)
    World.peds[key] = ped
end

-- o jogador pode trabalhar no caixa desta loja? (pergunta ao servidor e guarda por 60 s)
local function canSell(shopId)
    local cached = World.roles[shopId]
    if cached and GetGameTimer() - cached.at < 60000 then return cached.sell end
    World.roles[shopId] = { at = GetGameTimer(), sell = false }
    CreateThread(function()
        local result = Store.call("pos:can", { shopId = shopId })
        World.roles[shopId] = { at = GetGameTimer(), sell = type(result) == "table" and result.success == true and result.sell == true }
    end)
    return false
end

local function vec(p) return vector3(p.x, p.y, p.z) end

-- avisos de tecla: o mais perto ganha
local current = nil

local function setPrompt(prompt)
    local key = prompt and (prompt.key .. prompt.text) or nil
    local old = current and (current.key .. current.text) or nil
    if key ~= old then
        current = prompt
        Store.nui("prompt", prompt or false)
    end
end
World.setPrompt = setPrompt

CreateThread(function()
    while true do
        local sleep = 800
        local me = PlayerPedId()
        local here = GetEntityCoords(me)
        local best, bestDist = nil, Config.InteractDistance + 0.01
        local busy = Store.open or Robbery.active or (Delivery and Delivery.carrying)

        for _, shop in ipairs(World.shops) do
            for _, loc in ipairs(shop.locations or {}) do
                local anchor = loc.npc or (loc.registers and loc.registers[1])
                if anchor then
                    local d = #(here - vec(anchor))
                    local key = shop.id .. ":" .. loc.id
                    if d < Config.DrawDistance then
                        sleep = math.min(sleep, 250)
                        if loc.npc and not World.peds[key] then spawnPed(key, loc.npcModel or shop.npcModel, loc.npc) end
                        if not busy then
                            -- atendente: abre a loja
                            if loc.npc then
                                local ds = #(here - vec(loc.npc))
                                if ds < bestDist then best, bestDist = { kind = "shop", shop = shop, loc = loc }, ds end
                            end
                            -- registradoras: comprar ali; quem trabalha na loja também abre o caixa
                            for index, point in ipairs(loc.registers or {}) do
                                local dr = #(here - vec(point))
                                if dr < bestDist then
                                    local seller = shop.pos and canSell(shop.id)
                                    best, bestDist = { kind = seller and "pos" or "shop", shop = shop, loc = loc, register = index }, dr
                                end
                            end
                            -- armado: roubar a registradora ou o cofre
                            if shop.robbery and IsPedArmed(me, 4) then
                                for index, point in ipairs(loc.registers or {}) do
                                    local dr = #(here - vec(point))
                                    if dr < 1.5 and dr <= bestDist + 0.5 then best, bestDist = { kind = "register", shop = shop, loc = loc, register = index }, dr end
                                end
                                if loc.safe then
                                    local dr = #(here - vec(loc.safe))
                                    if dr < 1.5 and dr < bestDist then best, bestDist = { kind = "safe", shop = shop, loc = loc }, dr end
                                end
                            end
                        end
                    elseif World.peds[key] then
                        DeleteEntity(World.peds[key])
                        World.peds[key] = nil
                    end
                end
            end
        end

        if best then
            sleep = 0
            if best.kind == "shop" then
                setPrompt({ key = "E", text = L("prompt_shop"), sub = best.shop.name })
                if IsControlJustPressed(0, Config.InteractKey) then ShopClient.open(best.shop.id, best.loc.id, best.register) end
            elseif best.kind == "pos" then
                setPrompt({ key = "E", text = L("prompt_pos"), sub = best.shop.name, key2 = "G", text2 = L("prompt_shop") })
                if IsControlJustPressed(0, Config.InteractKey) then ShopClient.openPos(best.shop.id, best.loc.id, best.register) end
                if IsControlJustPressed(0, 47) then ShopClient.open(best.shop.id, best.loc.id, best.register) end
            else
                setPrompt({ key = "E", text = L(best.kind == "safe" and "prompt_safe" or "prompt_register"), sub = best.shop.name, danger = true })
                if IsControlJustPressed(0, Config.InteractKey) then Robbery.start(best.shop, best.loc, best.kind, best.register) end
            end
        elseif not Delivery.prompting then
            setPrompt(nil)
        end
        Wait(sleep)
    end
end)
