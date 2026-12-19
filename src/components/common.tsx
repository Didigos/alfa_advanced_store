import { useEffect, useState, type ReactNode } from "react"
import { AnimatePresence, motion } from "motion/react"
import { CheckCircle2, Info, Moon, Package, Sun, XCircle } from "lucide-react"
import { cx } from "./ui"
import { useStore } from "@/lib/store"
import { t } from "@/lib/i18n"

// imagem do item (ou uma caixinha quando não tem)
export function ItemThumb({ src, fallback, size = "md" }: { src?: string; fallback?: string; size?: "sm" | "md" | "lg" }) {
  // Tenta a imagem principal, depois a reserva (pasta do inventário) e por fim o ícone de caixa
  const list = [src, fallback].filter((u, i, a): u is string => !!u && a.indexOf(u) === i)
  const key = list.join("|")
  const [state, setState] = useState({ key, step: 0 })
  const step = state.key === key ? state.step : 0
  const current = list[step]
  const box = size === "lg" ? "h-20" : size === "sm" ? "size-9" : "size-11"
  return (
    <div className={cx("rounded-lg bg-hover flex items-center justify-center shrink-0 overflow-hidden", box, size === "lg" && "w-full")}>
      {current ? <img key={current} src={current} onError={() => setState({ key, step: step + 1 })} className="max-h-[85%] max-w-[85%] object-contain" /> : <Package size={size === "lg" ? 30 : 18} className="text-faint" strokeWidth={1.5} />}
    </div>
  )
}

export function ThemeButton() {
  const theme = useStore((s) => s.theme)
  const toggle = useStore((s) => s.toggleTheme)
  return (
    <button onClick={toggle} title={theme === "claro" ? t("Tema escuro") : t("Tema claro")} aria-label={theme === "claro" ? t("Tema escuro") : t("Tema claro")}
      className="size-9 rounded-lg border border-line bg-panel flex items-center justify-center text-text cursor-pointer hover:bg-hover">
      {theme === "claro" ? <Moon size={15} /> : <Sun size={15} />}
    </button>
  )
}

export function EscHint() {
  return <div className="text-[0.6875rem] text-faint border border-line rounded-md px-2.5 py-1.5 whitespace-nowrap">{t("Esc para fechar")}</div>
}

export function Logo() {
  const brand = useStore((s) => s.brand)
  const theme = useStore((s) => s.theme)
  const src = theme === "claro" ? brand.logo?.light : brand.logo?.dark || brand.logo?.light
  if (src) return <img src={src} alt={brand.name} className="w-[9.5rem] h-auto mx-2 mb-4" />
  return <div className="font-title font-extrabold text-[0.95rem] text-text px-2.5 mb-4 leading-tight">{brand.name}</div>
}

export function Toaster() {
  const toasts = useStore((s) => s.toasts)
  return (
    <div className="fixed top-6 left-1/2 -translate-x-1/2 z-[60] flex flex-col gap-2 items-center pointer-events-none">
      <AnimatePresence>
        {toasts.map((toast) => (
          <motion.div key={toast.id} initial={{ opacity: 0, y: -10 }} animate={{ opacity: 1, y: 0 }} exit={{ opacity: 0, y: -6 }}
            className="flex items-center gap-2.5 bg-hud border border-line rounded-xl px-4 py-2.5 shadow-xl text-xs text-text min-w-[16rem]">
            {toast.kind === "success" ? <CheckCircle2 size={16} className="text-ok" /> : toast.kind === "error" ? <XCircle size={16} className="text-danger" /> : <Info size={16} className="text-info" />}
            {toast.text}
          </motion.div>
        ))}
      </AnimatePresence>
    </div>
  )
}

// fecha com Esc (as telas maiores usam)
export function useEscape(onEscape: () => void, enabled = true) {
  useEffect(() => {
    if (!enabled) return
    const onKey = (e: KeyboardEvent) => { if (e.key === "Escape") onEscape() }
    window.addEventListener("keydown", onKey)
    return () => window.removeEventListener("keydown", onKey)
  }, [onEscape, enabled])
}

export type NavItem = { id: string; label: string; icon?: ReactNode; section?: string; badge?: ReactNode }

// tablet com menu lateral (dono, funcionários e staff)
export function Tablet({ nav, active, onNav, header, top, children, footer }: {
  nav: NavItem[]; active: string; onNav: (id: string) => void; header: ReactNode; top?: ReactNode; children: ReactNode; footer?: ReactNode
}) {
  return (
    <motion.div className="fixed inset-0 flex items-center justify-center" initial={{ opacity: 0 }} animate={{ opacity: 1 }} exit={{ opacity: 0 }}>
      <motion.div initial={{ scale: 0.96, y: 14 }} animate={{ scale: 1, y: 0 }} exit={{ scale: 0.97, y: 8 }} transition={{ type: "spring", stiffness: 380, damping: 32 }}
        className="w-[85rem] h-[51.25rem] bg-bezel rounded-[1.75rem] p-4 shadow-2xl">
        <div className="relative w-full h-full bg-bg rounded-2xl overflow-hidden flex">
          <nav className="w-[14.5rem] shrink-0 bg-panel border-r border-divider px-3.5 py-5 flex flex-col gap-0.5">
            <Logo />
            {top}
            {nav.map((item) => (
              <div key={item.id}>
                {item.section && <div className="text-[0.6875rem] font-bold tracking-wider uppercase text-faint px-2.5 pt-3.5 pb-1.5">{item.section}</div>}
                <button onClick={() => onNav(item.id)}
                  className={cx("w-full flex items-center gap-2.5 rounded-lg px-2.5 py-2 text-[0.8125rem] text-left cursor-pointer transition-colors",
                    item.id === active ? "bg-nav text-nav-text font-semibold" : "text-text hover:bg-hover")}>
                  <span className={cx("shrink-0", item.id === active ? "text-nav-text" : "text-faint")}>{item.icon}</span>
                  <span className="flex-1">{item.label}</span>
                  {item.badge}
                </button>
              </div>
            ))}
            <div className="flex-1" />
            {footer}
          </nav>
          <div className="flex-1 min-w-0 flex flex-col">
            <header className="h-[3.75rem] shrink-0 flex items-center gap-3 px-6 bg-panel border-b border-divider">
              {header}
              <ThemeButton />
              <EscHint />
            </header>
            <main className="flex-1 min-h-0 overflow-auto px-6 py-5">{children}</main>
          </div>
        </div>
      </motion.div>
    </motion.div>
  )
}

export function HeaderTitle({ title, sub }: { title: ReactNode; sub?: ReactNode }) {
  return (
    <div className="flex-1 min-w-0">
      <div className="font-title font-extrabold text-lg text-text truncate">{title}</div>
      {sub && <div className="text-xs text-muted truncate">{sub}</div>}
    </div>
  )
}

// pergunta o motivo antes de uma ação da staff
export function useReason() {
  const [state, setState] = useState<{ title: string; resolve: (v: string | null) => void } | null>(null)
  const ask = (title: string) => new Promise<string | null>((resolve) => setState({ title, resolve }))
  return { state, ask, done: (value: string | null) => { state?.resolve(value); setState(null) } }
}
