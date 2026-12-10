import { create } from "zustand"
import type { Brand, Mission, PaymentRequest, Prompt } from "./types"
import { nui } from "./nui"

export type Screen = "shop" | "pos" | "manage" | "admin"
export type Toast = { id: number; kind: "success" | "error" | "info"; text: string }
export type Theme = "claro" | "escuro"

const THEME_KEY = "alfa_advanced_store:tema"

interface State {
  screen: Screen | null
  data: unknown
  brand: Brand
  theme: Theme
  prompt: Prompt | null
  mission: Mission | null
  robbery: { kind: string; time: number; started: number } | null
  progress: { text: string; time: number; started: number } | null
  payment: PaymentRequest | null
  marking: string | null
  toasts: Toast[]
  open: (screen: Screen, data: unknown) => void
  close: (notify?: boolean) => void
  setData: (data: unknown) => void
  toggleTheme: () => void
  toast: (kind: Toast["kind"], text: string) => void
  set: (patch: Partial<State>) => void
}

let nextToast = 1

export const useStore = create<State>((set, get) => ({
  screen: null,
  data: null,
  brand: { name: "Lojas da cidade" },
  theme: (localStorage.getItem(THEME_KEY) as Theme) || "claro",
  prompt: null,
  mission: null,
  robbery: null,
  progress: null,
  payment: null,
  marking: null,
  toasts: [],
  open: (screen, data) => set({ screen, data }),
  close: (notify = true) => {
    const was = get().screen
    set({ screen: null, data: null })
    if (notify && was) nui("close")
  },
  setData: (data) => set({ data }),
  toggleTheme: () => {
    const theme = get().theme === "claro" ? "escuro" : "claro"
    localStorage.setItem(THEME_KEY, theme)
    set({ theme })
  },
  toast: (kind, text) => {
    const id = nextToast++
    set({ toasts: [...get().toasts, { id, kind, text }].slice(-3) })
    setTimeout(() => set({ toasts: get().toasts.filter((x) => x.id !== id) }), 3500)
  },
  set: (patch) => set(patch),
}))

// mostra o resultado de uma ação: erro sempre, sucesso só se tiver texto
export function feedback(result: { success: boolean; message?: string }, okText?: string) {
  if (!result.success) useStore.getState().toast("error", result.message || "Não deu certo.")
  else if (okText) useStore.getState().toast("success", okText)
  return result.success
}
