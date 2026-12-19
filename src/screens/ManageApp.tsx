import { useState } from "react"
import { AnimatePresence } from "motion/react"
import { BarChart3, Boxes, ChevronDown, LogOut, Pencil, Percent, Plus, Store, Truck, UserPlus, Users, Wallet, X } from "lucide-react"
import { Bar, Button, Card, Chip, Empty, Field, Input, Label, LoadError, Loading, Modal, ModalTitle, Note, Stat, Toggle, cx, useAsync } from "@/components/ui"
import { HeaderTitle, ItemThumb, Tablet, useEscape, type NavItem } from "@/components/common"
import { asList, call } from "@/lib/nui"
import { feedback, useStore } from "@/lib/store"
import { ago, dateTime, inMinutes, money, num } from "@/lib/format"
import { t } from "@/lib/i18n"
import type { Employee, ManageData, ManageProduct, Perms, Role } from "@/lib/types"

type ShopRef = { id: number; name: string; role: string; owner?: string; model: string }
type Tab = "overview" | "stock" | "delivery" | "staff" | "finance"

export function ManageApp({ payload }: { payload: { shops: ShopRef[] } }) {
  const close = useStore((s) => s.close)
  const shops = asList<ShopRef>(payload?.shops)
  const [shopId, setShopId] = useState<number | null>(shops[0]?.id ?? null)
  const [tab, setTab] = useState<Tab>("overview")
  const [picker, setPicker] = useState(false)
  const { data: result, loading, reload } = useAsync(() => (shopId ? call<{ data: ManageData }>("manage:data", { shopId }) : Promise.resolve(null)), [shopId])
  useEscape(() => close())

  const data = result && result.success ? result.data : null
  const perms: Partial<Perms> = data?.me.perms || {}
  const waiting = data ? data.orders.filter((o) => o.mode === "mission" && o.status === "waiting").length : 0
  const nav: NavItem[] = [
    { id: "overview", label: t("Visão geral"), icon: <BarChart3 size={16} />, section: t("Minha loja") },
    ...(perms.restock || perms.order || perms.prices ? [{ id: "stock", label: t("Estoque e pedidos"), icon: <Boxes size={16} /> }] : []),
    ...(perms.delivery ? [{ id: "delivery", label: t("Entregas"), icon: <Truck size={16} />, badge: waiting ? <Chip tone="primary">{waiting}</Chip> : undefined }] : []),
    ...(perms.staff ? [{ id: "staff", label: t("Equipe"), icon: <Users size={16} /> }] : []),
    ...(data && ["owner", "manager"].includes(data.me.role) ? [{ id: "finance", label: t("Financeiro"), icon: <Wallet size={16} /> }] : []),
  ]

  if (!shops.length) {
    return (
      <Tablet nav={[]} active="" onNav={() => {}} header={<HeaderTitle title={t("Minha loja")} />}>
        <Empty>{t("Você não é dono nem funcionário de nenhuma loja.")}</Empty>
      </Tablet>
    )
  }

  const current = shops.find((s) => s.id === shopId)
  const top = shops.length > 1 ? (
    <div className="relative mb-2">
      <button onClick={() => setPicker(!picker)} className="w-full flex items-center gap-2 rounded-lg border border-line px-2.5 py-2 text-xs text-text cursor-pointer bg-bg">
        <Store size={14} className="text-faint" /><span className="flex-1 text-left truncate font-semibold">{current?.name}</span><ChevronDown size={14} />
      </button>
      {picker && (
        <div className="absolute z-10 left-0 right-0 mt-1 bg-card border border-line rounded-lg shadow-xl p-1">
          {shops.map((s) => (
            <button key={s.id} onClick={() => { setShopId(s.id); setPicker(false); setTab("overview") }} className="w-full text-left rounded-md px-2.5 py-2 text-xs hover:bg-hover cursor-pointer">
              <div className="font-semibold text-text">{s.name}</div><div className="text-faint">{s.role}</div>
            </button>
          ))}
        </div>
      )}
    </div>
  ) : null

  return (
    <Tablet nav={nav} active={tab} onNav={(id) => setTab(id as Tab)} top={top}
      header={<HeaderTitle title={data?.shop.name || current?.name} sub={data ? t("Seu cargo: {role} · loja de {owner}", { role: data.me.label, owner: data.shop.ownerName }) : undefined} />}>
      {loading && !data ? <Loading /> : !data ? <LoadError result={result} onRetry={reload} /> : (
        <>
          {tab === "overview" && <Overview data={data} />}
          {tab === "stock" && <StockTab data={data} reload={reload} />}
          {tab === "delivery" && <DeliveryTab data={data} reload={reload} />}
          {tab === "staff" && <StaffTab data={data} reload={reload} />}
          {tab === "finance" && <FinanceTab data={data} reload={reload} />}
        </>
      )}
    </Tablet>
  )
}

