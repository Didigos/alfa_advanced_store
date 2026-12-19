import { useEffect, useState } from "react"
import { AnimatePresence, motion } from "motion/react"
import { Crosshair, Siren, Truck } from "lucide-react"
import { Bar, Button, Kbd, cx } from "@/components/ui"
import { call, nui } from "@/lib/nui"
import { feedback, useStore } from "@/lib/store"
import { mmss, money } from "@/lib/format"
import { t } from "@/lib/i18n"

// relógio que anda sozinho (barras de progresso e tempo da missão)
function useNow(active: boolean) {
  const [now, setNow] = useState(() => Date.now())
  useEffect(() => {
    if (!active) return
    const id = setInterval(() => setNow(Date.now()), 100)
    return () => clearInterval(id)
  }, [active])
  return now
}

const glass = "bg-hud border border-line rounded-2xl shadow-xl backdrop-blur-md"

export function Hud() {
  const prompt = useStore((s) => s.prompt)
  const mission = useStore((s) => s.mission)
  const robbery = useStore((s) => s.robbery)
  const progress = useStore((s) => s.progress)
  const marking = useStore((s) => s.marking)
  const now = useNow(!!(mission || robbery || progress))

  return (
    <>
      <AnimatePresence>
        {prompt && !marking && (
          <motion.div key="prompt" initial={{ opacity: 0, y: 10 }} animate={{ opacity: 1, y: 0 }} exit={{ opacity: 0, y: 8 }}
            className={cx(glass, "fixed bottom-[9%] left-1/2 -translate-x-1/2 px-4 py-3 flex items-center gap-4")}>
            <div className="flex items-center gap-2.5">
              <span className={cx("size-8 rounded-lg flex items-center justify-center font-num font-bold text-base text-white", prompt.danger ? "bg-red" : "bg-primary")}>{prompt.key}</span>
              <div><div className="text-[0.8125rem] font-semibold text-text">{prompt.text}</div>{prompt.sub && <div className="text-[0.6875rem] text-muted">{prompt.sub}</div>}</div>
            </div>
            {prompt.key2 && (
              <div className="flex items-center gap-2.5 pl-4 border-l border-line">
                <span className="size-8 rounded-lg flex items-center justify-center font-num font-bold text-base text-text bg-chip">{prompt.key2}</span>
                <div className="text-[0.8125rem] font-semibold text-text">{prompt.text2}</div>
              </div>
            )}
          </motion.div>
        )}

        {mission && (
          <motion.div key="mission" initial={{ opacity: 0, x: 20 }} animate={{ opacity: 1, x: 0 }} exit={{ opacity: 0, x: 16 }}
            className={cx(glass, "fixed top-[22%] right-6 w-[19rem] p-4 flex flex-col gap-2.5")}>
            <div className="flex items-center gap-2.5">
              <div className="size-9 rounded-xl bg-primary-soft text-primary flex items-center justify-center"><Truck size={18} /></div>
              <div className="flex-1 min-w-0">
                <div className="text-[0.8125rem] font-bold text-text truncate">{t("Entrega · {shop}", { shop: mission.shopName })}</div>
                <div className="text-[0.6875rem] text-muted">{mission.step === "go" ? t("Vá até o atacadista") : mission.step === "loading" ? t("Coloque as caixas no veículo") : t("Leve as caixas até a doca")}{(mission.trip || 1) > 1 ? " · " + t("viagem {n}", { n: mission.trip || 1 }) : ""}</div>
              </div>
              <div className="font-num font-bold text-lg text-text">{mmss(mission.endsAt - (mission.now + (now - mission.receivedAt)))}</div>
            </div>
            {(() => {
              const loaded = mission.loaded || 0
              return (
                <>
                  <Bar pct={(mission.delivered / Math.max(1, mission.crates)) * 100} />
                  <div className="flex justify-between text-[0.6875rem] text-muted">
                    <span>{t("{a} de {b} caixas entregues", { a: mission.delivered, b: mission.crates })}</span>
                    <span>{loaded > 0 ? t("{n} no veículo", { n: loaded }) : ""}</span>
                  </div>
                  <div className="flex justify-between items-center text-[0.6875rem]">
                    <span className="flex items-center gap-1.5 text-faint">{t("Aperte")}<Kbd>{mission.cancelKey || "F7"}</Kbd>{t("para cancelar")}</span>
                    <span className="text-muted">{t("Você ganha {v}", { v: money(mission.pay) })}</span>
                  </div>
                </>
              )
            })()}
          </motion.div>
        )}

        {robbery && (
          <motion.div key="robbery" initial={{ opacity: 0, y: 10 }} animate={{ opacity: 1, y: 0 }} exit={{ opacity: 0, y: 8 }}
            className={cx(glass, "fixed bottom-[16%] left-1/2 -translate-x-1/2 w-[22rem] p-4 flex flex-col gap-2.5")}>
            <div className="flex items-center gap-2.5">
              <div className="size-9 rounded-xl bg-danger-soft text-danger flex items-center justify-center"><Siren size={18} /></div>
              <div className="flex-1">
                <div className="text-[0.8125rem] font-bold text-danger">{robbery.kind === "safe" ? t("Abrindo o cofre") : t("Esvaziando o caixa")}</div>
                <div className="text-[0.6875rem] text-muted">{t("Não se afaste. X cancela.")}</div>
              </div>
              <div className="font-num font-bold text-lg text-text">{mmss(robbery.time * 1000 - (now - robbery.started))}</div>
            </div>
            <Bar tone="danger" pct={((now - robbery.started) / (robbery.time * 1000)) * 100} />
          </motion.div>
        )}

        {progress && (
          <motion.div key="progress" initial={{ opacity: 0, y: 10 }} animate={{ opacity: 1, y: 0 }} exit={{ opacity: 0, y: 8 }}
            className={cx(glass, "fixed bottom-[16%] left-1/2 -translate-x-1/2 w-[20rem] p-3.5 flex flex-col gap-2")}>
            <div className="text-xs font-semibold text-text">{progress.text}</div>
            <Bar pct={((now - progress.started) / (progress.time * 1000)) * 100} />
          </motion.div>
        )}

        {marking && (
          <motion.div key="marking" initial={{ opacity: 0, y: -10 }} animate={{ opacity: 1, y: 0 }} exit={{ opacity: 0, y: -8 }}
            className={cx(glass, "fixed top-8 left-1/2 -translate-x-1/2 px-4 py-3 flex items-center gap-3")}>
            <Crosshair size={16} className="text-primary" />
            <div className="text-[0.8125rem] text-text">{t("Marcando: {l}", { l: marking })}</div>
            <div className="flex items-center gap-1.5 text-[0.6875rem] text-muted"><Kbd>E</Kbd>{t("marca aqui")}<Kbd>Backspace</Kbd>{t("cancela")}</div>
          </motion.div>
        )}
      </AnimatePresence>
    </>
  )
}

