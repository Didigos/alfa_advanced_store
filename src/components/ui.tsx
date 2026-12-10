import { useEffect, useState, type ReactNode } from "react"
import { clsx } from "clsx"
import { motion } from "motion/react"
import { Loader2, X, TriangleAlert } from "lucide-react"
import { t } from "@/lib/i18n"

export const cx = clsx

export function Button({ children, onClick, kind = "secondary", icon, disabled, full, small, type = "button", title }: {
  children?: ReactNode; onClick?: () => void; kind?: "primary" | "secondary" | "danger" | "solidDanger" | "ghost"; icon?: ReactNode; disabled?: boolean; full?: boolean; small?: boolean; type?: "button" | "submit"; title?: string
}) {
  const styles = {
    primary: "bg-primary text-white border-primary font-semibold",
    secondary: "bg-hover text-text border-line",
    danger: "bg-transparent text-danger border-danger-line",
    solidDanger: "bg-red text-white border-red font-semibold",
    ghost: "bg-transparent text-muted border-transparent",
  }[kind]
  return (
    <button type={type} title={title} disabled={disabled} onClick={onClick}
      className={cx("inline-flex items-center justify-center gap-1.5 rounded-lg border whitespace-nowrap cursor-pointer transition-[transform,filter] duration-100 active:scale-[0.97] hover:brightness-[1.04]", small ? "h-7.5 px-2.5 text-[0.6875rem]" : "h-9 px-3.5 text-xs", full && "w-full", disabled && "opacity-50 cursor-not-allowed", styles)}>
      {icon}{children}
    </button>
  )
}

export type Tone = "neutral" | "primary" | "ok" | "warn" | "info" | "danger" | "solid"
export function Chip({ children, tone = "neutral", onClick, active }: { children: ReactNode; tone?: Tone; onClick?: () => void; active?: boolean }) {
  const styles = {
    neutral: active ? "bg-chip text-text border-line" : "bg-hover text-muted border-line",
    primary: "bg-primary-soft text-primary border-primary-line",
    ok: "bg-ok-soft text-ok border-ok-line",
    warn: "bg-warn-soft text-warn border-warn-line",
    info: "bg-info-soft text-info border-info-line",
    danger: "bg-danger-soft text-danger border-danger-line",
    solid: "bg-primary text-white border-primary",
  }[tone]
  return (
    <span onClick={onClick} className={cx("inline-flex items-center gap-1 h-5.5 px-2 rounded-md border text-[0.6875rem] whitespace-nowrap", onClick && "cursor-pointer", styles)}>
      {children}
    </span>
  )
}

export function Card({ children, className, pad = "p-4" }: { children: ReactNode; className?: string; pad?: string }) {
  return <motion.div initial={{ opacity: 0, y: 6 }} animate={{ opacity: 1, y: 0 }} transition={{ duration: 0.22, ease: "easeOut" }} className={cx("bg-card border border-divider rounded-xl", pad, className)}>{children}</motion.div>
}

export function Label({ children, right }: { children: ReactNode; right?: ReactNode }) {
  return (
    <div className="flex items-center justify-between gap-2">
      <div className="text-[0.6875rem] font-semibold tracking-wider uppercase text-faint">{children}</div>
      {right}
    </div>
  )
}

export function Field({ label, children, hint }: { label: string; children: ReactNode; hint?: ReactNode }) {
  return (
    <label className="flex flex-col gap-1.5 min-w-0">
      <span className="text-xs text-muted">{label}</span>
      {children}
      {hint && <span className="text-[0.6875rem] text-faint">{hint}</span>}
    </label>
  )
}

export function Input(props: React.InputHTMLAttributes<HTMLInputElement>) {
  return <input {...props} className={cx("h-9 px-2.5 bg-bg border border-line rounded-lg text-xs text-text outline-none focus:border-primary min-w-0", props.className)} />
}

export function TextArea(props: React.TextareaHTMLAttributes<HTMLTextAreaElement>) {
  return <textarea {...props} className={cx("p-2.5 bg-bg border border-line rounded-lg text-xs text-text outline-none focus:border-primary resize-none leading-relaxed", props.className)} />
}

export function Toggle({ on, onChange, label, disabled }: { on: boolean; onChange?: (v: boolean) => void; label?: ReactNode; disabled?: boolean }) {
  return (
    <span className={cx("inline-flex items-center gap-2 text-xs text-muted", disabled ? "opacity-50" : "cursor-pointer")} onClick={() => !disabled && onChange?.(!on)}>
      <span className={cx("relative inline-block w-8 h-4.5 rounded-full shrink-0 transition-colors duration-200", on ? "bg-primary" : "bg-toggle-off")}>
        <motion.span initial={false} animate={{ x: on ? "0.875rem" : 0 }} transition={{ type: "spring", stiffness: 600, damping: 35 }} className={cx("absolute top-0.5 left-0.5 w-3.5 h-3.5 rounded-full", on ? "bg-white" : "bg-knob-off")} />
      </span>
      {label}
    </span>
  )
}

export function Tabs({ items, active, onChange }: { items: { id: string; label: ReactNode }[]; active: string; onChange: (id: string) => void }) {
  const [group] = useState(() => "tabs-" + Math.random().toString(36).slice(2))
  return (
    <div className="flex gap-1 border-b border-divider shrink-0">
      {items.map((t) => (
        <button key={t.id} onClick={() => onChange(t.id)}
          className={cx("relative px-1 pb-2.5 mr-3 -mb-px text-[0.8125rem] cursor-pointer transition-colors", t.id === active ? "text-text" : "text-faint hover:text-muted")}>
          {t.label}
          {t.id === active && <motion.span layoutId={group} className="absolute left-0 right-0 -bottom-px h-0.5 bg-primary rounded-full" transition={{ type: "spring", stiffness: 500, damping: 40 }} />}
        </button>
      ))}
    </div>
  )
}

