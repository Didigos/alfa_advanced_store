-----------------------------------------------------------------------------------------------------------------------------------------
-- alfa_advanced_store · bridge (server)
-- Tudo que depende da base do servidor fica aqui: jogador, dinheiro, itens, permissão, polícia e organizações.
-- O resto do script só chama Bridge.*, então funciona igual em vRP, QBCore, Qbox e ESX.
-- "id" é o identificador do personagem: passaporte (vRP), citizenid (QBCore/Qbox) ou identifier (ESX).
-- Base própria: use Config.Framework = "custom" e preencha bridge/custom.lua (não precisa mexer aqui).
-----------------------------------------------------------------------------------------------------------------------------------------
Bridge = {}

local function started(resource) return GetResourceState(resource) == "started" end

local function detect()
    local wanted = (Config.Framework or "auto"):lower()
    if wanted ~= "auto" then return wanted end
    if started("qbx_core") then return "qbox" end
    if started("qb-core") then return "qbcore" end
    if started("es_extended") then return "esx" end
    if started("vrp") then return "vrp" end
    return "standalone"
end

Bridge.framework = detect()
Bridge.ox = Config.Inventory == "ox_inventory" or (Config.Inventory == "auto" and started("ox_inventory"))

local vRP, QBCore, ESX

if Bridge.framework == "vrp" then
    local utils = LoadResourceFile("vrp", "lib/Utils.lua")
    if utils then load(utils, "@vrp/lib/Utils.lua")() end
    local Proxy = module("vrp", "lib/Proxy")
    vRP = Proxy.getInterface("vRP")
    Bridge.vRP = vRP
elseif Bridge.framework == "qbcore" then
    QBCore = exports["qb-core"]:GetCoreObject()
elseif Bridge.framework == "esx" then
    ESX = exports["es_extended"]:getSharedObject()
end

local function isQb() return Bridge.framework == "qbcore" or Bridge.framework == "qbox" end

-----------------------------------------------------------------------------------------------------------------------------------------
-- JOGADOR
-----------------------------------------------------------------------------------------------------------------------------------------
local function qbPlayer(source)
    if Bridge.framework == "qbox" then return exports.qbx_core:GetPlayer(source) end
    return QBCore.Functions.GetPlayer(source)
end

local function qbPlayerById(id)
    if Bridge.framework == "qbox" then return exports.qbx_core:GetPlayerByCitizenId(id) end
    return QBCore.Functions.GetPlayerByCitizenId(id)
end

local function byId(id)
    if isQb() then return qbPlayerById(id) end
    if Bridge.framework == "esx" then return ESX.GetPlayerFromIdentifier(id) end
end

function Bridge.getId(source)
    local fw = Bridge.framework
    if fw == "vrp" then return vRP.Passport(source) end
    if isQb() then
        local player = qbPlayer(source)
        return player and player.PlayerData.citizenid or nil
    end
    if fw == "esx" then
        local player = ESX.GetPlayerFromId(source)
        return player and player.identifier or nil
    end
    return GetPlayerIdentifierByType(source, "license")
end

function Bridge.getSource(id)
    local fw = Bridge.framework
    if fw == "vrp" then return vRP.Source(id) end
    local player = byId(id)
    if not player then return nil end
    if fw == "esx" then return player.source end
    return player.PlayerData.source
end

-- nome completo do personagem (ou nil)
function Bridge.name(id)
    local fw = Bridge.framework
    local first, last
    if fw == "vrp" then
        local identity = vRP.Identity(id)
        if identity then first, last = identity.name, identity.name2 end
    elseif isQb() then
        local player = byId(id)
        local info = player and player.PlayerData.charinfo
        if info then first, last = info.firstname, info.lastname end
    elseif fw == "esx" then
        local player = byId(id)
        if player then
            first, last = player.get and player.get("firstName"), player.get and player.get("lastName")
            if not first and player.getName then first = player.getName() end
        end
    end
    if not first then return nil end
    return tostring(first) .. (last and (" " .. tostring(last)) or "")
end

