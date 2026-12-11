import { t } from "./i18n"

let currency = "R$"
export const setCurrency = (value?: string) => { if (value) currency = value }

export const money = (value: number | undefined | null) => `${currency} ${Math.round(Number(value) || 0).toLocaleString("pt-BR")}`
export const num = (value: number | undefined | null) => Math.round(Number(value) || 0).toLocaleString("pt-BR")

export const dateTime = (seconds?: number | null) => {
  if (!seconds) return "-"
  const d = new Date(seconds * 1000)
  return d.toLocaleDateString("pt-BR", { day: "2-digit", month: "2-digit" }) + " " + d.toLocaleTimeString("pt-BR", { hour: "2-digit", minute: "2-digit" })
}

export const clock = (seconds?: number | null) => {
  if (!seconds) return "-"
  return new Date(seconds * 1000).toLocaleTimeString("pt-BR", { hour: "2-digit", minute: "2-digit" })
}

export const ago = (seconds?: number | null) => {
  if (!seconds) return "-"
  const diff = Math.max(0, Math.floor(Date.now() / 1000 - seconds))
  if (diff < 60) return t("agora")
  if (diff < 3600) return t("há {n} min", { n: Math.floor(diff / 60) })
  if (diff < 86400) return t("há {n}h", { n: Math.floor(diff / 3600) })
  return dateTime(seconds)
}

export const inMinutes = (seconds?: number | null) => {
  if (!seconds) return "-"
  const diff = Math.max(0, Math.ceil((seconds - Date.now() / 1000) / 60))
  return t("{n} min", { n: diff })
}

export const mmss = (ms: number) => {
  const s = Math.max(0, Math.ceil(ms / 1000))
  return `${String(Math.floor(s / 60)).padStart(2, "0")}:${String(s % 60).padStart(2, "0")}`
}

export const initials = (name: string) =>
  name.split(" ").filter(Boolean).slice(0, 2).map((p) => p[0]?.toUpperCase()).join("") || "?"
