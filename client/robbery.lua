-----------------------------------------------------------------------------------------------------------------------------------------
-- alfa_advanced_store · roubo: barra de progresso parado no lugar; sair de perto cancela
-----------------------------------------------------------------------------------------------------------------------------------------
Robbery = { active = false }

local ANIMS = {
    register = { dict = "oddjobs@shop_robbery@rob_till", clip = "loop" },
    safe = { dict = "mini@safe_cracking", clip = "dial_turn_clock_normal" },
}

function Robbery.start(shop, loc, kind, register)
    if Robbery.active then return end
    local result = Store.call("rob:start", { shopId = shop.id, location = loc.id, kind = kind, register = register })
    if type(result) ~= "table" or not result.success then
        Store.alert("error", type(result) == "table" and result.message or L("no_response"))
        return
    end
    Robbery.active = true
    World.setPrompt(nil)
    local ped = PlayerPedId()
    local p = kind == "safe" and loc.safe or loc.registers[register or 1]
    local spot = vector3(p.x, p.y, p.z)
    local anim = ANIMS[kind]
    RequestAnimDict(anim.dict)
    local timeout = GetGameTimer() + 3000
    while not HasAnimDictLoaded(anim.dict) and GetGameTimer() < timeout do Wait(10) end
    TaskPlayAnim(ped, anim.dict, anim.clip, 3.0, 3.0, -1, 1, 0, false, false, false)

    local total = result.time * 1000
    local started = GetGameTimer()
    local cancelled = false
    Store.nui("robbery", { kind = kind, time = result.time, startedAt = 0 })
    while GetGameTimer() - started < total do
        Wait(0)
        DisableControlAction(0, 24, true)
        DisableControlAction(0, 25, true)
        if #(GetEntityCoords(ped) - spot) > 3.0 or IsEntityDead(ped) or IsControlJustPressed(0, 73) then
            cancelled = true
            break
        end
        if not IsEntityPlayingAnim(ped, anim.dict, anim.clip, 3) then TaskPlayAnim(ped, anim.dict, anim.clip, 3.0, 3.0, -1, 1, 0, false, false, false) end
    end
    ClearPedTasks(ped)
    RemoveAnimDict(anim.dict)
    Store.nui("robbery", false)
    Robbery.active = false
    if cancelled then
        Store.call("rob:cancel", {})
        return
    end
    local done = Store.call("rob:finish", {})
    if type(done) == "table" and done.success then
        Store.alert("success", L("rob_done", (Config.Currency or "R$") .. " " .. tostring(done.amount or 0)))
    elseif type(done) == "table" and done.message then
        Store.alert("error", done.message)
    end
end
