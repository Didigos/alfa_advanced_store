import { useMemo, useState } from "react"
import { AnimatePresence, motion } from "motion/react"
import { Check, Clock, History, Minus, Plus, Search, ShoppingBag, Star, Store, Tag, X } from "lucide-react"
import { Button, Chip, Input, Modal, ModalTitle, Note, cx } from "@/components/ui"
import { EscHint, ItemThumb, ThemeButton, useEscape } from "@/components/common"
import { call } from "@/lib/nui"
import { feedback, useStore } from "@/lib/store"
import { money, num } from "@/lib/format"
import { t } from "@/lib/i18n"
import type { Method, ShopProduct, ShopView } from "@/lib/types"

const FAV_KEY = "alfa_advanced_store:favoritos"
const loadFavs = (): string[] => { try { return JSON.parse(localStorage.getItem(FAV_KEY) || "[]") } catch { return [] } }

type Cart = Record<string, number>

export function ShopScreen({ view: initial }: { view: ShopView }) {
  const close = useStore((s) => s.close)
  const open = useStore((s) => s.open)
  const [view, setView] = useState(initial)
  const [tab, setTab] = useState<"buy" | "sell">("buy")
  const [dept, setDept] = useState<string>(initial.departments[0]?.id || "all")
  const [query, setQuery] = useState("")
  const [search, setSearch] = useState("")
  const [cart, setCart] = useState<Cart>({})
  const [favs, setFavs] = useState<string[]>(loadFavs)
  const firstMethod = (["bank", "cash", "card"] as Method[]).find((m) => initial.payments[m]) || "cash"
  const [method, setMethod] = useState<Method>(firstMethod)
  const [busy, setBusy] = useState(false)
  const [queued, setQueued] = useState<number | null>(null)
  const [done, setDone] = useState<{ tx: string; total: number } | null>(null)
  const [buying, setBuying] = useState(false)
  const payment = useStore((s) => s.payment)

  useEscape(() => { if (!buying && !done && !payment) close() })

  const byItem = useMemo(() => Object.fromEntries(view.products.map((p) => [p.item, p])), [view.products])
  const list = useMemo(() => {
    let items = view.products
    if (search) items = items.filter((p) => p.label.toLowerCase().includes(search.toLowerCase()))
    else if (dept === "favs") items = items.filter((p) => favs.includes(p.item))
    else if (dept === "again") items = items.filter((p) => view.lastPurchase.some((l) => l.item === p.item))
    else items = items.filter((p) => p.dept === dept)
    return items
  }, [view, dept, search, favs])

  const lines = Object.entries(cart).filter(([, n]) => n > 0).map(([item, amount]) => ({ product: byItem[item], amount })).filter((l) => l.product)
  const total = lines.reduce((sum, l) => sum + l.product.price * l.amount, 0)
  const weight = lines.reduce((sum, l) => sum + (l.product.weight || 0) * l.amount, 0)
  const balance = method === "cash" ? view.balance.cash : view.balance.bank

  const add = (p: ShopProduct, n = 1) => {
    const next = Math.max(0, (cart[p.item] || 0) + n)
    if (p.stock >= 0 && next > p.stock) return
    setCart({ ...cart, [p.item]: next })
  }
  const toggleFav = (item: string) => {
    const next = favs.includes(item) ? favs.filter((x) => x !== item) : [...favs, item]
    setFavs(next)
    localStorage.setItem(FAV_KEY, JSON.stringify(next))
  }
  const buyAgain = () => {
    const next: Cart = { ...cart }
    for (const l of view.lastPurchase) if (byItem[l.item]) next[l.item] = (next[l.item] || 0) + l.amount
    setCart(next)
  }

  const checkout = async (mode: "self" | "cashier") => {
    if (!lines.length) return
    setBusy(true)
    const r = await call<{ queued?: boolean; position?: number; tx?: string; total?: number; balance?: ShopView["balance"] }>("shop:checkout", {
      shopId: view.id, location: view.location, register: view.register, method, mode, lines: lines.map((l) => ({ item: l.product.item, amount: l.amount })),
    })
    setBusy(false)
    if (!feedback(r)) return
    if (r.success && r.queued) { setQueued(r.position || 1); return }
    if (r.success) {
      setDone({ tx: r.tx || "", total: r.total || 0 })
      setView({ ...view, balance: r.balance || view.balance, products: view.products.map((p) => (p.stock >= 0 && cart[p.item] ? { ...p, stock: Math.max(0, p.stock - cart[p.item]) } : p)) })
      setCart({})
    }
  }
  const leaveQueue = async () => { await call("shop:leaveQueue"); setQueued(null) }

  const manage = async () => {
    const r = await call<{ shops: unknown[] }>("manage:list")
    if (r.success) open("manage", { shops: r.shops })
  }

  const cashierOn = !!view.cashier
  const canSelf = view.selfCheckout
  const sellable = view.products.filter((p) => p.sell > 0)

  return (
    <motion.div className="fixed inset-0 flex items-center justify-center" initial={{ opacity: 0 }} animate={{ opacity: 1 }} exit={{ opacity: 0 }}>
      <motion.div initial={{ scale: 0.97, y: 12 }} animate={{ scale: 1, y: 0 }} exit={{ scale: 0.98, y: 6 }} transition={{ type: "spring", stiffness: 380, damping: 32 }}
        className="relative w-[80rem] h-[47.5rem] bg-panel border border-line rounded-2xl overflow-hidden flex flex-col shadow-2xl">
        <header className="h-16 shrink-0 flex items-center gap-4 px-6 border-b border-divider">
          <div className="size-10 rounded-xl bg-nav flex items-center justify-center text-nav-text"><Store size={20} /></div>
          <div className="flex-1 min-w-0">
            <div className="font-title font-extrabold text-lg text-text truncate">{view.name}</div>
            <div className="text-xs text-muted truncate">
              {view.ownerName ? t("Dono: {name}", { name: view.ownerName }) : t("Loja da cidade")} · <span className="text-ok font-semibold">{t("Aberta agora")}</span>
            </div>
          </div>
          {view.role && <Button small onClick={manage}>{t("Gerenciar ({role})", { role: view.role })}</Button>}
          {view.purchase && <Button small kind="primary" onClick={() => setBuying(true)}>{t("Comprar esta loja")}</Button>}
          {view.buysItems && (
            <div className="flex gap-1 bg-bg border border-line rounded-lg p-0.5">
              {(["buy", "sell"] as const).map((id) => (
                <button key={id} onClick={() => setTab(id)} className={cx("px-4 py-1.5 rounded-md text-xs font-semibold cursor-pointer", tab === id ? "bg-panel text-text shadow-sm" : "text-muted")}>
                  {id === "buy" ? t("Comprar") : t("Vender para a loja")}
                </button>
              ))}
            </div>
          )}
          <ThemeButton />
          <EscHint />
        </header>

        {tab === "sell" ? <SellTab view={view} items={sellable} onDone={(balance) => setView({ ...view, balance })} /> : (
          <div className="flex-1 flex min-h-0">
            <nav className="w-[13.75rem] shrink-0 border-r border-divider px-3 py-4 flex flex-col gap-0.5 overflow-auto">
              <div className="text-[0.6875rem] font-bold tracking-wider uppercase text-faint px-2.5 pb-2">{t("Departamentos")}</div>
              {view.departments.map((d) => {
                const count = view.products.filter((p) => p.dept === d.id).length
                return (
                  <button key={d.id} onClick={() => { setDept(d.id); setSearch(""); setQuery("") }}
                    className={cx("flex items-center justify-between rounded-lg px-2.5 py-2.5 text-[0.8125rem] text-left cursor-pointer", dept === d.id && !search ? "bg-nav text-nav-text font-semibold" : "text-text hover:bg-hover")}>
                    {d.name}<span className={cx("font-num text-sm", dept === d.id && !search ? "" : "text-faint")}>{count}</span>
                  </button>
                )
              })}
              <div className="h-px bg-divider my-2.5 mx-1" />
              <button onClick={() => { setDept("favs"); setSearch("") }} className={cx("flex items-center gap-2 rounded-lg px-2.5 py-2.5 text-[0.8125rem] cursor-pointer", dept === "favs" ? "bg-nav text-nav-text font-semibold" : "text-text hover:bg-hover")}>
                <Star size={15} className="text-warn" />{t("Favoritos")}
              </button>
              {view.lastPurchase.length > 0 && (
                <button onClick={() => { setDept("again"); setSearch("") }} className={cx("flex items-center gap-2 rounded-lg px-2.5 py-2.5 text-[0.8125rem] cursor-pointer", dept === "again" ? "bg-nav text-nav-text font-semibold" : "text-text hover:bg-hover")}>
                  <History size={15} className="text-primary" />{t("Comprar de novo")}
                </button>
              )}
            </nav>

            <main className="flex-1 min-w-0 bg-bg p-5 flex flex-col gap-4 overflow-auto">
              <form className="flex gap-2" onSubmit={(e) => { e.preventDefault(); setSearch(query.trim()) }}>
                <Input value={query} onChange={(e) => setQuery(e.target.value)} placeholder={t("Buscar produto")} className="flex-1 bg-panel" />
                <Button type="submit" icon={<Search size={14} />}>{t("Buscar ↵")}</Button>
              </form>
              <div className="flex items-baseline justify-between">
                <div className="font-title font-extrabold text-base text-text">
                  {search ? t("Resultados para “{q}”", { q: search }) : dept === "favs" ? t("Favoritos") : dept === "again" ? t("Comprar de novo") : view.departments.find((d) => d.id === dept)?.name}
                </div>
                {dept === "again" && !search ? <Button small kind="primary" onClick={buyAgain}>{t("Pôr tudo no carrinho")}</Button> : <div className="text-xs text-muted">{t("{n} produtos", { n: list.length })}</div>}
              </div>
              {list.length === 0 && <div className="py-12 text-center text-xs text-faint">{dept === "favs" ? t("Marque a estrela de um produto para ele aparecer aqui.") : t("Nenhum produto aqui.")}</div>}
              <div className="grid grid-cols-4 gap-3">
                {list.map((p) => {
                  const out = p.stock === 0
                  const inCart = cart[p.item] || 0
                  return (
                    <motion.div key={p.item} layout initial={{ opacity: 0, y: 6 }} animate={{ opacity: 1, y: 0 }}
                      className={cx("relative bg-card border rounded-xl p-3 flex flex-col gap-2", inCart ? "border-primary" : "border-line", out && "opacity-60")}>
                      <ItemThumb src={p.image} fallback={p.fallback} size="lg" />
                      {p.promo ? <span className="absolute top-4 left-4 text-[0.6875rem] font-bold text-white bg-primary rounded px-1.5 py-px">-{p.promo}%</span> : null}
                      <button onClick={() => toggleFav(p.item)} aria-label={t("Favoritar")} className="absolute top-4 right-4 cursor-pointer">
                        <Star size={15} className={favs.includes(p.item) ? "text-warn fill-current" : "text-faint"} />
                      </button>
                      <div className="text-[0.8125rem] font-semibold text-text truncate">{p.label}</div>
                      <div className="flex justify-between text-[0.6875rem] text-muted">
                        <span>{num(p.weight * 10) === "0" ? "" : `${p.weight.toFixed(2).replace(".", ",")} kg`}</span>
                        <span className={cx("font-semibold", out ? "text-danger" : p.stock >= 0 && p.stock <= 5 ? "text-warn" : "text-ok")}>
                          {out ? t("Esgotado") : p.stock >= 0 && p.stock <= 5 ? t("Últimas {n}", { n: p.stock }) : t("Em estoque")}
                        </span>
                      </div>
                      <div className="flex items-center justify-between">
                        <div className="flex items-baseline gap-1.5">
                          <span className="font-num font-bold text-xl text-text">{money(p.price)}</span>
                          {p.oldPrice ? <span className="text-[0.6875rem] text-faint line-through">{money(p.oldPrice)}</span> : null}
                        </div>
                        <button disabled={out} onClick={() => add(p)} aria-label={t("Adicionar ao carrinho")}
                          className="size-8 rounded-lg bg-primary text-white flex items-center justify-center cursor-pointer disabled:opacity-40 active:scale-95"><Plus size={16} /></button>
                      </div>
                    </motion.div>
                  )
                })}
              </div>
            </main>

            <aside className="w-[20rem] shrink-0 border-l border-divider p-5 flex flex-col gap-3.5">
              <div className="flex items-baseline justify-between">
                <div className="font-title font-extrabold text-base text-text">{t("Carrinho")}</div>
                <div className="text-xs text-muted">{t("{n} itens", { n: lines.reduce((s, l) => s + l.amount, 0) })}</div>
              </div>
              <div className="flex flex-col gap-2.5 max-h-[14rem] overflow-auto pr-1">
                {lines.length === 0 && <div className="text-xs text-faint py-4 text-center">{t("Clique no + de um produto.")}</div>}
                {lines.map((l) => (
                  <div key={l.product.item} className="flex items-center gap-2.5">
                    <div className="flex-1 min-w-0">
                      <div className="text-[0.8125rem] font-semibold text-text truncate">{l.product.label}</div>
                      <div className="text-[0.6875rem] text-muted">{t("{price} cada", { price: money(l.product.price) })}</div>
                    </div>
                    <div className="flex items-center border border-line rounded-lg">
                      <button onClick={() => add(l.product, -1)} aria-label={t("Menos")} className="w-6.5 h-7 flex items-center justify-center text-text cursor-pointer"><Minus size={12} /></button>
                      <span className="font-num font-bold text-[0.9375rem] w-6 text-center">{l.amount}</span>
                      <button onClick={() => add(l.product, 1)} aria-label={t("Mais")} className="w-6.5 h-7 flex items-center justify-center text-text cursor-pointer"><Plus size={12} /></button>
                    </div>
                    <div className="font-num font-bold text-base w-16 text-right">{money(l.product.price * l.amount)}</div>
                  </div>
                ))}
              </div>
              {lines.length > 0 && <div className="text-[0.6875rem] text-muted border-t border-dashed border-line pt-2.5">{t("Peso do carrinho: {kg} kg", { kg: weight.toFixed(1).replace(".", ",") })}</div>}
              <div className="flex flex-col gap-1.5">
                <div className="text-[0.6875rem] font-bold tracking-wider uppercase text-faint">{t("Pagamento")}</div>
                <div className="grid grid-cols-3 gap-1.5">
                  {(["cash", "bank", "card"] as Method[]).filter((m) => view.payments[m]).map((m) => (
                    <button key={m} onClick={() => setMethod(m)} className={cx("h-9 rounded-lg text-xs cursor-pointer border", method === m ? "border-2 border-primary bg-sel text-nav-text font-bold" : "border-line bg-panel text-text font-semibold")}>
                      {m === "cash" ? t("Dinheiro") : m === "bank" ? t("Débito") : t("Cartão")}
                    </button>
                  ))}
                </div>
              </div>
              <div className="bg-bg rounded-xl p-3 flex flex-col gap-1.5 text-xs text-muted">
                <div className="flex justify-between"><span>{method === "cash" ? t("Dinheiro na mão") : t("Saldo no banco")}</span><span className="font-num font-bold text-[0.9375rem] text-text">{money(balance)}</span></div>
                <div className="flex justify-between"><span>{t("Depois da compra")}</span><span className={cx("font-num font-bold text-[0.9375rem]", balance - total < 0 ? "text-danger" : "text-text")}>{money(balance - total)}</span></div>
              </div>
              <div className="flex-1" />
              {queued !== null ? (
                <div className="flex flex-col gap-2.5">
                  <div className="flex items-center gap-2.5 text-xs text-text bg-sel rounded-lg p-3"><Clock size={15} className="text-primary shrink-0" />{t("Na fila do caixa (posição {n}). Vá até o balcão.", { n: queued })}</div>
                  <Button full onClick={leaveQueue}>{t("Sair da fila")}</Button>
                </div>
              ) : (
                <>
                  {cashierOn && (
                    <div className="flex items-center gap-2 text-xs text-text bg-sel rounded-lg p-2.5">
                      <span className="size-2 rounded-full bg-ok shrink-0" />
                      <span><b>{view.cashier?.name}</b> {t("está no caixa")} · {t("{n} na fila", { n: view.queue })}</span>
                    </div>
                  )}
                  {cashierOn && (
                    <button disabled={!lines.length || busy} onClick={() => checkout("cashier")}
                      className="h-11.5 rounded-lg bg-primary text-white font-bold text-sm flex items-center justify-between px-4 cursor-pointer disabled:opacity-50">
                      {t("Levar ao caixa")}<span className="font-num text-lg rounded-md px-2" style={{ background: "rgba(255,255,255,0.18)" }}>{money(total)}</span>
                    </button>
                  )}
                  {canSelf && (
                    <button disabled={!lines.length || busy || total > balance} onClick={() => checkout("self")}
                      className={cx("h-11.5 rounded-lg font-bold text-sm flex items-center justify-between px-4 cursor-pointer disabled:opacity-50", cashierOn ? "border border-line bg-panel text-text" : "bg-primary text-white")}>
                      {cashierOn ? t("Pagar no autoatendimento") : t("Pagar")}<span className="font-num text-lg">{money(total)}</span>
                    </button>
                  )}
                  {!cashierOn && !canSelf && <Note>{t("Esta loja só vende com alguém no caixa.")}</Note>}
                </>
              )}
            </aside>
          </div>
        )}

        <AnimatePresence>
          {done && (
            <Modal onClose={() => setDone(null)} width={24}>
              <div className="flex flex-col items-center gap-3 text-center py-2">
                <motion.div initial={{ scale: 0.4 }} animate={{ scale: 1 }} transition={{ type: "spring", stiffness: 400, damping: 18 }} className="size-14 rounded-full bg-primary text-white flex items-center justify-center"><Check size={28} /></motion.div>
                <div className="font-title font-extrabold text-lg text-text">{t("Compra feita")}</div>
                <div className="text-xs text-muted">{t("Pedido #{tx} · {total}", { tx: done.tx, total: money(done.total) })}</div>
                <div className="flex gap-2 mt-2">
                  <Button onClick={() => setDone(null)}>{t("Continuar comprando")}</Button>
                  <Button kind="primary" onClick={() => close()}>{t("Fechar")}</Button>
                </div>
              </div>
            </Modal>
          )}
          {buying && view.purchase && <BuyShopModal view={view} onClose={() => setBuying(false)} onBought={() => { setBuying(false); close() }} />}
        </AnimatePresence>
      </motion.div>
    </motion.div>
  )
}

