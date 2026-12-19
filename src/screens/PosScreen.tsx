import { useState } from "react"
import { motion } from "motion/react"
import { CreditCard, Receipt, UserRound, Users } from "lucide-react"
import { Button, Chip, Empty, Stat, cx } from "@/components/ui"
import { EscHint, ThemeButton, useEscape } from "@/components/common"
import { call, useNuiEvent } from "@/lib/nui"
import { feedback, useStore } from "@/lib/store"
import { ago, money } from "@/lib/format"
import { t } from "@/lib/i18n"
import type { Method, PosView, QueueEntry } from "@/lib/types"

const METHOD_LABEL: Record<Method, string> = { cash: "Dinheiro", bank: "Débito", card: "Cartão" }

// caixa (PDV): o funcionário vê a fila, escolhe o cliente, dá desconto e cobra
export function PosScreen({ view: initial }: { view: PosView }) {
  const close = useStore((s) => s.close)
  const [view, setView] = useState(initial)
  const [selected, setSelected] = useState<number | null>(initial.queue[0]?.source ?? null)
  const [discount, setDiscount] = useState(0)
  const [method, setMethod] = useState<Method | null>(null)
  const [waiting, setWaiting] = useState(false)

  useEscape(() => close())

  useNuiEvent<QueueEntry[]>("posQueue", (queue) => {
    const list = Array.isArray(queue) ? queue : []
    setView((v) => ({ ...v, queue: list }))
    if (!list.some((e) => e.source === selected)) { setSelected(list[0]?.source ?? null); setWaiting(false); setDiscount(0); setMethod(null) }
  })
  useNuiEvent<PosView>("posData", (pos) => {
    setView(pos)
    setWaiting(false)
    if (!pos.queue.some((e) => e.source === selected)) { setSelected(pos.queue[0]?.source ?? null); setDiscount(0); setMethod(null) }
  })

  const entry = view.queue.find((e) => e.source === selected) || null
  const currentMethod: Method = method || entry?.method || "cash"
  const subtotal = entry?.total || 0
  const total = Math.max(0, Math.round(subtotal * (100 - discount) / 100))
  const steps = [0, 5, 10, 15, 20, 50, 100].filter((d) => d <= view.maxDiscount)

  const pick = (source: number) => { setSelected(source); setDiscount(0); setMethod(null); setWaiting(false) }

  const charge = async () => {
    if (!entry) return
    setWaiting(true)
    const r = await call("pos:charge", { customer: entry.source, discount, method: currentMethod })
    if (!feedback(r)) setWaiting(false)
  }
  const release = async () => {
    if (!entry) return
    const r = await call<{ pos: PosView }>("pos:release", { customer: entry.source })
    if (feedback(r, t("Cliente mandado para o autoatendimento.")) && r.success) setView(r.pos)
  }

  return (
    <motion.div className="fixed inset-0 flex items-center justify-center" initial={{ opacity: 0 }} animate={{ opacity: 1 }} exit={{ opacity: 0 }}>
      <motion.div initial={{ scale: 0.97, y: 12 }} animate={{ scale: 1, y: 0 }} exit={{ scale: 0.98, y: 6 }} transition={{ type: "spring", stiffness: 380, damping: 32 }}
        className="w-[72rem] h-[42.5rem] bg-panel border border-line rounded-2xl overflow-hidden flex flex-col shadow-2xl">
        <header className="h-16 shrink-0 flex items-center gap-4 px-6 border-b border-divider">
          <div className="size-10 rounded-xl bg-nav flex items-center justify-center text-nav-text"><Receipt size={20} /></div>
          <div className="flex-1 min-w-0">
            <div className="font-title font-extrabold text-lg text-text truncate">{view.register ? t("Caixa {n} · {shop}", { n: view.register, shop: view.shopName }) : t("Caixa · {shop}", { shop: view.shopName })}</div>
            <div className="text-xs text-muted truncate">{t("{name} ({role}) · desconto até {d}%", { name: view.name, role: view.role, d: view.maxDiscount })}{!view.city && view.commissionMode === "team" ? " · " + t("comissão dividida com a equipe online") : !view.city && view.commission > 0 ? " · " + t("comissão {c}%", { c: view.commission }) : ""}</div>
          </div>
          <ThemeButton />
          <EscHint />
        </header>

        <div className="flex-1 flex min-h-0">
          <aside className="w-[19rem] shrink-0 border-r border-divider p-4 flex flex-col gap-3 bg-bg">
            <div className="flex items-center justify-between">
              <div className="text-[0.6875rem] font-bold tracking-wider uppercase text-faint">{t("Fila")}</div>
              <Chip tone={view.queue.length ? "primary" : "neutral"}><Users size={11} />{view.queue.length}</Chip>
            </div>
            <div className="flex-1 overflow-auto flex flex-col gap-2">
              {view.queue.length === 0 && <Empty>{t("Ninguém na fila. Quando um cliente clicar em “Levar ao caixa”, ele aparece aqui.")}</Empty>}
              {view.queue.map((e, i) => (
                <button key={e.source} onClick={() => pick(e.source)}
                  className={cx("text-left rounded-xl p-3 border cursor-pointer bg-card", e.source === selected ? "border-2 border-primary" : "border-line")}>
                  <div className="flex items-center gap-2">
                    <span className="font-num font-bold text-sm text-faint w-4">{i + 1}</span>
                    <div className="flex-1 min-w-0 text-[0.8125rem] font-semibold text-text truncate">{e.name}</div>
                    <span className="font-num font-bold text-base text-text">{money(e.total)}</span>
                  </div>
                  <div className="text-[0.6875rem] text-muted mt-0.5 pl-6">{t("{n} itens · {m} · {ago}", { n: e.lines.reduce((s, l) => s + l.amount, 0), m: t(METHOD_LABEL[e.method]), ago: ago(e.at) })}</div>
                </button>
              ))}
            </div>
            <div className="grid grid-cols-2 gap-2">
              <Stat label={t("Vendas no turno")} value={view.stats.sales} />
              <Stat label={view.city ? t("Total vendido") : t("Sua comissão")} value={money(view.city ? view.stats.total : view.stats.commission)} />
            </div>
          </aside>

          <main className="flex-1 min-w-0 p-5 flex flex-col gap-4">
            {!entry ? (
              <div className="flex-1 flex flex-col items-center justify-center gap-2 text-faint">
                <UserRound size={34} strokeWidth={1.3} />
                <div className="text-xs">{t("Escolha um cliente da fila.")}</div>
              </div>
            ) : (
              <>
                <div className="flex items-baseline justify-between">
                  <div className="font-title font-extrabold text-base text-text">{entry.name}</div>
                  <div className="text-xs text-muted">{t("Passaporte {id}", { id: entry.id })}</div>
                </div>
                <div className="flex-1 overflow-auto border border-divider rounded-xl">
                  <table className="w-full text-xs">
                    <thead className="text-faint text-[0.6875rem] uppercase tracking-wider">
                      <tr className="border-b border-divider"><th className="text-left font-semibold p-2.5">{t("Produto")}</th><th className="p-2.5 font-semibold">{t("Qtd")}</th><th className="text-right p-2.5 font-semibold">{t("Preço")}</th><th className="text-right p-2.5 font-semibold">{t("Total")}</th></tr>
                    </thead>
                    <tbody>
                      {entry.lines.map((l) => (
                        <tr key={l.item} className="border-b border-divider last:border-0 text-text">
                          <td className="p-2.5">{l.label}</td>
                          <td className="p-2.5 text-center font-num font-bold text-sm">{l.amount}</td>
                          <td className="p-2.5 text-right font-num text-sm">{money(l.price)}</td>
                          <td className="p-2.5 text-right font-num font-bold text-sm">{money(l.total)}</td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>

                <div className="grid grid-cols-2 gap-4">
                  <div className="flex flex-col gap-1.5">
                    <div className="text-[0.6875rem] font-bold tracking-wider uppercase text-faint">{t("Desconto")}</div>
                    <div className="flex gap-1.5 flex-wrap">
                      {steps.map((d) => (
                        <button key={d} onClick={() => setDiscount(d)} className={cx("h-8 px-3 rounded-lg text-xs cursor-pointer border font-num font-bold", discount === d ? "border-2 border-primary bg-sel text-nav-text" : "border-line bg-panel text-text")}>{d}%</button>
                      ))}
                    </div>
                  </div>
                  <div className="flex flex-col gap-1.5">
                    <div className="text-[0.6875rem] font-bold tracking-wider uppercase text-faint">{t("Pagamento")}</div>
                    <div className="flex gap-1.5">
                      {(["cash", "bank", "card"] as Method[]).filter((m) => view.payments[m]).map((m) => (
                        <button key={m} onClick={() => setMethod(m)} className={cx("h-8 px-3 rounded-lg text-xs cursor-pointer border", currentMethod === m ? "border-2 border-primary bg-sel text-nav-text font-bold" : "border-line bg-panel text-text font-semibold")}>{t(METHOD_LABEL[m])}</button>
                      ))}
                    </div>
                  </div>
                </div>

                <div className="flex items-center gap-4 bg-bg rounded-xl p-4">
                  <div className="flex-1 text-xs text-muted flex flex-col gap-1">
                    <div className="flex justify-between w-56"><span>{t("Subtotal")}</span><span className="font-num font-bold text-sm text-text">{money(subtotal)}</span></div>
                    {discount > 0 && <div className="flex justify-between w-56"><span>{t("Desconto {d}%", { d: discount })}</span><span className="font-num font-bold text-sm text-warn">- {money(subtotal - total)}</span></div>}
                  </div>
                  <div className="text-right mr-2">
                    <div className="text-[0.6875rem] text-faint">{t("Cobrar")}</div>
                    <div className="font-num font-bold text-3xl text-text leading-none">{money(total)}</div>
                  </div>
                  <div className="flex flex-col gap-2 w-56">
                    <Button kind="primary" full disabled={waiting} onClick={charge} icon={<CreditCard size={14} />}>{waiting ? t("Esperando o cliente aceitar…") : t("Cobrar cliente")}</Button>
                    <Button small full kind="ghost" disabled={waiting} onClick={release}>{t("Mandar para o autoatendimento")}</Button>
                  </div>
                </div>
              </>
            )}
          </main>
        </div>
      </motion.div>
    </motion.div>
  )
}
