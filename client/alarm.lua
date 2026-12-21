-----------------------------------------------------------------------------------------------------------------------------------------
-- alfa_advanced_store · alarme da loja no roubo (som do próprio GTA tocando na posição da loja)
-----------------------------------------------------------------------------------------------------------------------------------------
Alarm = { playing = {} }

local function audioRef(ref)
    return (type(ref) == "string" and ref ~= "") and ref or 0
end

-- volume do arquivo próprio pela distância (cheio perto, some no limite)
local function fileVolume(data, distance, range)
    local base = tonumber(data.volume) or 0.6
    local k = 1.0 - math.min(1.0, distance / range)
    return math.max(0.0, base * k * k)
end

-- toca o alarme na posição até acabar o tempo. Som do GTA: os curtos repetem; arquivo próprio: toca pela interface.
local function play(key, data)
    if Alarm.playing[key] then return end
    local state = { stop = false }
    Alarm.playing[key] = state
    CreateThread(function()
        local coords = vector3(data.x, data.y, data.z)
        local range = (data.range or 50) + 0.0
        local endsAt = GetGameTimer() + (data.duration or 60) * 1000
        if data.file then
            Store.nui("alarm", { key = key, file = data.file, volume = 0.0 })
            while not state.stop and GetGameTimer() < endsAt do
                local distance = #(GetEntityCoords(PlayerPedId()) - coords)
                Store.nui("alarm", { key = key, volume = fileVolume(data, distance, range) })
                Wait(250)
            end
            Store.nui("alarm", { key = key, stop = true })
            Alarm.playing[key] = nil
            return
        end
        if type(data.bank) == "string" and data.bank ~= "" then RequestScriptAudioBank(data.bank, false) end
        local sound
        while not state.stop and GetGameTimer() < endsAt do
            local near = #(GetEntityCoords(PlayerPedId()) - coords) < range + 30.0
            if near and (not sound or HasSoundFinished(sound)) then
                if sound then ReleaseSoundId(sound) end
                sound = GetSoundId()
                PlaySoundFromCoord(sound, data.name, coords.x, coords.y, coords.z, audioRef(data.ref), false, math.floor(range), false)
            elseif not near and sound then
                StopSound(sound)
                ReleaseSoundId(sound)
                sound = nil
            end
            Wait(250)
        end
        if sound then
            StopSound(sound)
            ReleaseSoundId(sound)
        end
        Alarm.playing[key] = nil
    end)
end

RegisterNetEvent("alfa_advanced_store:alarm", function(data)
    if type(data) ~= "table" or (type(data.name) ~= "string" and type(data.file) ~= "string") then return end
    play("rob:" .. tostring(data.key), data)
end)

RegisterNetEvent("alfa_advanced_store:alarmStop", function(key)
    local state = Alarm.playing["rob:" .. tostring(key)]
    if state then state.stop = true end
end)

-- painel da staff: "Testar som" toca o alarme escolhido onde a staff está, por alguns segundos
RegisterNUICallback("alarmTest", function(data, cb)
    cb({ success = true })
    local old = Alarm.playing.test
    if old then old.stop = true end
    while Alarm.playing.test do Wait(50) end
    if type(data) ~= "table" or data.stop then return end
    local sound
    for _, alarm in ipairs(Config.Alarms or {}) do
        if alarm.id == data.sound then sound = alarm end
    end
    if not sound then return end
    local c = GetEntityCoords(PlayerPedId())
    play("test", { x = c.x, y = c.y, z = c.z, name = sound.name, ref = sound.ref, bank = sound.bank, file = sound.file, volume = sound.volume, duration = 6, range = 20 })
end)