export function Stat({ label, value, sub, tone }: { label: string; value: ReactNode; sub?: ReactNode; tone?: "warn" | "ok" | "danger" }) {
  const color = tone === "warn" ? "text-warn" : tone === "ok" ? "text-ok" : tone === "danger" ? "text-danger" : "text-text"
  return (
    <div className="flex-1 min-w-0 px-3.5 py-3 bg-card border border-divider rounded-xl">
      <div className="text-[0.6875rem] text-faint">{label}</div>
      <div className={cx("font-num text-[1.375rem] font-bold mt-0.5 leading-tight", color)}>{value}</div>
      {sub && <div className="text-[0.6875rem] text-faint mt-0.5">{sub}</div>}
    </div>
  )
}

export function Avatar({ name, size = 2.25 }: { name: string; size?: number }) {
  const ini = name.split(" ").filter(Boolean).slice(0, 2).map((p) => p[0]?.toUpperCase()).join("") || "?"
  return (
    <div className="rounded-full bg-chip flex items-center justify-center font-bold text-text shrink-0" style={{ width: `${size}rem`, height: `${size}rem`, fontSize: `${size / 3}rem` }}>
      {ini}
    </div>
  )
}

export function Modal({ children, onClose, width = 30 }: { children: ReactNode; onClose: () => void; width?: number }) {
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => { if (e.key === "Escape") { e.stopPropagation(); onClose() } }
    window.addEventListener("keydown", onKey, true)
    return () => window.removeEventListener("keydown", onKey, true)
  }, [onClose])
  return (
    <motion.div className="absolute inset-0 bg-overlay flex items-center justify-center z-20" onMouseDown={onClose}
      initial={{ opacity: 0 }} animate={{ opacity: 1 }} exit={{ opacity: 0 }} transition={{ duration: 0.15 }}>
      <motion.div onMouseDown={(e) => e.stopPropagation()} className="bg-card border border-line rounded-2xl p-6 flex flex-col gap-4 shadow-2xl max-h-[90%] overflow-auto" style={{ width: `${width}rem` }}
        initial={{ opacity: 0, scale: 0.96, y: 8 }} animate={{ opacity: 1, scale: 1, y: 0 }} exit={{ opacity: 0, scale: 0.97, y: 4 }} transition={{ type: "spring", stiffness: 420, damping: 32 }}>
        {children}
      </motion.div>
    </motion.div>
  )
}

export function ModalTitle({ title, sub, onClose }: { title: string; sub?: ReactNode; onClose?: () => void }) {
  return (
    <div className="flex items-start gap-3">
      <div className="flex-1">
        <div className="font-title text-lg font-extrabold text-text">{title}</div>
        {sub && <div className="text-xs text-faint mt-1">{sub}</div>}
      </div>
      {onClose && <button onClick={onClose} className="text-faint cursor-pointer"><X size={16} /></button>}
    </div>
  )
}

export function Note({ children, icon }: { children: ReactNode; icon?: ReactNode }) {
  return (
    <div className="flex gap-2.5 p-3 bg-bg border border-line rounded-xl text-[0.6875rem] text-muted leading-normal">
      {icon && <span className="shrink-0 mt-px">{icon}</span>}
      <div>{children}</div>
    </div>
  )
}

export function Loading() {
  return <motion.div initial={{ opacity: 0 }} animate={{ opacity: 1 }} transition={{ delay: 0.15 }} className="flex-1 flex items-center justify-center text-faint"><Loader2 className="animate-spin" size={20} /></motion.div>
}

// a chamada falhou: mostra o motivo (em vez de ficar carregando para sempre) e deixa tentar de novo
export function LoadError({ result, onRetry }: { result: unknown; onRetry?: () => void }) {
  const message = (result as { message?: string } | null)?.message || t("Não deu para carregar. Veja o console do servidor (F8 / txAdmin).")
  return (
    <div className="flex-1 flex flex-col items-center justify-center gap-3 py-10 text-center">
      <TriangleAlert size={22} className="text-warn" />
      <div className="text-[0.8125rem] text-text max-w-[28rem] leading-relaxed">{message}</div>
      {onRetry && <Button small onClick={onRetry}>{t("Tentar de novo")}</Button>}
    </div>
  )
}

export function Empty({ children }: { children: ReactNode }) {
  return <div className="py-8 text-center text-xs text-faint">{children}</div>
}

export function Bar({ pct, tone = "primary" }: { pct: number; tone?: "primary" | "warn" | "danger" }) {
  const color = tone === "warn" ? "bg-warn" : tone === "danger" ? "bg-danger" : "bg-primary"
  return (
    <div className="h-1.5 bg-track rounded-full overflow-hidden">
      <motion.div className={cx("h-full rounded-full", color)} initial={false} animate={{ width: `${Math.max(0, Math.min(100, pct))}%` }} transition={{ type: "spring", stiffness: 200, damping: 30 }} />
    </div>
  )
}

export function Kbd({ children }: { children: ReactNode }) {
  return <span className="font-mono text-[0.625rem] text-muted border border-line rounded px-1.5 py-px bg-bg">{children}</span>
}

// pede o motivo antes de uma ação (dinheiro, item, punição)
export function useAsync<T>(fn: () => Promise<T>, deps: unknown[]) {
  const [data, setData] = useState<T | null>(null)
  const [loading, setLoading] = useState(true)
  const [tick, setTick] = useState(0)
  useEffect(() => {
    let alive = true
    setLoading(true)
    fn().then((r) => { if (alive) { setData(r); setLoading(false) } })
    return () => { alive = false }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [...deps, tick])
  return { data, loading, reload: () => setTick((t) => t + 1), setData }
}