// ---------------------------------------------------------------------------------------------------------------- visão geral
function Overview({ data }: { data: ManageData }) {
  const { stats, shop } = data
  const peak = Math.max(1, ...stats.perDay.map((d) => d.total))
  const diff = stats.yesterday ? Math.round(((stats.today - stats.yesterday) / stats.yesterday) * 100) : 0
  return (
    <div className="flex flex-col gap-4">
      {shop.emptySince && (
        <Note icon={<X size={14} className="text-danger" />}>{t("A loja está sem estoque desde {d}. Se ficar {n} dias assim, ela volta para a cidade.", { d: dateTime(shop.emptySince), n: shop.lostAfterDays })}</Note>
      )}
      <div className="flex gap-3">
        <Stat label={t("Vendas hoje")} value={money(stats.today)} sub={stats.yesterday ? t("{p}% em relação a ontem", { p: (diff > 0 ? "+" : "") + diff }) : undefined} tone={diff >= 0 ? "ok" : "warn"} />
        <Stat label={t("Últimos 7 dias")} value={money(stats.week)} />
        <Stat label={t("Lucro estimado (7 dias)")} value={money(stats.profit)} sub={t("Já tirando custo e imposto de {n}%", { n: shop.tax })} />
        <Stat label={t("Cofre da loja")} value={money(shop.vault)} />
      </div>
      <div className="grid grid-cols-[1.6fr_1fr] gap-4">
        <Card>
          <Label>{t("Vendas por dia")}</Label>
          <div className="flex items-end gap-3 h-40 mt-4">
            {stats.perDay.map((d) => (
              <div key={d.day} className="flex-1 h-full flex flex-col items-center gap-1.5">
                <div className="font-num text-xs text-muted">{num(d.total)}</div>
                <div className="flex-1 w-full flex items-end"><div className="w-full bg-primary rounded-t-md" style={{ height: `${Math.max(3, (d.total / peak) * 100)}%` }} /></div>
                <div className="text-[0.6875rem] text-faint">{new Date(d.at * 1000).toLocaleDateString("pt-BR", { weekday: "short" })}</div>
              </div>
            ))}
          </div>
        </Card>
        <Card>
          <Label>{t("Mais vendidos (7 dias)")}</Label>
          <div className="flex flex-col gap-2.5 mt-3">
            {data.top.length === 0 && <Empty>{t("Nenhuma venda ainda.")}</Empty>}
            {data.top.map((p, i) => (
              <div key={p.item} className="flex items-center gap-2.5 text-xs">
                <span className="font-num font-bold text-faint w-4">{i + 1}</span>
                <span className="flex-1 text-text truncate">{p.label}</span>
                <span className="font-num font-bold text-sm text-text">{num(p.amount)}</span>
              </div>
            ))}
          </div>
        </Card>
      </div>
      <div className="grid grid-cols-[1.6fr_1fr] gap-4">
        <Card>
          <Label>{t("Últimas vendas")}</Label>
          <div className="flex flex-col mt-2">
            {data.recent.length === 0 && <Empty>{t("Nenhuma venda ainda.")}</Empty>}
            {data.recent.map((s) => (
              <div key={s.tx} className="flex items-center gap-3 py-2 border-b border-divider last:border-0 text-xs">
                <span className="font-mono text-faint w-16">{s.tx}</span>
                <span className="flex-1 text-text truncate">{s.name}</span>
                <span className="text-muted">{s.cashier ? t("caixa: {n}", { n: s.cashier }) : t("autoatendimento")}</span>
                <span className="text-faint w-20 text-right">{ago(s.at)}</span>
                <span className="font-num font-bold text-sm text-text w-20 text-right">{money(s.total)}</span>
              </div>
            ))}
          </div>
        </Card>
        <Card>
          <Label>{t("Acabando")}</Label>
          <div className="flex flex-col gap-2 mt-3">
            {data.low.length === 0 && <Empty>{t("Estoque em dia.")}</Empty>}
            {data.low.map((p) => (
              <div key={p.item} className="flex items-center justify-between text-xs">
                <span className="text-text">{p.label}</span>
                <Chip tone={p.stock === 0 ? "danger" : "warn"}>{p.stock === 0 ? t("Esgotado") : t("{n} un.", { n: p.stock })}</Chip>
              </div>
            ))}
          </div>
          <div className="mt-4 text-xs text-muted">{data.cashiers.length ? t("No caixa agora: {n}", { n: data.cashiers.join(", ") }) : shop.selfCheckout ? t("Ninguém no caixa: clientes usam o autoatendimento.") : t("Ninguém no caixa: a loja não vende agora.")}</div>
        </Card>
      </div>
    </div>
  )
}