function SellTab({ view, items, onDone }: { view: ShopView; items: ShopProduct[]; onDone: (b: ShopView["balance"]) => void }) {
  const [amounts, setAmounts] = useState<Record<string, number>>({})
  const sell = async (p: ShopProduct) => {
    const amount = amounts[p.item] || 1
    const r = await call<{ value: number; balance: ShopView["balance"] }>("shop:sell", { shopId: view.id, location: view.location, item: p.item, amount })
    if (feedback(r, r.success ? t("Vendido por {v}", { v: money(r.value) }) : undefined) && r.success) onDone(r.balance)
  }
  return (
    <div className="flex-1 overflow-auto bg-bg p-6">
      <div className="text-xs text-muted mb-4">{t("A loja paga em dinheiro na hora.")}</div>
      <div className="grid grid-cols-2 gap-3">
        {items.map((p) => (
          <div key={p.item} className="bg-card border border-line rounded-xl p-3 flex items-center gap-3">
            <ItemThumb src={p.image} fallback={p.fallback} />
            <div className="flex-1 min-w-0"><div className="text-[0.8125rem] font-semibold text-text truncate">{p.label}</div><div className="text-xs text-muted">{t("Paga {v} cada", { v: money(p.sell) })}</div></div>
            <Input type="number" min={1} value={amounts[p.item] || 1} onChange={(e) => setAmounts({ ...amounts, [p.item]: Math.max(1, Number(e.target.value) || 1) })} className="w-16 text-center" />
            <Button kind="primary" onClick={() => sell(p)} icon={<Tag size={13} />}>{t("Vender")}</Button>
          </div>
        ))}
      </div>
    </div>
  )
}

