import { useEffect, useRef } from "react"
import { AnimatePresence } from "motion/react"
import { Toaster } from "@/components/common"
import { ShopScreen } from "@/screens/ShopScreen"
import { PosScreen } from "@/screens/PosScreen"
import { ManageApp } from "@/screens/ManageApp"
import { AdminApp } from "@/screens/AdminApp"
import { Hud, PaymentModal } from "@/screens/Hud"
import { isBrowser, useNuiEvent } from "@/lib/nui"
import { alarm, type AlarmMessage } from "@/lib/alarm"
import { useStore, type Screen } from "@/lib/store"
import { setLocale } from "@/lib/i18n"
import { setCurrency } from "@/lib/format"
import { bootstrapMock } from "@/lib/mock"
import type { AdminPayload, Mission, PaymentRequest, PosView, Prompt, ShopView, UiPayload } from "@/lib/types"

export default function App() {
  const screen = useStore((s) => s.screen)
  const data = useStore((s) => s.data)
  const theme = useStore((s) => s.theme)
  const marking = useStore((s) => s.marking)
  const set = useStore((s) => s.set)
  const open = useStore((s) => s.open)
  const close = useStore((s) => s.close)
  const toast = useStore((s) => s.toast)

  useNuiEvent<UiPayload>("ui", (ui) => {
    setLocale(ui?.locale)
    setCurrency(ui?.currency)
    if (ui?.brand) set({ brand: ui.brand })
  })
  useNuiEvent<{ screen: Screen; data: unknown }>("open", (p) => open(p.screen, p.data))
  useNuiEvent("close", () => close(false))
  useNuiEvent<AlarmMessage>("alarm", alarm)
  useNuiEvent<{ kind: "success" | "error" | "info" | "warning"; text: string }>("toast", (p) => toast(p.kind === "warning" ? "info" : p.kind, p.text))
  useNuiEvent<Prompt | false>("prompt", (p) => set({ prompt: p || null }))
  useNuiEvent<Omit<Mission, "receivedAt"> | false>("mission", (m) => set({ mission: m ? { ...m, receivedAt: Date.now() } : null }))
  useNuiEvent<{ text: string; time: number } | false>("progress", (p) => set({ progress: p ? { ...p, started: Date.now() } : null }))
  useNuiEvent<{ kind: string; time: number } | false>("robbery", (r) => set({ robbery: r ? { kind: r.kind, time: r.time, started: Date.now() } : null }))
  useNuiEvent<PaymentRequest>("payment", (p) => set({ payment: p }))
  useNuiEvent<{ label: string } | false>("marking", (m) => set({ marking: m ? m.label || "-" : null }))

  useEffect(() => {
    if (!isBrowser()) return
    bootstrapMock(open, () => {
      const now = Date.now()
      set({ prompt: { key: "E", text: "Abrir loja", sub: "Conveniência 24h", key2: "G", text2: "Abrir caixa" },
        mission: { order: "PD4410", shopName: "Conveniência 24h", crates: 8, delivered: 3, loaded: 8, cancelKey: "F7", pay: 120, step: "drive", endsAt: now + 1260000, now, receivedAt: now },
        robbery: { kind: "register", time: 20, started: now } })
    })
  }, [open, set])

  // FiveM: depois do SetNuiFocus a página ainda não recebe teclado até o primeiro clique.
  // Sem isso o Esc só funciona depois de clicar em algo. Damos o foco assim que uma tela abre.
  const rootRef = useRef<HTMLDivElement>(null)
  useEffect(() => {
    if (!screen) return
    const grab = () => {
      window.focus()
      const active = document.activeElement
      if (!active || active === document.body) rootRef.current?.focus({ preventScroll: true })
    }
    grab()
    const timers = [50, 200, 500].map((ms) => setTimeout(grab, ms))
    return () => timers.forEach(clearTimeout)
  }, [screen])

  const key = screen ? screen + ":" + ((data as { id?: number; shopId?: number })?.id ?? (data as { shopId?: number })?.shopId ?? "") : ""

  return (
    <div ref={rootRef} tabIndex={-1} className={`theme-${theme} fixed inset-0 font-sans text-text select-none outline-none`} style={{ background: isBrowser() ? (theme === "claro" ? "#dfe5ee" : "#060a14") : "transparent" }}>
      <div style={{ visibility: marking ? "hidden" : "visible" }}>
        <AnimatePresence mode="wait">
          {screen === "shop" && <ShopScreen key={key} view={data as ShopView} />}
          {screen === "pos" && <PosScreen key={key} view={data as PosView} />}
          {screen === "manage" && <ManageApp key={key} payload={data as { shops: [] }} />}
          {screen === "admin" && <AdminApp key={key} payload={data as AdminPayload} />}
        </AnimatePresence>
      </div>
      <Hud />
      <PaymentModal />
      <Toaster />
    </div>
  )
}