// ---------------------------------------------------------------------------------------------------------------- estoque e pedidos
function StockTab({ data, reload }: { data: ManageData; reload: () => void }) {
  const perms = data.me.perms
  const [editing, setEditing] = useState<ManageProduct | null>(null)
  const [ordering, setOrdering] = useState(false)
  const pending = (item: string) => data.orders.reduce((sum, o) => sum + o.lines.filter((l) => l.item === item).reduce((s, l) => s + l.amount, 0), 0)
  const cancel = async (orderId: string) => {
    if (feedback(await call("manage:cancelOrder", { shopId: data.shop.id, orderId }), t("Pedido cancelado. O valor voltou para o cofre."))) reload()
  }
  return (
    <div className="flex flex-col gap-4">
      <div className="flex items-center gap-3">
        <div className="flex-1 text-xs text-muted">{t("Cofre: {v}. Pedidos saem do cofre da loja.", { v: money(data.shop.vault) })}</div>
        {perms.order && <Button kind="primary" icon={<Plus size={14} />} onClick={() => setOrdering(true)}>{t("Fazer pedido ao atacadista")}</Button>}
      </div>
      <Card pad="p-0">
        <table className="w-full text-xs">
          <thead className="text-faint text-[0.6875rem] uppercase tracking-wider">
            <tr className="border-b border-divider">
              <th className="text-left font-semibold p-3">{t("Produto")}</th><th className="text-left font-semibold p-3 w-56">{t("Estoque")}</th>
              <th className="text-right font-semibold p-3">{t("Custo")}</th><th className="text-right font-semibold p-3">{t("Preço")}</th>
              <th className="text-right font-semibold p-3">{t("Vendidos (7d)")}</th><th className="p-3" />
            </tr>
          </thead>
          <tbody>
            {data.products.map((p) => {
              const infinite = p.max === 0
              const pct = infinite ? 100 : (p.stock / p.max) * 100
              const coming = pending(p.item)
              return (
                <tr key={p.item} className="border-b border-divider last:border-0 text-text">
                  <td className="p-3"><div className="flex items-center gap-2.5"><ItemThumb src={p.image} fallback={p.fallback} size="sm" /><span className="font-semibold">{p.label}</span>{p.promo && <Chip tone="primary">-{p.promo.percent}%</Chip>}</div></td>
                  <td className="p-3">
                    {infinite ? <span className="text-muted">{t("Sem limite")}</span> : (
                      <div className="flex flex-col gap-1">
                        <div className="flex justify-between"><span className="font-num font-bold text-sm">{p.stock} / {p.max}</span>{coming > 0 && <span className="text-info">{t("+{n} a caminho", { n: coming })}</span>}</div>
                        <Bar pct={pct} tone={p.stock === 0 ? "danger" : pct < 15 ? "warn" : "primary"} />
                      </div>
                    )}
                  </td>
                  <td className="p-3 text-right font-num text-sm text-muted">{money(p.cost)}</td>
                  <td className="p-3 text-right font-num font-bold text-sm">{money(p.price)}</td>
                  <td className="p-3 text-right font-num text-sm">{num(p.sold)}</td>
                  <td className="p-3 text-right">{perms.prices && <Button small icon={<Pencil size={12} />} onClick={() => setEditing(p)}>{t("Preço")}</Button>}</td>
                </tr>
              )
            })}
          </tbody>
        </table>
      </Card>
      <Card>
        <Label>{t("Pedidos")}</Label>
        <div className="flex flex-col mt-2">
          {data.orders.length === 0 && <Empty>{t("Nenhum pedido em aberto.")}</Empty>}
          {data.orders.map((o) => (
            <div key={o.id} className="flex items-center gap-3 py-2.5 border-b border-divider last:border-0 text-xs">
              <span className="font-mono text-faint w-16">{o.id}</span>
              <span className="flex-1 text-text truncate">{o.lines.map((l) => `${l.amount}× ${l.label}`).join(", ")}</span>
              <Chip tone={o.status === "transit" ? "info" : o.status === "delivering" ? "primary" : "warn"}>
                {o.status === "transit" ? t("Chega em {m}", { m: inMinutes(o.eta) }) : o.status === "delivering" ? t("{n} está entregando", { n: o.driver || "-" }) : t("Esperando entregador")}
              </Chip>
              <span className="font-num font-bold text-sm w-20 text-right">{money(o.cost)}</span>
              {perms.order && o.status === "waiting" ? <Button small kind="danger" onClick={() => cancel(o.id)}>{t("Cancelar")}</Button> : <span className="w-[4.6rem]" />}
            </div>
          ))}
        </div>
      </Card>
      <AnimatePresence>
        {editing && <PriceModal shopId={data.shop.id} product={editing} onClose={() => setEditing(null)} onSaved={() => { setEditing(null); reload() }} />}
        {ordering && <OrderModal data={data} onClose={() => setOrdering(false)} onSaved={() => { setOrdering(false); reload() }} />}
      </AnimatePresence>
    </div>
  )
}