function BuyShopModal({ view, onClose, onBought }: { view: ShopView; onClose: () => void; onBought: () => void }) {
  const [as, setAs] = useState<string>("")
  const [busy, setBusy] = useState(false)
  const purchase = view.purchase!
  const buy = async () => {
    setBusy(true)
    const r = await call<{ owner: string }>("shop:buyShop", { shopId: view.id, org: as || null })
    setBusy(false)
    if (feedback(r, r.success ? t("A loja agora é de {o}. Use /minhaloja.", { o: r.owner }) : undefined)) onBought()
  }
  return (
    <Modal onClose={onClose} width={28}>
      <ModalTitle title={t("Comprar {name}", { name: view.name })} sub={t("O valor sai do banco. Você passa a cuidar do estoque, dos preços e da equipe.")} onClose={onClose} />
      <div className="flex flex-col gap-2">
        <button onClick={() => setAs("")} className={cx("text-left rounded-xl p-3 border cursor-pointer", as === "" ? "border-2 border-primary bg-sel" : "border-line")}>
          <div className="text-[0.8125rem] font-bold text-text">{t("Para mim")}</div>
        </button>
        {purchase.orgs.map((o) => (
          <button key={o.group} onClick={() => setAs(o.group)} className={cx("text-left rounded-xl p-3 border cursor-pointer", as === o.group ? "border-2 border-primary bg-sel" : "border-line")}>
            <div className="text-[0.8125rem] font-bold text-text">{t("Para a organização {o}", { o: o.label })}</div>
            <div className="text-[0.6875rem] text-muted">{t("Os líderes viram Donos. O cofre da loja é separado do cofre da org.")}</div>
          </button>
        ))}
      </div>
      <div className="flex items-center justify-between bg-bg rounded-xl p-3 text-xs text-muted">
        <span>{t("Preço da loja")}</span><span className="font-num font-bold text-xl text-text">{money(purchase.price)}</span>
      </div>
      <div className="flex justify-end gap-2">
        <Button onClick={onClose} icon={<X size={13} />}>{t("Cancelar")}</Button>
        <Button kind="primary" disabled={busy} onClick={buy} icon={<ShoppingBag size={13} />}>{t("Comprar loja")}</Button>
      </div>
      <Chip tone="info">{t("Banco: {v}", { v: money(view.balance.bank) })}</Chip>
    </Modal>
  )
}
