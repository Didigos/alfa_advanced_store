-----------------------------------------------------------------------------------------------------------------------------------------
-- alfa_advanced_store · base própria (Config.Framework = "custom")
-- Use este arquivo se a sua base não é vRP, QBCore, Qbox nem ESX (ou é uma delas muito modificada).
-- Preencha cada função com as chamadas da sua base. O resto do script só usa estas funções (veja bridge/server.lua).
-- "id" é o identificador do personagem; "source" é o id do jogador no servidor.
-- Se o servidor usa ox_inventory, as funções de ITENS daqui são ignoradas.
-----------------------------------------------------------------------------------------------------------------------------------------
CustomBridge = {}

-- JOGADOR ------------------------------------------------------------------------------------------------------------------------------
function CustomBridge.getId(source) return GetPlayerIdentifierByType(source, "license") end
function CustomBridge.getSource(id)
    for _, player in ipairs(GetPlayers()) do
        if GetPlayerIdentifierByType(player, "license") == id then return tonumber(player) end
    end
end
function CustomBridge.name(id) return nil end                         -- nome completo do personagem
function CustomBridge.isAdmin(source, id) return false end             -- a ace Config.Admin.ace já libera antes

-- ITENS --------------------------------------------------------------------------------------------------------------------------------
function CustomBridge.items() return {} end                            -- { { id, name, image, weight } }
function CustomBridge.itemCount(id, source, item) return 0 end
function CustomBridge.canCarry(id, source, lines) return true end      -- lines = { { item, amount } }
function CustomBridge.giveItem(id, source, item, amount) return false end
function CustomBridge.removeItem(id, source, item, amount) return false end

-- DINHEIRO -----------------------------------------------------------------------------------------------------------------------------
function CustomBridge.balance(id, source, account) return 0 end        -- account = "cash" | "bank"
function CustomBridge.charge(id, source, method, amount) return false end   -- method = "cash" | "bank" | "card"
function CustomBridge.pay(id, source, amount, account) return false end     -- account = "cash" | "bank" | "dirty"

-- POLÍCIA E ORGANIZAÇÕES ---------------------------------------------------------------------------------------------------------------
function CustomBridge.policeSources() return {} end                    -- sources dos policiais em serviço
function CustomBridge.orgRole(id, source, group) return nil end        -- "owner" | "manager" | nil
function CustomBridge.ownedOrgs(id, source) return {} end              -- { { group, label } } onde o jogador é Dono
function CustomBridge.hasGroup(id, source, group) return false end           -- está no grupo/job?

-- NOTIFICAÇÃO --------------------------------------------------------------------------------------------------------------------------
function CustomBridge.notify(source, kind, text)
    TriggerClientEvent("chat:addMessage", source, { args = { "Lojas", text } })
end