function PriceModal({ shopId, product, onClose, onSaved }: { shopId: number; product: ManageProduct; onClose: () => void; onSaved: () => void }) {
  const [price, setPrice] = useState(product.price)
  const [promo, setPromo] = useState(product.promo?.percent || 0)
  const [hours, setHours] = useState(24)
  const save = async () => {
    if (price !== product.price && !feedback(await call("manage:setPrice", { shopId, item: product.item, price }))) return
    if (promo !== (product.promo?.percent || 0) && !feedback(await call("manage:setPromo", { shopId, item: product.item, percent: promo, hours }))) return
    useStore.getState().toast("success", t("Preço salvo."))
    onSaved()
  }
  const outside = price < product.min || price > product.maxPrice
  return (
    <Modal onClose={onClose} width={26}>
      <ModalTitle title={product.label} sub={t("A cidade deixa vender entre {a} e {b}. Custo: {c}.", { a: money(product.min), b: money(product.maxPrice), c: money(product.cost) })} onClose={onClose} />
      <Field label={t("Preço de venda")} hint={outside ? <span className="text-danger">{t("Fora da faixa permitida.")}</span> : t("Lucro por unidade: {v}", { v: money(price - product.cost) })}>
        <Input type="number" value={price} onChange={(e) => setPrice(Number(e.target.value) || 0)} />
      </Field>
      <div className="grid grid-cols-2 gap-3">
        <Field label={t("Promoção (%)")} hint={t("0 tira a promoção")}><Input type="number" min={0} max={90} value={promo} onChange={(e) => setPromo(Math.max(0, Math.min(90, Number(e.target.value) || 0)))} /></Field>
        <Field label={t("Por quantas horas")}><Input type="number" min={1} max={720} value={hours} onChange={(e) => setHours(Number(e.target.value) || 24)} /></Field>
      </div>
      <div className="flex justify-end gap-2"><Button onClick={onClose}>{t("Cancelar")}</Button><Button kind="primary" disabled={outside} onClick={save}>{t("Salvar")}</Button></div>
    </Modal>
  )
}

function OrderModal({ data, onClose, onSaved }: { data: ManageData; onClose: () => void; onSaved: () => void }) {
  const r = data.shop.restock
  const list = data.products.filter((p) => p.max > 0)
  const [amounts, setAmounts] = useState<Record<string, number>>(() => Object.fromEntries(list.map((p) => [p.item, Math.max(0, p.max - p.stock)])))
  const [mode, setMode] = useState<"auto" | "mission">(r.auto ? "auto" : "mission")
  const [busy, setBusy] = useState(false)
  const units = list.reduce((s, p) => s + (amounts[p.item] || 0), 0)
  const cost = list.reduce((s, p) => s + (amounts[p.item] || 0) * p.cost, 0)
  const crates = Math.max(1, Math.ceil(units / r.itemsPerCrate))
  const freight = mode === "auto" ? r.freight : 0
  const send = async () => {
    setBusy(true)
    const res = await call("manage:order", { shopId: data.shop.id, mode, lines: list.filter((p) => amounts[p.item] > 0).map((p) => ({ item: p.item, amount: amounts[p.item] })) })
    setBusy(false)
    if (feedback(res, mode === "auto" ? t("Pedido feito. Chega em {n} min.", { n: r.autoMinutes }) : t("Pedido feito. Um funcionário precisa buscar no atacadista."))) onSaved()
  }
  return (
    <Modal onClose={onClose} width={40}>
      <ModalTitle title={t("Pedido ao atacadista")} sub={t("Já vem preenchido com o que falta para encher cada produto.")} onClose={onClose} />
      <div className="max-h-64 overflow-auto flex flex-col gap-1.5 pr-1">
        {list.map((p) => (
          <div key={p.item} className="flex items-center gap-3 text-xs">
            <span className="flex-1 text-text truncate">{p.label}</span>
            <span className="text-faint w-24">{t("tem {a} de {b}", { a: p.stock, b: p.max })}</span>
            <span className="text-muted w-20 text-right">{money(p.cost)} {t("un.")}</span>
            <Input type="number" min={0} value={amounts[p.item] || 0} onChange={(e) => setAmounts({ ...amounts, [p.item]: Math.max(0, Number(e.target.value) || 0) })} className="w-20 text-center" />
          </div>
        ))}
      </div>
      <div className="grid grid-cols-2 gap-2">
        {r.auto && (
          <button onClick={() => setMode("auto")} className={cx("text-left rounded-xl p-3 border cursor-pointer", mode === "auto" ? "border-2 border-primary bg-sel" : "border-line")}>
            <div className="text-[0.8125rem] font-bold text-text">{t("Entrega automática")}</div>
            <div className="text-[0.6875rem] text-muted">{t("Chega em {n} min · frete {f}", { n: r.autoMinutes, f: money(r.freight) })}</div>
          </button>
        )}
        {r.mission && (
          <button onClick={() => setMode("mission")} className={cx("text-left rounded-xl p-3 border cursor-pointer", mode === "mission" ? "border-2 border-primary bg-sel" : "border-line")}>
            <div className="text-[0.8125rem] font-bold text-text">{t("Buscar no atacadista")}</div>
            <div className="text-[0.6875rem] text-muted">{t("Sem frete · quem entrega ganha {v} por caixa", { v: money(r.perCrate) })}</div>
          </button>
        )}
      </div>
      <div className="bg-bg rounded-xl p-3 text-xs text-muted flex flex-col gap-1">
        <div className="flex justify-between"><span>{t("{u} unidades · {c} caixas", { u: units, c: crates })}</span><span className="font-num font-bold text-sm text-text">{money(cost)}</span></div>
        {freight > 0 && <div className="flex justify-between"><span>{t("Frete")}</span><span className="font-num font-bold text-sm text-text">{money(freight)}</span></div>}
        <div className="flex justify-between border-t border-line pt-1.5 mt-1"><span className="font-semibold text-text">{t("Total (sai do cofre)")}</span><span className={cx("font-num font-bold text-lg", cost + freight > data.shop.vault ? "text-danger" : "text-text")}>{money(cost + freight)}</span></div>
      </div>
      <div className="flex justify-end gap-2"><Button onClick={onClose}>{t("Cancelar")}</Button><Button kind="primary" disabled={busy || units === 0} onClick={send}>{t("Fazer pedido")}</Button></div>
    </Modal>
  )
}

