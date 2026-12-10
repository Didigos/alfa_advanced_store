// Textos da interface. A chave é o próprio texto em português; locales/*.lua (tabela ui) manda a tradução quando o script liga.
let dictionary: Record<string, string> = {}

export function setLocale(values: Record<string, string> | null | undefined) {
  dictionary = values && typeof values === "object" ? values : {}
}

export function t(text: string, vars?: Record<string, string | number>) {
  let result = dictionary[text] || text
  if (vars) for (const [key, value] of Object.entries(vars)) result = result.split(`{${key}}`).join(String(value))
  return result
}
