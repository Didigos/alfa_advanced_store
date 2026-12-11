-----------------------------------------------------------------------------------------------------------------------------------------
-- alfa_advanced_store · idioma
-- Config.Locale escolhe o arquivo de locales/. Falta uma frase no idioma escolhido? Usa a do inglês.
-----------------------------------------------------------------------------------------------------------------------------------------
Locales = Locales or {}

function L(key, ...)
    local pack = Locales[Config.Locale] or Locales["en"] or {}
    local text = (pack.msg or {})[key] or ((Locales["en"] or {}).msg or {})[key] or key
    if select("#", ...) > 0 then
        local ok, formatted = pcall(string.format, text, ...)
        if ok then return formatted end
    end
    return text
end

-- textos da interface (NUI). A chave é o texto em português, então em pt-BR não há tradução: a tela usa a própria chave.
-- Outro idioma: as frases dele, e o inglês onde faltar alguma.
function LocaleUi()
    local result = {}
    local pack = Locales[Config.Locale]
    if not pack or not pack.ui then
        if Config.Locale == "pt-BR" then return result end
        pack = Locales["en"] or {}
    end
    for key, value in pairs(((Locales["en"] or {}).ui) or {}) do result[key] = value end
    for key, value in pairs(pack.ui or {}) do result[key] = value end
    return result
end