// ---------------------------------------------------------------------------------------------------------------- entregas
function DeliveryTab({ data, reload }: { data: ManageData; reload: () => void }) {
  const orders = data.orders.filter((o) => o.mode === "mission")
  const start = async (orderId: string) => {
    if (feedback(await call("manage:startDelivery", { shopId: data.shop.id, orderId }))) reload()
  }
  return (
    <div className="flex flex-col gap-4">
      <Note icon={<Truck size={14} className="text-primary" />}>{t("Vá ao atacadista (marcado no GPS) com o seu veículo, coloque as caixas no porta-malas e leve até a doca da loja. Se não couber tudo, volte para buscar o resto. Você ganha {v} por caixa entregue.", { v: money(data.shop.restock.perCrate) })}</Note>
      {orders.length === 0 && <Empty>{t("Nenhuma entrega esperando.")}</Empty>}
      <div className="grid grid-cols-2 gap-3">
        {orders.map((o) => (
          <Card key={o.id}>
            <div className="flex items-center gap-2"><span className="font-mono text-xs text-faint">{o.id}</span><div className="flex-1" />
              <Chip tone={o.status === "waiting" ? "warn" : "primary"}>{o.status === "waiting" ? t("Esperando entregador") : t("{n} está entregando", { n: o.driver || "-" })}</Chip>
            </div>
            <div className="font-title font-extrabold text-base text-text mt-2">{t("{c} caixas · {u} unidades", { c: o.crates, u: o.units })}</div>
            <div className="text-xs text-muted mt-1 truncate">{o.lines.map((l) => `${l.amount}× ${l.label}`).join(", ")}</div>
            <div className="text-[0.6875rem] text-faint mt-1">{t("Pedido por {n} · {ago}", { n: o.by, ago: ago(o.at) })}</div>
            <div className="flex items-center justify-between mt-3">
              <span className="text-xs text-muted">{t("Você ganha")} <b className="font-num text-sm text-text">{money(o.crates * data.shop.restock.perCrate)}</b></span>
              {o.status === "waiting" && <Button kind="primary" icon={<Truck size={14} />} onClick={() => start(o.id)}>{t("Fazer esta entrega")}</Button>}
            </div>
          </Card>
        ))}
      </div>
    </div>
  )
}

// ---------------------------------------------------------------------------------------------------------------- equipe
const PERM_LABELS: { id: keyof Perms; label: string }[] = [
  { id: "sell", label: "Vender no caixa" }, { id: "restock", label: "Ver estoque" }, { id: "order", label: "Fazer pedidos" },
  { id: "delivery", label: "Fazer entregas" }, { id: "prices", label: "Mudar preços" }, { id: "staff", label: "Contratar e demitir" }, { id: "withdraw", label: "Sacar do cofre" },
]
const STATUS: Record<Employee["status"], { label: string; tone: "ok" | "primary" | "info" | "neutral" }> = {
  register: { label: "No caixa", tone: "ok" }, delivery: { label: "Entregando", tone: "primary" }, online: { label: "Na cidade", tone: "info" }, offline: { label: "Fora", tone: "neutral" },
}