function Bridge.isAdmin(source, id)
    local admin = Config.Admin or {}
    if admin.ace and IsPlayerAceAllowed(source, admin.ace) then return true end
    local fw = Bridge.framework
    if fw == "vrp" then return id and vRP.HasGroup(id, admin.vrpGroup or "Admin", admin.vrpLevel) or false end
    if fw == "qbcore" then
        for _, permission in ipairs(admin.qbPermissions or { "admin", "god" }) do
            if QBCore.Functions.HasPermission(source, permission) then return true end
        end
        return false
    end
    if fw == "qbox" then
        for _, permission in ipairs(admin.qbPermissions or { "admin", "god" }) do
            if IsPlayerAceAllowed(source, "group." .. permission) then return true end
        end
        return false
    end
    if fw == "esx" then
        local player = ESX.GetPlayerFromId(source)
        if not player then return false end
        local group = player.getGroup()
        for _, allowed in ipairs(admin.esxGroups or { "admin", "superadmin" }) do
            if group == allowed then return true end
        end
    end
    return false
end

-----------------------------------------------------------------------------------------------------------------------------------------
-- ITENS
-----------------------------------------------------------------------------------------------------------------------------------------
local vrpItemList

local function vrpItems()
    if vrpItemList == nil then
        vrpItemList = false
        local code = LoadResourceFile("vrp", Config.VrpItemFile or "config/Item.lua")
        if code then
            local env = setmetatable({}, { __index = _G })
            local chunk = load(code, "@vrp/" .. (Config.VrpItemFile or "config/Item.lua"), "t", env)
            if chunk and pcall(chunk) and type(env.itemList) == "function" then vrpItemList = env.itemList end
        end
    end
    return vrpItemList and vrpItemList() or {}
end

-- imagem do item: Config.ItemImage (se preenchido) e a pasta do inventário como reserva
local function fill(template, name, index)
    if type(template) ~= "string" or template == "" then return nil end
    local values = { name = tostring(name), index = tostring(index or name) }
    return (template:gsub("{(%a+)}", function(key) return values[key] end))
end

local function images(kind, name, index)
    local localUrl = fill((Config.InventoryImages or {})[kind], name, index)
    local custom = fill(Config.ItemImage, name, index)
    if custom then return custom, localUrl ~= custom and localUrl or nil end
    return localUrl, nil
end