// o caixa cobrou: o cliente aceita ou recusa
export function PaymentModal() {
  const payment = useStore((s) => s.payment)
  const screen = useStore((s) => s.screen)
  const set = useStore((s) => s.set)
  const [busy, setBusy] = useState(false)
  if (!payment) return null
  const methodLabel = payment.method === "cash" ? t("Dinheiro") : payment.method === "bank" ? t("Débito") : t("Cartão")
  const answer = async (accept: boolean) => {
    setBusy(true)
    const r = await call<{ tx?: string; total?: number }>("payment:respond", { accept })
    setBusy(false)
    set({ payment: null })
    if (accept && feedback(r, r.success ? t("Pago: {v}", { v: money(r.total) }) : undefined) && screen === "shop") useStore.getState().close()
    if (!screen) nui("paymentDone")
  }
  return (
    <div className="fixed inset-0 bg-overlay flex items-center justify-center z-50">
      <motion.div initial={{ opacity: 0, scale: 0.96, y: 8 }} animate={{ opacity: 1, scale: 1, y: 0 }} className="w-[26rem] bg-card border border-line rounded-2xl p-6 flex flex-col gap-4 shadow-2xl">
        <div>
          <div className="font-title font-extrabold text-lg text-text">{t("{c} está cobrando você", { c: payment.cashier })}</div>
          <div className="text-xs text-muted mt-1">{payment.shopName} · {methodLabel}</div>
        </div>
        <div className="flex flex-col gap-1.5 max-h-48 overflow-auto text-xs">
          {payment.lines.map((l) => (
            <div key={l.item} className="flex justify-between text-text"><span>{l.amount}× {l.label}</span><span className="font-num font-bold text-sm">{money(l.total)}</span></div>
          ))}
        </div>
        <div className="bg-bg rounded-xl p-3 text-xs text-muted flex flex-col gap-1">
          {payment.discount > 0 && <div className="flex justify-between"><span>{t("Subtotal")}</span><span className="font-num text-sm">{money(payment.subtotal)}</span></div>}
          {payment.discount > 0 && <div className="flex justify-between"><span>{t("Desconto {d}%", { d: payment.discount })}</span><span className="font-num text-sm text-ok">- {money(payment.subtotal - payment.total)}</span></div>}
          <div className="flex justify-between items-baseline"><span className="font-semibold text-text">{t("Total")}</span><span className="font-num font-bold text-2xl text-text">{money(payment.total)}</span></div>
        </div>
        <div className="flex gap-2">
          <Button full disabled={busy} onClick={() => answer(false)}>{t("Recusar")}</Button>
          <Button full kind="primary" disabled={busy} onClick={() => answer(true)}>{t("Pagar {v}", { v: money(payment.total) })}</Button>
        </div>
      </motion.div>
    </div>
  )
}