function StaffTab({ data, reload }: { data: ManageData; reload: () => void }) {
  const [hiring, setHiring] = useState(false)
  const [edit, setEdit] = useState<Employee | null>(null)
  const roleLabel = (id: string) => data.roles.find((r) => r.id === id)?.label || id
  const fire = async (e: Employee) => {
    if (feedback(await call("manage:fire", { shopId: data.shop.id, id: e.id }), t("{n} foi demitido.", { n: e.name }))) reload()
  }
  return (
    <div className="flex flex-col gap-4">
      <div className="flex items-center gap-3">
        <div className="flex-1 text-xs text-muted">{data.shop.ownerKind === "org" ? t("A loja é de uma organização: os líderes dela já entram como Donos e o 2º nível como Gerente.") : t("Contrate pelo passaporte. A comissão de cada um vale no modo “Só quem está no caixa”.")}</div>
        <Button kind="primary" icon={<UserPlus size={14} />} onClick={() => setHiring(true)}>{t("Contratar")}</Button>
      </div>
      <CommissionCard data={data} reload={reload} />
      <Card pad="p-0">
        {data.employees.length === 0 && <Empty>{t("Ninguém contratado ainda.")}</Empty>}
        {data.employees.map((e) => (
          <div key={e.id} className="flex items-center gap-3 px-4 py-3 border-b border-divider last:border-0 text-xs">
            <div className="flex-1 min-w-0"><div className="text-[0.8125rem] font-semibold text-text">{e.name}</div><div className="text-faint">{t("Passaporte {id}", { id: e.id })}</div></div>
            <Chip tone={STATUS[e.status].tone}>{t(STATUS[e.status].label)}</Chip>
            <span className="w-24 text-text">{roleLabel(e.role)}</span>
            <span className="w-28 text-muted">{t("Comissão {n}%", { n: e.commission })}</span>
            <span className="w-28 text-muted">{t("Ganhou {v}", { v: money(e.earned) })}</span>
            <Button small onClick={() => setEdit(e)}>{t("Editar")}</Button>
            <Button small kind="danger" onClick={() => fire(e)}>{t("Demitir")}</Button>
          </div>
        ))}
      </Card>
      <RolesMatrix data={data} reload={reload} />
      <AnimatePresence>
        {(hiring || edit) && <EmployeeModal data={data} employee={edit} onClose={() => { setHiring(false); setEdit(null) }} onSaved={() => { setHiring(false); setEdit(null); reload() }} />}
      </AnimatePresence>
    </div>
  )
}

function CommissionCard({ data, reload }: { data: ManageData; reload: () => void }) {
  const owner = data.me.role === "owner"
  const current = data.shop.commission
  const [mode, setMode] = useState(current.mode)
  const [percent, setPercent] = useState(current.percent)
  const dirty = mode !== current.mode || percent !== current.percent
  const max = data.shop.commissionMax
  const save = async () => {
    if (feedback(await call("manage:setCommission", { shopId: data.shop.id, mode, percent }), t("Comissão salva."))) reload()
  }
  const option = (id: "cashier" | "team", title: string, text: string) => (
    <button disabled={!owner} onClick={() => setMode(id)} className={cx("flex-1 text-left rounded-xl p-3 border", owner && "cursor-pointer", mode === id ? "border-2 border-primary bg-sel" : "border-line")}>
      <div className="text-[0.8125rem] font-bold text-text">{title}</div>
      <div className="text-[0.6875rem] text-muted mt-0.5">{text}</div>
    </button>
  )
  return (
    <Card className="flex flex-col gap-3">
      <Label right={owner ? (dirty ? <Button small kind="primary" onClick={save}>{t("Salvar comissão")}</Button> : null) : <span className="text-[0.6875rem] text-faint">{t("Só o Dono muda")}</span>}>{t("Comissão")}</Label>
      <div className="flex gap-2">
        {option("cashier", t("Só quem está no caixa"), t("Quem cobra a venda ganha a comissão dele (definida em cada funcionário)."))}
        {option("team", t("Equipe online"), data.shop.commission.radius > 0
          ? t("Cada venda separa uma % e divide igual entre os funcionários online a até {r} m da loja.", { r: data.shop.commission.radius })
          : t("Cada venda separa uma % e divide igual entre todos os funcionários online."))}
      </div>
      {mode === "team" && (
        <div className="flex items-end gap-4">
          <Field label={t("% de cada venda para a equipe")} hint={t("Máximo permitido pela cidade: {n}%", { n: max })}>
            <Input type="number" min={0} max={max} disabled={!owner} value={percent} onChange={(e) => setPercent(Math.max(0, Math.min(max, Number(e.target.value) || 0)))} className="w-32" />
          </Field>
          <div className="text-xs text-muted pb-2.5">{t("Agora: {n} funcionário(s) recebendo", { n: data.shop.commission.online })}</div>
        </div>
      )}
    </Card>
  )
}