-- lista para o painel: { id, name, image, fallback, weight }
function Bridge.items()
    local list = {}
    local function add(kind, name, label, index, weight)
        local image, fallback = images(kind, name, index)
        list[#list + 1] = { id = name, name = label or name, image = image, fallback = fallback, weight = weight or 0 }
    end
    if Bridge.ox then
        for name, item in pairs(exports.ox_inventory:Items() or {}) do
            add("ox", name, item.label, name, (tonumber(item.weight) or 0) / 1000)
        end
    elseif Bridge.framework == "vrp" then
        for name, item in pairs(vrpItems()) do
            add("vrp", name, item.Name, item.Index or name, tonumber(item.Weight) or 0)
        end
    elseif Bridge.framework == "qbcore" then
        for name, item in pairs(QBCore.Shared.Items or {}) do
            add("qbcore", name, item.label, item.image or (name .. ".png"), (tonumber(item.weight) or 0) / 1000)
        end
    elseif Bridge.framework == "esx" then
        local ok, items = pcall(function() return ESX.Items or (ESX.GetItems and ESX.GetItems()) end)
        for name, item in pairs(ok and items or {}) do
            add("esx", name, item.label, name, tonumber(item.weight) or 0)
        end
    end
    table.sort(list, function(a, b) return a.name:lower() < b.name:lower() end)
    return list
end

local catalog, catalogAt = nil, 0
function Bridge.catalog()
    if not catalog or GetGameTimer() - catalogAt > 60000 then
        catalog, catalogAt = {}, GetGameTimer()
        for _, entry in ipairs(Bridge.items()) do catalog[entry.id] = entry end
    end
    return catalog
end

function Bridge.itemLabel(item)
    local entry = Bridge.catalog()[item]
    return entry and entry.name or item
end

function Bridge.itemExists(item)
    local map = Bridge.catalog()
    if next(map) == nil then return true end   -- sem catálogo não dá para conferir: confia no painel
    return map[item] ~= nil
end

function Bridge.itemCount(id, source, item)
    if Bridge.ox then return exports.ox_inventory:Search(source, "count", item) or 0 end
    local fw = Bridge.framework
    if fw == "vrp" then return vRP.ItemAmount(id, item) or 0 end
    local player = byId(id)
    if not player then return 0 end
    if isQb() then
        local entry = player.Functions.GetItemByName(item)
        return entry and (entry.amount or entry.count) or 0
    end
    if fw == "esx" then
        local entry = player.getInventoryItem(item)
        return entry and entry.count or 0
    end
    return 0
end

-- cabe na mochila? lines = { { item, amount }, ... }
function Bridge.canCarry(id, source, lines)
    if Bridge.ox then
        for _, line in ipairs(lines) do
            if not exports.ox_inventory:CanCarryItem(source, line.item, line.amount) then return false end
        end
        return true
    end
    local fw = Bridge.framework
    if fw == "vrp" then
        local weight = 0
        for _, line in ipairs(lines) do
            if vRP.MaxItens and vRP.MaxItens(id, line.item, line.amount) then return false end
            local entry = Bridge.catalog()[line.item]
            weight = weight + (entry and entry.weight or 0) * line.amount
        end
        local max = tonumber(vRP.GetWeight(id)) or 0
        if max <= 0 then return true end
        return (tonumber(vRP.InventoryWeight(id)) or 0) + weight <= max
    end
    local player = byId(id)
    if not player then return false end
    if fw == "esx" then
        for _, line in ipairs(lines) do
            if player.canCarryItem and not player.canCarryItem(line.item, line.amount) then return false end
        end
        return true
    end
    if Bridge.framework == "qbcore" and GetResourceState("qb-inventory") == "started" then
        for _, line in ipairs(lines) do
            local ok, can = pcall(function() return exports["qb-inventory"]:CanAddItem(source, line.item, line.amount) end)
            if ok and can == false then return false end
        end
    end
    return true
end

function Bridge.giveItem(id, source, item, amount)
    if Bridge.ox then return exports.ox_inventory:AddItem(source, item, amount) and true or false end
    local fw = Bridge.framework
    if fw == "vrp" then
        vRP.GenerateItem(id, item, amount, true)
        return true
    end
    local player = byId(id)
    if not player then return false end
    if isQb() then
        local ok = player.Functions.AddItem(item, amount)
        if ok and fw == "qbcore" then TriggerClientEvent("inventory:client:ItemBox", source, QBCore.Shared.Items[item], "add", amount) end
        return ok ~= false
    end
    if fw == "esx" then
        player.addInventoryItem(item, amount)
        return true
    end
    return false
end

function Bridge.removeItem(id, source, item, amount)
    if Bridge.itemCount(id, source, item) < amount then return false end
    if Bridge.ox then return exports.ox_inventory:RemoveItem(source, item, amount) == true end
    local fw = Bridge.framework
    if fw == "vrp" then return vRP.TakeItem(id, item, amount, true) == true end
    local player = byId(id)
    if not player then return false end
    if isQb() then
        local ok = player.Functions.RemoveItem(item, amount)
        if ok and fw == "qbcore" then TriggerClientEvent("inventory:client:ItemBox", source, QBCore.Shared.Items[item], "remove", amount) end
        return ok ~= false
    end
    if fw == "esx" then
        player.removeInventoryItem(item, amount)
        return true
    end
    return false
end

-----------------------------------------------------------------------------------------------------------------------------------------
-- DINHEIRO. method = "cash" (na mão) | "bank" (débito) | "card" (cartão: banco + item do cartão)
-----------------------------------------------------------------------------------------------------------------------------------------
function Bridge.balance(id, source, account)
    local fw = Bridge.framework
    if fw == "vrp" then
        if account == "cash" then return vRP.ItemAmount(id, Config.VrpMoneyItem or "dollars") or 0 end
        return tonumber(vRP.GetBank(source)) or 0
    end
    local player = byId(id)
    if not player then return 0 end
    if isQb() then return player.Functions.GetMoney(account == "cash" and "cash" or "bank") or 0 end
    if fw == "esx" then
        if account == "cash" then return player.getMoney() or 0 end
        local bank = player.getAccount("bank")
        return bank and bank.money or 0
    end
    return 0
end

function Bridge.hasCard(id, source)
    if not Config.CardItem then return true end
    return Bridge.itemCount(id, source, Config.CardItem) > 0
end

function Bridge.charge(id, source, method, amount)
    amount = math.floor(amount)
    if amount <= 0 then return true end
    local account = method == "cash" and "cash" or "bank"
    if method == "card" and not Bridge.hasCard(id, source) then return false end
    if Bridge.balance(id, source, account) < amount then return false end
    local fw = Bridge.framework
    if fw == "vrp" then
        if account == "cash" then return vRP.TakeItem(id, Config.VrpMoneyItem or "dollars", amount, true) == true end
        return vRP.PaymentBank(id, amount) == true
    end
    local player = byId(id)
    if not player then return false end
    if isQb() then return player.Functions.RemoveMoney(account, amount, "alfa_advanced_store") ~= false end
    if fw == "esx" then
        if account == "cash" then player.removeMoney(amount) else player.removeAccountMoney("bank", amount) end
        return true
    end
    return false
end

-- paga o jogador. account = "cash" | "bank" | "dirty"
function Bridge.pay(id, source, amount, account)
    amount = math.floor(amount)
    if amount <= 0 then return true end
    local fw = Bridge.framework
    if fw == "vrp" then
        if account == "bank" then vRP.GiveBank(id, amount) return true end
        local item = account == "dirty" and Config.VrpDirtyItem or Config.VrpMoneyItem or "dollars"
        vRP.GenerateItem(id, item or "dollars", amount, true)
        return true
    end
    local player = byId(id)
    if not player then return false end
    if isQb() then
        if account == "dirty" and Config.QbDirtyItem then return Bridge.giveItem(id, source, Config.QbDirtyItem, amount) end
        return player.Functions.AddMoney(account == "bank" and "bank" or "cash", amount, "alfa_advanced_store") ~= false
    end
    if fw == "esx" then
        if account == "dirty" and Config.DirtyAccount then player.addAccountMoney(Config.DirtyAccount, amount)
        elseif account == "bank" then player.addAccountMoney("bank", amount)
        else player.addMoney(amount) end
        return true
    end
    return false
end

-----------------------------------------------------------------------------------------------------------------------------------------
-- POLÍCIA EM SERVIÇO: lista de sources
-----------------------------------------------------------------------------------------------------------------------------------------
function Bridge.policeSources()
    local list = {}
    local fw = Bridge.framework
    for _, player in ipairs(GetPlayers()) do
        local source = tonumber(player)
        if fw == "vrp" then
            local id = vRP.Passport(source)
            if id then
                for _, group in ipairs(Config.PoliceGroups or {}) do
                    if vRP.HasService(id, group) then list[#list + 1] = source break end
                end
            end
        elseif isQb() then
            local p = qbPlayer(source)
            local job = p and p.PlayerData.job
            if job and job.onduty then
                for _, name in ipairs(Config.PoliceJobs or {}) do
                    if job.name == name or job.type == "leo" then list[#list + 1] = source break end
                end
            end
        elseif fw == "esx" then
            local p = ESX.GetPlayerFromId(source)
            local job = p and p.getJob()
            if job then
                for _, name in ipairs(Config.PoliceJobs or {}) do
                    if job.name == name then list[#list + 1] = source break end
                end
            end
        end
    end
    return list
end

-----------------------------------------------------------------------------------------------------------------------------------------
-- ORGANIZAÇÕES (loja com dona organização)
-- vRP: grupo do vRP (com alfa_orgs, o líder da org). QBCore/Qbox: job ou gang. ESX: job.
-----------------------------------------------------------------------------------------------------------------------------------------
local function alfaOrg(group)
    if not started("alfa_orgs") then return nil end
    local ok, org = pcall(function() return exports.alfa_orgs:GetOrgByGroup(group) end)
    return ok and org or nil
end

function Bridge.groupLabel(group)
    local org = alfaOrg(group)
    if org and org.name then return org.name end
    if isQb() then
        local jobs = Bridge.framework == "qbox" and exports.qbx_core:GetJobs() or QBCore.Shared.Jobs
        local gangs = Bridge.framework == "qbox" and exports.qbx_core:GetGangs() or QBCore.Shared.Gangs
        if jobs and jobs[group] then return jobs[group].label end
        if gangs and gangs[group] then return gangs[group].label end
    end
    return group
end

-- papel do jogador na organização: "owner" | "manager" | nil
function Bridge.orgRole(id, source, group)
    local fw = Bridge.framework
    if fw == "vrp" then
        local org = alfaOrg(group)
        if org and org.leader and tostring(org.leader) == tostring(id) then return "owner" end
        if vRP.HasGroup(id, group, Config.OrgOwnerLevel or 1) then return "owner" end
        if (Config.OrgManagerLevel or 0) > 0 and vRP.HasGroup(id, group, Config.OrgManagerLevel) then return "manager" end
        return nil
    end
    if isQb() then
        local p = source and qbPlayer(source) or byId(id)
        if not p then return nil end
        for _, kind in ipairs({ "job", "gang" }) do
            local data = p.PlayerData[kind]
            if data and data.name == group then
                if data.isboss then return "owner" end
                return nil
            end
        end
        return nil
    end
    if fw == "esx" then
        local p = source and ESX.GetPlayerFromId(source) or byId(id)
        local job = p and p.getJob()
        if job and job.name == group and job.grade_name == "boss" then return "owner" end
    end
    return nil
end

-- o jogador está neste grupo/job/gang?
function Bridge.hasGroup(id, source, group)
    local fw = Bridge.framework
    if fw == "vrp" then return vRP.HasGroup(id, group) == true end
    if isQb() then
        local p = source and qbPlayer(source) or byId(id)
        if not p then return false end
        return (p.PlayerData.job and p.PlayerData.job.name == group) or (p.PlayerData.gang and p.PlayerData.gang.name == group) or false
    end
    if fw == "esx" then
        local p = source and ESX.GetPlayerFromId(source) or byId(id)
        local job = p and p.getJob()
        return job ~= nil and job.name == group
    end
    return false
end

-- organizações em que o jogador é Dono (para comprar uma loja em nome dela): { { group, label } }
function Bridge.ownedOrgs(id, source)
    local list = {}
    local fw = Bridge.framework
    if fw == "vrp" then
        local groups = vRP.Groups and vRP.Groups() or {}
        for group in pairs(groups) do
            if Bridge.orgRole(id, source, group) == "owner" then list[#list + 1] = { group = group, label = Bridge.groupLabel(group) } end
        end
    elseif isQb() then
        local p = qbPlayer(source)
        for _, kind in ipairs({ "job", "gang" }) do
            local data = p and p.PlayerData[kind]
            if data and data.isboss and data.name ~= "unemployed" and data.name ~= "none" then
                list[#list + 1] = { group = data.name, label = data.label or data.name }
            end
        end
    elseif fw == "esx" then
        local p = ESX.GetPlayerFromId(source)
        local job = p and p.getJob()
        if job and job.grade_name == "boss" then list[#list + 1] = { group = job.name, label = job.label or job.name } end
    end
    table.sort(list, function(a, b) return a.label < b.label end)
    return list
end

-----------------------------------------------------------------------------------------------------------------------------------------
-- NOTIFICAÇÃO
-----------------------------------------------------------------------------------------------------------------------------------------
function Bridge.notify(source, kind, text)
    if Config.Notify then return Config.Notify(source, kind, text) end
    local fw = Bridge.framework
    if fw == "vrp" then
        local colors = { success = "verde", error = "vermelho", info = "azul", warning = "amarelo" }
        TriggerClientEvent("Notify", source, colors[kind] or "azul", text, 5000)
    elseif fw == "qbox" then
        exports.qbx_core:Notify(source, text, kind == "info" and "inform" or kind)
    elseif fw == "qbcore" then
        TriggerClientEvent("QBCore:Notify", source, text, kind == "info" and "primary" or kind)
    elseif fw == "esx" then
        TriggerClientEvent("esx:showNotification", source, text)
    else
        TriggerClientEvent("chat:addMessage", source, { args = { "Lojas", text } })
    end
end

function Bridge.onPlayerLoaded(callback)
    AddEventHandler("Connect", function(_, source) callback(source) end)                       -- vRP
    AddEventHandler("QBCore:Server:PlayerLoaded", function(player) callback(player.PlayerData.source) end)
    AddEventHandler("esx:playerLoaded", function(source) callback(source) end)
end

-----------------------------------------------------------------------------------------------------------------------------------------
-- BASE PRÓPRIA: troca as funções acima pelas de bridge/custom.lua
-----------------------------------------------------------------------------------------------------------------------------------------
if Bridge.framework == "custom" and type(CustomBridge) == "table" then
    local itemFunctions = { items = true, itemCount = true, removeItem = true, giveItem = true, canCarry = true }
    local aceAdmin = Bridge.isAdmin
    for name, fn in pairs(CustomBridge) do
        if type(fn) == "function" and not (Bridge.ox and itemFunctions[name]) then Bridge[name] = fn end
    end
    if CustomBridge.isAdmin then
        Bridge.isAdmin = function(source, id) return aceAdmin(source, id) or CustomBridge.isAdmin(source, id) == true end
    end
    if CustomBridge.notify then
        Bridge.notify = function(source, kind, text)
            if Config.Notify then return Config.Notify(source, kind, text) end
            return CustomBridge.notify(source, kind, text)
        end
    end
elseif Bridge.framework == "custom" then
    print("[alfa_advanced_store] Config.Framework = \"custom\", mas bridge/custom.lua não carregou")
end

print(("[alfa_advanced_store] base: %s%s"):format(Bridge.framework, Bridge.ox and " + ox_inventory" or ""))