function EmployeeModal({ data, employee, onClose, onSaved }: { data: ManageData; employee: Employee | null; onClose: () => void; onSaved: () => void }) {
  const roles = data.roles.filter((r) => r.id !== "owner" && (data.me.role === "owner" || r.id !== "manager"))
  const [id, setId] = useState(employee?.id || "")
  const [role, setRole] = useState(employee?.role || roles[roles.length - 1]?.id || "cashier")
  const [commission, setCommission] = useState(employee?.commission || 0)
  const save = async () => {
    const r = employee
      ? await call("manage:updateEmployee", { shopId: data.shop.id, id: employee.id, role, commission })
      : await call("manage:hire", { shopId: data.shop.id, id, role, commission })
    if (feedback(r, employee ? t("Salvo.") : t("Contratado."))) onSaved()
  }
  return (
    <Modal onClose={onClose} width={26}>
      <ModalTitle title={employee ? employee.name : t("Contratar funcionário")} sub={employee ? undefined : t("Digite o passaporte. A pessoa não precisa estar perto.")} onClose={onClose} />
      {!employee && <Field label={t("Passaporte")}><Input value={id} onChange={(e) => setId(e.target.value)} placeholder="1042" /></Field>}
      <Field label={t("Cargo")}>
        <div className="grid grid-cols-3 gap-1.5">
          {roles.map((r) => (
            <button key={r.id} onClick={() => setRole(r.id)} className={cx("h-9 rounded-lg text-xs cursor-pointer border", role === r.id ? "border-2 border-primary bg-sel text-nav-text font-bold" : "border-line bg-panel text-text")}>{r.label}</button>
          ))}
        </div>
      </Field>
      <Field label={t("Comissão por venda no caixa (%)")} hint={data.shop.commission.mode === "team" ? t("Não vale agora: a loja está no modo “Equipe online”.") : t("Máximo permitido pela cidade: {n}%", { n: data.shop.commissionMax })}>
        <Input type="number" min={0} max={data.shop.commissionMax} value={commission} onChange={(e) => setCommission(Math.max(0, Math.min(data.shop.commissionMax, Number(e.target.value) || 0)))} />
      </Field>
      <div className="flex justify-end gap-2"><Button onClick={onClose}>{t("Cancelar")}</Button><Button kind="primary" disabled={!employee && !id.trim()} onClick={save}>{employee ? t("Salvar") : t("Contratar")}</Button></div>
    </Modal>
  )
}

function RolesMatrix({ data, reload }: { data: ManageData; reload: () => void }) {
  const owner = data.me.role === "owner"
  const [roles, setRoles] = useState<Role[]>(data.roles)
  const [dirty, setDirty] = useState(false)
  const setPerm = (roleId: string, perm: keyof Perms, value: boolean) => {
    setRoles(roles.map((r) => (r.id === roleId ? { ...r, perms: { ...r.perms, [perm]: value } } : r)))
    setDirty(true)
  }
  const setDiscount = (roleId: string, value: number) => { setRoles(roles.map((r) => (r.id === roleId ? { ...r, discount: value } : r))); setDirty(true) }
  const save = async () => {
    if (feedback(await call("manage:saveRoles", { shopId: data.shop.id, roles }), t("Permissões salvas."))) { setDirty(false); reload() }
  }
  return (
    <Card>
      <Label right={owner && dirty ? <Button small kind="primary" onClick={save}>{t("Salvar permissões")}</Button> : !owner ? <span className="text-[0.6875rem] text-faint">{t("Só o Dono muda")}</span> : null}>{t("O que cada cargo pode fazer")}</Label>
      <table className="w-full text-xs mt-3">
        <thead><tr className="text-faint"><th className="text-left font-semibold py-2">{t("Permissão")}</th>{roles.map((r) => <th key={r.id} className="font-semibold py-2">{r.label}</th>)}</tr></thead>
        <tbody>
          {PERM_LABELS.map((p) => (
            <tr key={p.id} className="border-t border-divider">
              <td className="py-2 text-text">{t(p.label)}</td>
              {roles.map((r) => <td key={r.id} className="py-2 text-center"><span className="inline-flex"><Toggle on={!!r.perms[p.id]} disabled={!owner || r.id === "owner"} onChange={(v) => setPerm(r.id, p.id, v)} /></span></td>)}
            </tr>
          ))}
          <tr className="border-t border-divider">
            <td className="py-2 text-text">{t("Desconto máximo no caixa")}</td>
            {roles.map((r) => (
              <td key={r.id} className="py-2 text-center">
                {owner && r.id !== "owner" ? <Input type="number" min={0} max={100} value={r.discount} onChange={(e) => setDiscount(r.id, Math.max(0, Math.min(100, Number(e.target.value) || 0)))} className="w-16 text-center" /> : <span className="font-num font-bold text-sm">{r.discount}%</span>}
              </td>
            ))}
          </tr>
        </tbody>
      </table>
    </Card>
  )
}

// ---------------------------------------------------------------------------------------------------------------- financeiro
type FinanceData = { vault: number; logs: { kind: string; author: string; text: string; at: number }[]; sales: { tx: string; name: string; cashier?: string; method: string; total: number; at: number }[] }

function FinanceTab({ data, reload }: { data: ManageData; reload: () => void }) {
  const { data: result, loading, reload: again } = useAsync(() => call<FinanceData>("manage:finance", { shopId: data.shop.id }), [data.shop.id])
  const [action, setAction] = useState<"deposit" | "withdraw" | null>(null)
  const [amount, setAmount] = useState(0)
  const [giving, setGiving] = useState(false)
  const fin = result && result.success ? result : null
  const move = async () => {
    if (feedback(await call("manage:vault", { shopId: data.shop.id, action, amount }), action === "withdraw" ? t("Saque feito para o seu banco.") : t("Depósito feito."))) { setAction(null); setAmount(0); reload(); again() }
  }
  const giveBack = async () => {
    const r = await call<{ refund: number }>("manage:giveBack", { shopId: data.shop.id })
    if (feedback(r, r.success ? t("Loja devolvida. Você recebeu {v}.", { v: money(r.refund) }) : undefined)) useStore.getState().close()
  }
  if (loading && !fin) return <Loading />
  if (!fin) return <LoadError result={result} onRetry={again} />
  return (
    <div className="flex flex-col gap-4">
      <div className="flex gap-3 items-stretch">
        <Stat label={t("Cofre da loja")} value={money(fin.vault)} sub={t("Recebe as vendas (menos imposto e comissão) e paga os pedidos.")} />
        <Card className="flex flex-col gap-2 justify-center w-72">
          {data.me.perms.withdraw && <Button kind="primary" full onClick={() => setAction("withdraw")}>{t("Sacar para o meu banco")}</Button>}
          <Button full onClick={() => setAction("deposit")}>{t("Depositar do meu banco")}</Button>
        </Card>
      </div>
      <div className="grid grid-cols-2 gap-4">
        <Card>
          <Label>{t("Vendas")}</Label>
          <div className="flex flex-col mt-2 max-h-72 overflow-auto">
            {fin.sales.length === 0 && <Empty>{t("Nenhuma venda ainda.")}</Empty>}
            {fin.sales.map((s) => (
              <div key={s.tx} className="flex items-center gap-2 py-2 border-b border-divider last:border-0 text-xs">
                <span className="font-mono text-faint w-16">{s.tx}</span><span className="flex-1 truncate text-text">{s.name}</span>
                <span className="text-faint">{dateTime(s.at)}</span><span className="font-num font-bold text-sm w-20 text-right">{money(s.total)}</span>
              </div>
            ))}
          </div>
        </Card>
        <Card>
          <Label>{t("Movimentos")}</Label>
          <div className="flex flex-col mt-2 max-h-72 overflow-auto">
            {fin.logs.length === 0 && <Empty>{t("Nada registrado ainda.")}</Empty>}
            {fin.logs.map((l, i) => (
              <div key={i} className="py-2 border-b border-divider last:border-0 text-xs">
                <div className="text-text">{l.text}</div><div className="text-faint">{l.author} · {dateTime(l.at)}</div>
              </div>
            ))}
          </div>
        </Card>
      </div>
      {data.me.role === "owner" && (
        <Card className="flex items-center gap-4">
          <div className="flex-1">
            <div className="text-[0.8125rem] font-semibold text-text">{t("Devolver a loja para a cidade")}</div>
            <div className="text-xs text-muted">{t("Você recebe {r} de volta, mais o que estiver no cofre. A equipe é desligada.", { r: money(data.shop.refund) })}</div>
          </div>
          <Button kind="danger" icon={<LogOut size={14} />} onClick={() => setGiving(true)}>{t("Devolver loja")}</Button>
        </Card>
      )}
      <AnimatePresence>
        {action && (
          <Modal onClose={() => setAction(null)} width={24}>
            <ModalTitle title={action === "withdraw" ? t("Sacar do cofre") : t("Depositar no cofre")} sub={t("Cofre: {v}", { v: money(fin.vault) })} onClose={() => setAction(null)} />
            <Field label={t("Valor")}><Input type="number" min={1} value={amount || ""} onChange={(e) => setAmount(Math.max(0, Number(e.target.value) || 0))} autoFocus /></Field>
            <div className="flex justify-end gap-2"><Button onClick={() => setAction(null)}>{t("Cancelar")}</Button><Button kind="primary" disabled={amount <= 0} onClick={move}>{t("Confirmar")}</Button></div>
          </Modal>
        )}
        {giving && (
          <Modal onClose={() => setGiving(false)} width={26}>
            <ModalTitle title={t("Devolver a loja?")} sub={t("Não dá para desfazer. Você recebe {v} no banco.", { v: money(data.shop.refund + fin.vault) })} onClose={() => setGiving(false)} />
            <div className="flex justify-end gap-2"><Button onClick={() => setGiving(false)}>{t("Cancelar")}</Button><Button kind="solidDanger" icon={<Percent size={13} />} onClick={giveBack}>{t("Devolver")}</Button></div>
          </Modal>
        )}
      </AnimatePresence>
    </div>
  )
}
