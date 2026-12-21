import { useEffect, useState } from "react"
import { AnimatePresence } from "motion/react"
import { ArrowLeft, Crosshair, FileText, MapPin, Navigation, Plus, Search, Settings, Store, Trash2, Volume2, X } from "lucide-react"
import { Button, Card, Chip, Empty, Field, Input, Label, LoadError, Loading, Modal, ModalTitle, Note, Tabs, TextArea, Toggle, cx } from "@/components/ui"
import { HeaderTitle, ItemThumb, Tablet, useEscape, useReason, type NavItem } from "@/components/common"
import { asList, call, nui } from "@/lib/nui"
import { feedback, useStore } from "@/lib/store"
import { dateTime, money } from "@/lib/format"
import { t } from "@/lib/i18n"
import type { AdminPayload, Alarm, AdminProduct, AdminShop, CatalogItem, Location, LogRow, Point, Settings as SettingsT, ShopSummary } from "@/lib/types"

type Tab = "shops" | "logs" | "settings"

export function AdminApp({ payload }: { payload: AdminPayload }) {
  const close = useStore((s) => s.close)
  const [tab, setTab] = useState<Tab>("shops")
  const [shops, setShops] = useState<ShopSummary[]>(asList(payload.shops))
  const [editing, setEditing] = useState<number | null>(null)
  const [creating, setCreating] = useState(false)
  const reason = useReason()
  useEscape(() => { if (!editing && !creating && !reason.state) close() })

  const nav: NavItem[] = [
    { id: "shops", label: t("Lojas"), icon: <Store size={16} />, section: t("Staff") },
    { id: "logs", label: t("Registros"), icon: <FileText size={16} /> },
    { id: "settings", label: t("Configurações"), icon: <Settings size={16} /> },
  ]
  const title = tab === "shops" ? (editing ? t("Editar loja") : t("Lojas da cidade")) : tab === "logs" ? t("Registros") : t("Configurações")

  return (
    <Tablet nav={nav} active={tab} onNav={(id) => { setTab(id as Tab); setEditing(null) }}
      header={<HeaderTitle title={title} sub={tab === "shops" && !editing ? t("{n} lojas · faturamento dos últimos 7 dias", { n: shops.length }) : undefined} />}>
      {tab === "shops" && (editing ? (
        <ShopEditor id={editing} payload={payload} ask={reason.ask} onBack={() => setEditing(null)} onSaved={(list) => setShops(list)} />
      ) : (
        <ShopList shops={shops} onEdit={setEditing} onCreate={() => setCreating(true)} />
      ))}
      {tab === "logs" && <LogsTab shops={shops} />}
      {tab === "settings" && <SettingsTab initial={payload.settings} />}
      <AnimatePresence>
        {creating && <CreateModal payload={payload} onClose={() => setCreating(false)} onCreated={(id, list) => { setShops(list); setCreating(false); setEditing(id) }} />}
        {reason.state && <ReasonModal title={reason.state.title} onDone={reason.done} />}
      </AnimatePresence>
    </Tablet>
  )
}

function ReasonModal({ title, onDone }: { title: string; onDone: (v: string | null) => void }) {
  const [text, setText] = useState("")
  return (
    <Modal onClose={() => onDone(null)} width={26}>
      <ModalTitle title={title} sub={t("O motivo fica nos registros.")} onClose={() => onDone(null)} />
      <TextArea rows={3} value={text} onChange={(e) => setText(e.target.value)} placeholder={t("Motivo")} autoFocus />
      <div className="flex justify-end gap-2"><Button onClick={() => onDone(null)}>{t("Cancelar")}</Button><Button kind="primary" disabled={text.trim().length < 3} onClick={() => onDone(text.trim())}>{t("Confirmar")}</Button></div>
    </Modal>
  )
}

// ---------------------------------------------------------------------------------------------------------------- lista
function ShopList({ shops, onEdit, onCreate }: { shops: ShopSummary[]; onEdit: (id: number) => void; onCreate: () => void }) {
  const [query, setQuery] = useState("")
  const [search, setSearch] = useState("")
  const list = shops.filter((s) => !search || (s.name + " " + (s.where || "") + " " + (s.ownerName || "")).toLowerCase().includes(search.toLowerCase()))
  return (
    <div className="flex flex-col gap-4">
      <div className="flex gap-2">
        <form className="flex gap-2 flex-1" onSubmit={(e) => { e.preventDefault(); setSearch(query.trim()) }}>
          <Input value={query} onChange={(e) => setQuery(e.target.value)} placeholder={t("Buscar por nome, lugar ou dono")} className="flex-1" />
          <Button type="submit" icon={<Search size={14} />}>{t("Buscar ↵")}</Button>
        </form>
        <Button kind="primary" icon={<Plus size={14} />} onClick={onCreate}>{t("Nova loja")}</Button>
      </div>
      <Card pad="p-0">
        {list.length === 0 && <Empty>{t("Nenhuma loja encontrada.")}</Empty>}
        {list.map((s) => (
          <button key={s.id} onClick={() => onEdit(s.id)} className="w-full text-left flex items-center gap-3 px-4 py-3 border-b border-divider last:border-0 text-xs hover:bg-hover cursor-pointer">
            <div className="flex-1 min-w-0">
              <div className="flex items-center gap-2"><span className="text-[0.8125rem] font-semibold text-text">{s.name}</span>{!s.active && <Chip tone="warn">{t("Pausada")}</Chip>}</div>
              <div className="text-faint">{t("{w} · {n} locais · {p} produtos", { w: s.where || "-", n: s.locations, p: s.products })}{s.groups ? " · " + t("só {g}", { g: s.groups }) : ""}</div>
            </div>
            <div className="w-40">
              {s.ownerKind === "city" ? <Chip tone={s.forSale ? "info" : "neutral"}>{s.forSale ? t("À venda · {v}", { v: money(s.price) }) : t("Da cidade")}</Chip>
                : <Chip tone="primary">{s.ownerKind === "org" ? t("Org: {n}", { n: s.ownerName || "-" }) : s.ownerName}</Chip>}
            </div>
            <div className="flex gap-1 w-44">{s.pos && <Chip>{t("Caixa")}</Chip>}{s.mission && <Chip>{t("Entrega")}</Chip>}{s.robbery && <Chip tone="danger">{t("Roubo")}</Chip>}</div>
            <span className="font-num font-bold text-sm text-text w-24 text-right">{money(s.revenue)}</span>
          </button>
        ))}
      </Card>
    </div>
  )
}

function CreateModal({ payload, onClose, onCreated }: { payload: AdminPayload; onClose: () => void; onCreated: (id: number, list: ShopSummary[]) => void }) {
  const models = asList<AdminPayload["models"][number]>(payload.models)
  const [model, setModel] = useState(models[0]?.id || "")
  const [name, setName] = useState("")
  const create = async () => {
    const r = await call<{ id: number; shops: ShopSummary[] }>("admin:create", { model, name })
    if (feedback(r, t("Loja criada pausada. Marque os pontos e ligue quando estiver pronta.")) && r.success) onCreated(r.id, asList(r.shops))
  }
  return (
    <Modal onClose={onClose} width={32}>
      <ModalTitle title={t("Nova loja")} sub={t("Ela nasce onde você está, com os produtos do modelo.")} onClose={onClose} />
      <Field label={t("Modelo")}>
        <div className="grid grid-cols-3 gap-1.5">
          {models.map((m) => (
            <button key={m.id} onClick={() => setModel(m.id)} className={cx("h-10 rounded-lg text-xs cursor-pointer border", model === m.id ? "border-2 border-primary bg-sel text-nav-text font-bold" : "border-line bg-panel text-text")}>{m.label}</button>
          ))}
        </div>
      </Field>
      <Field label={t("Nome")}><Input value={name} onChange={(e) => setName(e.target.value)} placeholder={models.find((m) => m.id === model)?.label} /></Field>
      <div className="flex justify-end gap-2"><Button onClick={onClose}>{t("Cancelar")}</Button><Button kind="primary" disabled={!model} onClick={create}>{t("Criar aqui")}</Button></div>
    </Modal>
  )
}

// ---------------------------------------------------------------------------------------------------------------- edição
type EditTab = "general" | "places" | "products" | "owner" | "ops" | "robbery"

function ShopEditor({ id, payload, ask, onBack, onSaved }: { id: number; payload: AdminPayload; ask: (title: string) => Promise<string | null>; onBack: () => void; onSaved: (list: ShopSummary[]) => void }) {
  const [shop, setShop] = useState<AdminShop | null>(null)
  const [error, setError] = useState<unknown>(null)
  const [tab, setTab] = useState<EditTab>("general")
  const [dirty, setDirty] = useState(false)
  const [busy, setBusy] = useState(false)

  const load = async () => {
    const r = await call<{ shop: AdminShop }>("admin:shop", { id })
    if (r.success) { setShop({ ...r.shop, locations: asList(r.shop.locations), products: asList(r.shop.products), departments: asList(r.shop.departments) }); setDirty(false) } else setError(r)
  }
  // o setState só acontece depois da resposta do servidor
  // eslint-disable-next-line react-hooks/exhaustive-deps, react-hooks/set-state-in-effect
  useEffect(() => { load() }, [])

  if (error) return <LoadError result={error} onRetry={() => { setError(null); load() }} />
  if (!shop) return <Loading />

  const patch = (p: Partial<AdminShop>) => { setShop({ ...shop, ...p }); setDirty(true) }
  const save = async () => {
    setBusy(true)
    const r = await call<{ shops: ShopSummary[] }>("admin:save", { shop })
    setBusy(false)
    if (feedback(r, t("Loja salva.")) && r.success) { onSaved(asList(r.shops)); load() }
  }
  const teleport = async () => {
    const r = await call("admin:teleport", { shopId: id })
    feedback(r)
  }
  const remove = async () => {
    const why = await ask(t("Apagar {n}?", { n: shop.name }))
    if (!why) return
    const r = await call<{ shops: ShopSummary[] }>("admin:delete", { id, reason: why })
    if (feedback(r, t("Loja apagada.")) && r.success) { onSaved(asList(r.shops)); onBack() }
  }

  return (
    <div className="flex flex-col gap-4">
      <div className="flex items-center gap-3">
        <Button small kind="ghost" icon={<ArrowLeft size={14} />} onClick={onBack}>{t("Voltar")}</Button>
        <div className="flex-1 font-title font-extrabold text-base text-text truncate">{shop.name}</div>
        <Toggle on={shop.active} onChange={(v) => patch({ active: v })} label={shop.active ? t("Ativa") : t("Pausada")} />
        <Button kind="ghost" icon={<Navigation size={13} />} onClick={teleport} title={t("Teleporta você para a loja (pontos salvos)")}>{t("Ir até a loja")}</Button>
        <Button kind="danger" icon={<Trash2 size={13} />} onClick={remove}>{t("Apagar")}</Button>
        <Button kind="primary" disabled={!dirty || busy} onClick={save}>{t("Salvar")}</Button>
      </div>
      <Tabs active={tab} onChange={(v) => setTab(v as EditTab)} items={[
        { id: "general", label: t("Geral") }, { id: "places", label: t("Locais") }, { id: "products", label: t("Produtos") },
        { id: "owner", label: t("Venda e dono") }, { id: "ops", label: t("Caixa e reposição") }, { id: "robbery", label: t("Roubo") },
      ]} />
      {tab === "general" && <GeneralTab shop={shop} patch={patch} />}
      {tab === "places" && <PlacesTab shop={shop} patch={patch} />}
      {tab === "products" && <ProductsTab shop={shop} patch={patch} items={asList(payload.items)} />}
      {tab === "owner" && <OwnerTab shop={shop} patch={patch} ask={ask} onChanged={(list) => { onSaved(list); load() }} />}
      {tab === "ops" && <OpsTab shop={shop} patch={patch} />}
      {tab === "robbery" && <RobberyTab shop={shop} patch={patch} alarms={asList(payload.alarms)} />}
    </div>
  )
}

const n = (v: string) => Number(v) || 0

function GeneralTab({ shop, patch }: { shop: AdminShop; patch: (p: Partial<AdminShop>) => void }) {
  return (
    <div className="grid grid-cols-2 gap-4">
      <Card className="flex flex-col gap-3">
        <Label>{t("Loja")}</Label>
        <Field label={t("Nome")}><Input value={shop.name} onChange={(e) => patch({ name: e.target.value })} /></Field>
        <div className="grid grid-cols-2 gap-3">
          <Field label={t("Abre às (h)")}><Input type="number" min={0} max={23} value={shop.hours.open} onChange={(e) => patch({ hours: { ...shop.hours, open: n(e.target.value) } })} /></Field>
          <Field label={t("Fecha às (h)")} hint={t("0 e 24 = sempre aberta")}><Input type="number" min={0} max={24} value={shop.hours.close} onChange={(e) => patch({ hours: { ...shop.hours, close: n(e.target.value) } })} /></Field>
        </div>
        <Field label={t("Só esses grupos compram")} hint={t("Separe por vírgula. Vazio = todo mundo.")}><Input value={shop.groups || ""} onChange={(e) => patch({ groups: e.target.value })} placeholder="Police, Paramedic" /></Field>
      </Card>
      <Card className="flex flex-col gap-3">
        <Label>{t("Pagamento")}</Label>
        <Toggle on={shop.payments.cash} onChange={(v) => patch({ payments: { ...shop.payments, cash: v } })} label={t("Dinheiro")} />
        <Toggle on={shop.payments.bank} onChange={(v) => patch({ payments: { ...shop.payments, bank: v } })} label={t("Débito (banco)")} />
        <Toggle on={shop.payments.card} onChange={(v) => patch({ payments: { ...shop.payments, card: v } })} label={t("Cartão (precisa do item cartão)")} />
        <Label>{t("Blip no mapa")}</Label>
        <Toggle on={shop.blip.show} onChange={(v) => patch({ blip: { ...shop.blip, show: v } })} label={t("Mostrar no mapa")} />
        <div className="grid grid-cols-2 gap-3">
          <Field label={t("Ícone (sprite)")}><Input type="number" value={shop.blip.sprite} onChange={(e) => patch({ blip: { ...shop.blip, sprite: n(e.target.value) } })} /></Field>
          <Field label={t("Cor")}><Input type="number" value={shop.blip.color} onChange={(e) => patch({ blip: { ...shop.blip, color: n(e.target.value) } })} /></Field>
        </div>
      </Card>
    </div>
  )
}

type SinglePoint = "npc" | "safe" | "dock"
const POINTS: { id: SinglePoint; label: string; hint: string }[] = [
  { id: "npc", label: "Atendente (NPC)", hint: "Onde o cliente abre a loja" },
  { id: "safe", label: "Cofre", hint: "Roubo do cofre" },
  { id: "dock", label: "Doca de entrega", hint: "Onde as caixas da entrega são deixadas" },
]

const coords = (p?: Point) => (p ? `${p.x.toFixed(1)}, ${p.y.toFixed(1)}, ${p.z.toFixed(1)}` : t("não marcado"))

function PointBox({ title, hint, value, onMark, onClear }: { title: string; hint: string; value?: Point; onMark: () => void; onClear?: () => void }) {
  return (
    <div className="rounded-xl border border-line p-2.5 flex flex-col gap-1.5">
      <div className="text-xs font-semibold text-text">{title}</div>
      <div className="text-[0.6875rem] text-faint leading-tight">{hint}</div>
      <div className="font-mono text-[0.625rem] text-muted h-4">{coords(value)}</div>
      <div className="flex gap-1">
        <Button small full onClick={onMark}>{value ? t("Remarcar") : t("Marcar no jogo")}</Button>
        {value && onClear && <Button small kind="ghost" onClick={onClear}><X size={12} /></Button>}
      </div>
    </div>
  )
}

function PlacesTab({ shop, patch }: { shop: AdminShop; patch: (p: Partial<AdminShop>) => void }) {
  const setLoc = (index: number, value: Partial<Location>) => patch({ locations: shop.locations.map((l, i) => (i === index ? { ...l, ...value } : l)) })
  const mark = async (label: string) => {
    const r = await nui<{ success: boolean; pos?: Point }>("mark", { label })
    return r?.success && r.pos ? r.pos : null
  }
  const markPoint = async (index: number, point: (typeof POINTS)[number]) => {
    const pos = await mark(t(point.label))
    if (pos) setLoc(index, { [point.id]: pos })
  }
  const markRegister = async (index: number, n: number) => {
    const pos = await mark(t("Registradora {n}", { n: n + 1 }))
    if (!pos) return
    const list = [...(shop.locations[index].registers || [])]
    list[n] = pos
    setLoc(index, { registers: list })
  }
  const removeRegister = (index: number, n: number) => setLoc(index, { registers: (shop.locations[index].registers || []).filter((_, i) => i !== n) })
  const add = () => patch({ locations: [...shop.locations, { id: Math.max(0, ...shop.locations.map((l) => l.id)) + 1, label: t("Local {n}", { n: shop.locations.length + 1 }), registers: [] }] })
  return (
    <div className="flex flex-col gap-3">
      <Note icon={<Crosshair size={14} className="text-primary" />}>{t("“Marcar no jogo”: o painel some, você anda até o lugar e aperta E. Backspace cancela. Cada local precisa do atendente ou de pelo menos uma registradora.")}</Note>
      {shop.locations.map((loc, index) => {
        const registers = loc.registers || []
        return (
          <Card key={loc.id} className="flex flex-col gap-3">
            <div className="flex items-center gap-3">
              <MapPin size={15} className="text-primary" />
              <Input value={loc.label} onChange={(e) => setLoc(index, { label: e.target.value })} className="w-64" />
              <Input value={loc.npcModel || ""} onChange={(e) => setLoc(index, { npcModel: e.target.value })} placeholder={t("Modelo do NPC (opcional)")} className="w-64" />
              <div className="flex-1" />
              <Button small kind="ghost" icon={<Navigation size={12} />} onClick={() => call("admin:teleport", { shopId: shop.id, location: loc.id }).then((r) => feedback(r))}>{t("Ir até lá")}</Button>
              <Button small kind="danger" icon={<X size={12} />} onClick={() => patch({ locations: shop.locations.filter((_, i) => i !== index) })}>{t("Tirar local")}</Button>
            </div>
            <div className="grid grid-cols-3 gap-2">
              {POINTS.map((p) => (
                <PointBox key={p.id} title={t(p.label)} hint={t(p.hint)} value={loc[p.id]} onMark={() => markPoint(index, p)} onClear={() => setLoc(index, { [p.id]: undefined })} />
              ))}
            </div>
            <Label right={<Button small icon={<Plus size={12} />} disabled={registers.length >= 10} onClick={() => markRegister(index, registers.length)}>{t("Adicionar registradora")}</Button>}>
              {t("Registradoras · {n}", { n: registers.length })}
            </Label>
            <div className="text-[0.6875rem] text-faint -mt-1.5">{t("Em cada registradora o cliente compra, o funcionário abre o caixa (com fila própria) e dá para roubar, cada uma com o seu tempo de espera.")}</div>
            {registers.length === 0 ? <div className="text-xs text-faint">{t("Nenhuma registradora. Sem ela não tem caixa (PDV) nem roubo de caixa neste local.")}</div> : (
              <div className="grid grid-cols-5 gap-2">
                {registers.map((r, n) => (
                  <PointBox key={n} title={t("Registradora {n}", { n: n + 1 })} hint={t("Compra, caixa e roubo")} value={r} onMark={() => markRegister(index, n)} onClear={() => removeRegister(index, n)} />
                ))}
              </div>
            )}
          </Card>
        )
      })}
      <div><Button icon={<Plus size={14} />} onClick={add} disabled={shop.locations.length >= 10}>{t("Adicionar local")}</Button></div>
    </div>
  )
}

function ProductsTab({ shop, patch, items }: { shop: AdminShop; patch: (p: Partial<AdminShop>) => void; items: CatalogItem[] }) {
  const [query, setQuery] = useState("")
  const [search, setSearch] = useState("")
  const [dept, setDept] = useState(shop.departments[0]?.id || "")
  const byId = Object.fromEntries(items.map((i) => [i.id, i]))
  const setProduct = (item: string, value: Partial<AdminProduct>) => patch({ products: shop.products.map((p) => (p.item === item ? { ...p, ...value } : p)) })
  const addItem = (item: CatalogItem) => {
    if (shop.products.some((p) => p.item === item.id)) return
    patch({ products: [...shop.products, { item: item.id, dept: dept || shop.departments[0]?.id || "all", price: 10, cost: 5, max: 0, sell: 0 }] })
  }
  const found = search ? items.filter((i) => (i.id + " " + i.name).toLowerCase().includes(search.toLowerCase())).slice(0, 30) : []
  const shown = shop.products.filter((p) => !dept || p.dept === dept)
  return (
    <div className="grid grid-cols-[1fr_19rem] gap-4">
      <div className="flex flex-col gap-3 min-w-0">
        <div className="flex gap-1.5 flex-wrap items-center">
          {shop.departments.map((d, i) => (
            <span key={d.id} className="inline-flex items-center">
              <Chip active={dept === d.id} onClick={() => setDept(d.id)}>{d.name} · {shop.products.filter((p) => p.dept === d.id).length}</Chip>
              {dept === d.id && shop.departments.length > 1 && (
                <button className="ml-0.5 text-faint cursor-pointer" aria-label={t("Tirar departamento")}
                  onClick={() => { const rest = shop.departments.filter((_, j) => j !== i); patch({ departments: rest, products: shop.products.map((p) => (p.dept === d.id ? { ...p, dept: rest[0].id } : p)) }); setDept(rest[0].id) }}><X size={12} /></button>
              )}
            </span>
          ))}
          <Button small kind="ghost" icon={<Plus size={12} />} onClick={() => {
            const name = t("Novo departamento")
            const id = "d" + Date.now().toString(36)
            patch({ departments: [...shop.departments, { id, name }] }); setDept(id)
          }}>{t("Departamento")}</Button>
        </div>
        {dept && (
          <Field label={t("Nome do departamento")}>
            <Input value={shop.departments.find((d) => d.id === dept)?.name || ""} onChange={(e) => patch({ departments: shop.departments.map((d) => (d.id === dept ? { ...d, name: e.target.value } : d)) })} className="w-72" />
          </Field>
        )}
        <Card pad="p-0">
          <table className="w-full text-xs">
            <thead className="text-faint text-[0.6875rem] uppercase tracking-wider">
              <tr className="border-b border-divider">
                <th className="text-left font-semibold p-2.5">{t("Item")}</th><th className="font-semibold p-2.5">{t("Preço")}</th><th className="font-semibold p-2.5">{t("Custo")}</th>
                <th className="font-semibold p-2.5" title={t("0 = sem limite")}>{t("Estoque máx.")}</th><th className="font-semibold p-2.5" title={t("0 = não compra")}>{t("Compra por")}</th><th className="font-semibold p-2.5">{t("Grupos")}</th><th />
              </tr>
            </thead>
            <tbody>
              {shown.length === 0 && <tr><td colSpan={7}><Empty>{t("Busque um item ao lado para adicionar.")}</Empty></td></tr>}
              {shown.map((p) => (
                <tr key={p.item} className="border-b border-divider last:border-0">
                  <td className="p-2.5"><div className="flex items-center gap-2"><ItemThumb src={p.image || byId[p.item]?.image} fallback={p.image ? byId[p.item]?.image || byId[p.item]?.fallback : byId[p.item]?.fallback} size="sm" /><div className="min-w-0"><div className="font-semibold text-text truncate">{byId[p.item]?.name || p.item}</div><div className="text-faint font-mono text-[0.625rem]">{p.item}</div>
                    <Input value={p.image || ""} onChange={(e) => setProduct(p.item, { image: e.target.value.trim() || undefined })} placeholder={t("Imagem (link opcional)")} title={t("Link https:// ou nui:// só para este produto. Vazio usa a imagem padrão do item.")} className="w-44 mt-1 !h-7 text-[0.6875rem]" /></div></div></td>
                  <td className="p-1.5"><Input type="number" value={p.basePrice ?? p.price} onChange={(e) => setProduct(p.item, { price: n(e.target.value), basePrice: n(e.target.value) })} className="w-20 text-center" /></td>
                  <td className="p-1.5"><Input type="number" value={p.cost} onChange={(e) => setProduct(p.item, { cost: n(e.target.value) })} className="w-20 text-center" /></td>
                  <td className="p-1.5"><Input type="number" value={p.max} onChange={(e) => setProduct(p.item, { max: n(e.target.value) })} className="w-20 text-center" /></td>
                  <td className="p-1.5"><Input type="number" value={p.sell} onChange={(e) => setProduct(p.item, { sell: n(e.target.value) })} className="w-20 text-center" /></td>
                  <td className="p-1.5"><Input value={p.groups || ""} onChange={(e) => setProduct(p.item, { groups: e.target.value })} placeholder={t("todos")} className="w-24" /></td>
                  <td className="p-1.5"><button className="text-faint cursor-pointer" aria-label={t("Tirar")} onClick={() => patch({ products: shop.products.filter((x) => x.item !== p.item) })}><X size={14} /></button></td>
                </tr>
              ))}
            </tbody>
          </table>
        </Card>
      </div>
      <Card className="flex flex-col gap-3 self-start">
        <Label>{t("Adicionar item")}</Label>
        <form className="flex gap-2" onSubmit={(e) => { e.preventDefault(); setSearch(query.trim()) }}>
          <Input value={query} onChange={(e) => setQuery(e.target.value)} placeholder={t("Nome ou código")} className="flex-1" />
          <Button type="submit" icon={<Search size={14} />}>{t("Buscar ↵")}</Button>
        </form>
        <div className="flex flex-col gap-1 max-h-96 overflow-auto">
          {search && found.length === 0 && <Empty>{t("Nenhum item com esse nome.")}</Empty>}
          {found.map((i) => {
            const has = shop.products.some((p) => p.item === i.id)
            return (
              <button key={i.id} disabled={has} onClick={() => addItem(i)} className="flex items-center gap-2 rounded-lg px-2 py-1.5 text-left hover:bg-hover cursor-pointer disabled:opacity-50">
                <ItemThumb src={i.image} fallback={i.fallback} size="sm" />
                <div className="flex-1 min-w-0"><div className="text-xs font-semibold text-text truncate">{i.name}</div><div className="text-[0.625rem] font-mono text-faint">{i.id}</div></div>
                {has ? <Chip>{t("Já tem")}</Chip> : <Plus size={14} className="text-primary" />}
              </button>
            )
          })}
        </div>
        <div className="text-[0.6875rem] text-faint">{t("Entra no departamento selecionado. Estoque máx. 0 = sem limite (não precisa repor).")}</div>
      </Card>
    </div>
  )
}

function OwnerTab({ shop, patch, ask, onChanged }: { shop: AdminShop; patch: (p: Partial<AdminShop>) => void; ask: (title: string) => Promise<string | null>; onChanged: (list: ShopSummary[]) => void }) {
  const p = shop.purchasable
  const set = (v: Partial<AdminShop["purchasable"]>) => patch({ purchasable: { ...p, ...v } })
  const [kind, setKind] = useState<"city" | "player" | "org">("player")
  const [target, setTarget] = useState("")
  const owner = shop.owner || { kind: "city" }
  const change = async () => {
    const why = await ask(kind === "city" ? t("Devolver a loja para a cidade?") : t("Passar a loja para outro dono?"))
    if (!why) return
    const r = await call<{ shops: ShopSummary[] }>("admin:setOwner", { id: shop.id, kind, target, reason: why })
    if (feedback(r, t("Dono alterado.")) && r.success) onChanged(asList(r.shops))
  }
  return (
    <div className="grid grid-cols-2 gap-4">
      <Card className="flex flex-col gap-3">
        <Label>{t("Jogadores podem comprar")}</Label>
        <Toggle on={p.enabled} onChange={(v) => set({ enabled: v })} label={t("À venda quando for da cidade")} />
        <div className="grid grid-cols-2 gap-3">
          <Field label={t("Preço da loja")}><Input type="number" value={p.price} onChange={(e) => set({ price: n(e.target.value) })} /></Field>
          <Field label={t("Imposto sobre vendas (%)")}><Input type="number" value={p.tax} onChange={(e) => set({ tax: n(e.target.value) })} /></Field>
          <Field label={t("Preço mínimo (% abaixo do base)")}><Input type="number" value={p.priceMin} onChange={(e) => set({ priceMin: n(e.target.value) })} /></Field>
          <Field label={t("Preço máximo (% acima do base)")}><Input type="number" value={p.priceMax} onChange={(e) => set({ priceMax: n(e.target.value) })} /></Field>
          <Field label={t("Comissão máxima (%)")}><Input type="number" value={p.commissionMax} onChange={(e) => set({ commissionMax: n(e.target.value) })} /></Field>
          <Field label={t("Comissão da equipe: raio (m)")} hint={t("Só quem está até essa distância da loja ganha. 0 = qualquer lugar.")}><Input type="number" value={p.teamRadius ?? 0} onChange={(e) => set({ teamRadius: n(e.target.value) })} /></Field>
          <Field label={t("Devolução paga (%)")}><Input type="number" value={p.refund} onChange={(e) => set({ refund: n(e.target.value) })} /></Field>
          <Field label={t("Perde após N dias sem estoque")}><Input type="number" value={p.lostAfterDays} onChange={(e) => set({ lostAfterDays: n(e.target.value) })} /></Field>
          <Field label={t("Perde após N dias sem a equipe abrir o tablet")}><Input type="number" value={p.inactiveDays} onChange={(e) => set({ inactiveDays: n(e.target.value) })} /></Field>
        </div>
        <Toggle on={p.orgAllowed} onChange={(v) => set({ orgAllowed: v })} label={t("Organizações podem comprar")} />
      </Card>
      <Card className="flex flex-col gap-3 self-start">
        <Label>{t("Dono atual")}</Label>
        <div className="text-[0.8125rem] text-text font-semibold">{owner.kind === "city" ? t("Cidade") : owner.name}</div>
        {owner.kind !== "city" && <div className="text-xs text-muted">{t("{k} desde {d} · cofre {v}", { k: owner.kind === "org" ? t("Organização") : t("Jogador"), d: dateTime(owner.since), v: money(shop.vault) })}</div>}
        <Label>{t("Trocar dono")}</Label>
        <div className="grid grid-cols-3 gap-1.5">
          {(["player", "org", "city"] as const).map((k) => (
            <button key={k} onClick={() => setKind(k)} className={cx("h-9 rounded-lg text-xs cursor-pointer border", kind === k ? "border-2 border-primary bg-sel text-nav-text font-bold" : "border-line bg-panel text-text")}>
              {k === "player" ? t("Jogador") : k === "org" ? t("Organização") : t("Cidade")}
            </button>
          ))}
        </div>
        {kind !== "city" && <Field label={kind === "player" ? t("Passaporte") : t("Grupo da organização")}><Input value={target} onChange={(e) => setTarget(e.target.value)} /></Field>}
        <Note>{t("Trocar o dono zera o cofre, a equipe e os pedidos. Pede motivo e fica nos registros.")}</Note>
        <div><Button kind="primary" disabled={kind !== "city" && !target.trim()} onClick={change}>{t("Trocar dono")}</Button></div>
      </Card>
    </div>
  )
}

function OpsTab({ shop, patch }: { shop: AdminShop; patch: (p: Partial<AdminShop>) => void }) {
  const pos = shop.pos
  const r = shop.restock
  const setR = (v: Partial<AdminShop["restock"]>) => patch({ restock: { ...r, ...v } })
  return (
    <div className="grid grid-cols-2 gap-4">
      <Card className="flex flex-col gap-3 self-start">
        <Label>{t("Caixa (PDV)")}</Label>
        <Toggle on={pos.enabled} onChange={(v) => patch({ pos: { ...pos, enabled: v } })} label={t("Funcionário pode atender no caixa")} />
        <Toggle on={pos.selfCheckout} onChange={(v) => patch({ pos: { ...pos, selfCheckout: v } })} label={t("Autoatendimento quando não tem ninguém no caixa")} />
        <Field label={t("Máximo de pessoas na fila")}><Input type="number" value={pos.queueLimit} onChange={(e) => patch({ pos: { ...pos, queueLimit: n(e.target.value) } })} className="w-32" /></Field>
      </Card>
      <Card className="flex flex-col gap-3">
        <Label>{t("Reposição")}</Label>
        <Toggle on={r.auto} onChange={(v) => setR({ auto: v })} label={t("Entrega automática (com frete)")} />
        <div className="grid grid-cols-2 gap-3">
          <Field label={t("Tempo de entrega (min)")}><Input type="number" value={r.autoMinutes} onChange={(e) => setR({ autoMinutes: n(e.target.value) })} /></Field>
          <Field label={t("Frete")}><Input type="number" value={r.freight} onChange={(e) => setR({ freight: n(e.target.value) })} /></Field>
        </div>
        <Toggle on={r.mission} onChange={(v) => setR({ mission: v })} label={t("Missão de entrega (funcionário busca as caixas)")} />
        <div className="grid grid-cols-2 gap-3">
          <Field label={t("Entregador ganha por caixa")}><Input type="number" value={r.perCrate} onChange={(e) => setR({ perCrate: n(e.target.value) })} /></Field>
          <Field label={t("Itens por caixa")}><Input type="number" value={r.itemsPerCrate} onChange={(e) => setR({ itemsPerCrate: n(e.target.value) })} /></Field>
        </div>
        <Toggle on={r.cityRestock} onChange={(v) => setR({ cityRestock: v })} label={t("Loja da cidade se repõe sozinha")} />
      </Card>
    </div>
  )
}

function RobberyTab({ shop, patch, alarms }: { shop: AdminShop; patch: (p: Partial<AdminShop>) => void; alarms: Alarm[] }) {
  const r = shop.robbery
  const set = (v: Partial<AdminShop["robbery"]>) => patch({ robbery: { ...r, ...v } })
  const alarm = r.alarm || { enabled: true, sound: alarms[0]?.id || "", duration: 60, range: 50 }
  const setAlarm = (v: Partial<typeof alarm>) => set({ alarm: { ...alarm, ...v } })
  return (
    <Card className="flex flex-col gap-3 max-w-[40rem]">
      <Toggle on={r.enabled} onChange={(v) => set({ enabled: v })} label={t("Esta loja pode ser roubada")} />
      <div className="grid grid-cols-3 gap-3">
        <Field label={t("Policiais em serviço (mín.)")}><Input type="number" value={r.minPolice} onChange={(e) => set({ minPolice: n(e.target.value) })} /></Field>
        <Field label={t("Espera entre roubos (min)")}><Input type="number" value={r.cooldown} onChange={(e) => set({ cooldown: n(e.target.value) })} /></Field>
        <div />
        <Field label={t("Tempo no caixa (s)")}><Input type="number" value={r.registerTime} onChange={(e) => set({ registerTime: n(e.target.value) })} /></Field>
        <Field label={t("Caixa paga de")}><Input type="number" value={r.register[0]} onChange={(e) => set({ register: [n(e.target.value), r.register[1]] })} /></Field>
        <Field label={t("até")}><Input type="number" value={r.register[1]} onChange={(e) => set({ register: [r.register[0], n(e.target.value)] })} /></Field>
        <Field label={t("Tempo no cofre (s)")}><Input type="number" value={r.safeTime} onChange={(e) => set({ safeTime: n(e.target.value) })} /></Field>
        <Field label={t("Cofre paga de")}><Input type="number" value={r.safe[0]} onChange={(e) => set({ safe: [n(e.target.value), r.safe[1]] })} /></Field>
        <Field label={t("até")}><Input type="number" value={r.safe[1]} onChange={(e) => set({ safe: [r.safe[0], n(e.target.value)] })} /></Field>
      </div>
      <Toggle on={r.alert} onChange={(v) => set({ alert: v })} label={t("Avisar a polícia")} />
      {r.alert && (
        <div className="flex flex-col gap-3 border border-divider rounded-lg p-3">
          <Toggle on={alarm.enabled} onChange={(v) => setAlarm({ enabled: v })} label={t("Tocar alarme na loja quando a polícia for avisada")} />
          {alarm.enabled && (
            <div className="grid grid-cols-[1fr_auto_6.5rem_6.5rem] gap-3 items-end">
              <Field label={t("Som do alarme")}>
                <select value={alarm.sound} onChange={(e) => setAlarm({ sound: e.target.value })} className="h-9 px-2 bg-bg border border-line rounded-lg text-xs text-text w-full">
                  {alarms.map((a) => <option key={a.id} value={a.id}>{a.label}</option>)}
                </select>
              </Field>
              <Button small kind="ghost" icon={<Volume2 size={13} />} onClick={() => nui("alarmTest", { sound: alarm.sound })}>{t("Testar som")}</Button>
              <Field label={t("Duração (s)")}><Input type="number" value={alarm.duration} onChange={(e) => setAlarm({ duration: n(e.target.value) })} /></Field>
              <Field label={t("Ouve até (m)")}><Input type="number" value={alarm.range} onChange={(e) => setAlarm({ range: n(e.target.value) })} /></Field>
            </div>
          )}
        </div>
      )}
      <Toggle on={r.takeVault} onChange={(v) => set({ takeVault: v })} label={t("Lojas de jogador: o roubo do cofre sai do cofre da loja")} />
      <Note>{t("O dinheiro do roubo é pago sujo. O aviso à polícia usa Config.PoliceAlert (por padrão o NotifyPush da base).")}</Note>
    </Card>
  )
}

// ---------------------------------------------------------------------------------------------------------------- registros
const KINDS = ["sale", "order", "staff", "price", "vault", "owner", "robbery", "admin"]
const KIND_LABEL: Record<string, string> = { sale: "Venda", order: "Pedido", staff: "Equipe", price: "Preço", vault: "Cofre", owner: "Dono", robbery: "Roubo", admin: "Staff" }

function LogsTab({ shops }: { shops: ShopSummary[] }) {
  const [shopId, setShopId] = useState<number | "">("")
  const [kind, setKind] = useState("")
  const [query, setQuery] = useState("")
  const [filters, setFilters] = useState({ shopId: "" as number | "", kind: "", search: "" })
  const [rows, setRows] = useState<LogRow[] | null>(null)
  const [error, setError] = useState<unknown>(null)
  const load = async (f = filters) => {
    const r = await call<{ logs: LogRow[] }>("admin:logs", { shopId: f.shopId || null, kind: f.kind, search: f.search })
    if (r.success) setRows(asList(r.logs)); else setError(r)
  }
  // o setState só acontece depois da resposta do servidor
  // eslint-disable-next-line react-hooks/exhaustive-deps, react-hooks/set-state-in-effect
  useEffect(() => { load() }, [])
  const apply = () => { const f = { shopId, kind, search: query.trim() }; setFilters(f); setRows(null); setError(null); load(f) }
  return (
    <div className="flex flex-col gap-4">
      <form className="flex gap-2" onSubmit={(e) => { e.preventDefault(); apply() }}>
        <select value={shopId} onChange={(e) => setShopId(e.target.value ? Number(e.target.value) : "")} className="h-9 px-2 bg-bg border border-line rounded-lg text-xs text-text">
          <option value="">{t("Todas as lojas")}</option>
          {shops.map((s) => <option key={s.id} value={s.id}>{s.name}</option>)}
        </select>
        <select value={kind} onChange={(e) => setKind(e.target.value)} className="h-9 px-2 bg-bg border border-line rounded-lg text-xs text-text">
          <option value="">{t("Tudo")}</option>
          {KINDS.map((k) => <option key={k} value={k}>{t(KIND_LABEL[k])}</option>)}
        </select>
        <Input value={query} onChange={(e) => setQuery(e.target.value)} placeholder={t("Passaporte, nome ou texto")} className="flex-1" />
        <Button type="submit" icon={<Search size={14} />}>{t("Buscar ↵")}</Button>
      </form>
      {error ? <LoadError result={error} onRetry={() => { setError(null); setRows(null); load() }} /> : !rows ? <Loading /> : (
        <Card pad="p-0">
          {rows.length === 0 && <Empty>{t("Nada encontrado.")}</Empty>}
          {rows.map((r) => (
            <div key={r.id} className="flex items-center gap-3 px-4 py-2.5 border-b border-divider last:border-0 text-xs">
              <span className="text-faint w-24">{dateTime(r.at)}</span>
              <span className="w-20"><Chip tone={r.kind === "robbery" ? "danger" : r.kind === "admin" || r.kind === "owner" ? "warn" : "neutral"}>{t(KIND_LABEL[r.kind] || r.kind)}</Chip></span>
              <span className="w-40 text-muted truncate">{r.shop || "-"}</span>
              <span className="flex-1 text-text">{r.text}</span>
              <span className="text-muted w-40 text-right truncate">{r.author}{r.passport ? ` (${r.passport})` : ""}</span>
            </div>
          ))}
        </Card>
      )}
    </div>
  )
}

// ---------------------------------------------------------------------------------------------------------------- configurações
function SettingsTab({ initial }: { initial: SettingsT }) {
  const [s, setS] = useState(initial)
  const save = async () => {
    const r = await call<{ settings: SettingsT }>("admin:saveSettings", { settings: s })
    if (feedback(r, t("Configurações salvas.")) && r.success) setS(r.settings)
  }
  return (
    <Card className="flex flex-col gap-3 max-w-[34rem]">
      <div className="grid grid-cols-2 gap-3">
        <Field label={t("Lojas por jogador")}><Input type="number" value={s.maxShopsPerPlayer} onChange={(e) => setS({ ...s, maxShopsPerPlayer: n(e.target.value) })} /></Field>
        <Field label={t("Lojas por organização")}><Input type="number" value={s.maxShopsPerOrg} onChange={(e) => setS({ ...s, maxShopsPerOrg: n(e.target.value) })} /></Field>
        <Field label={t("Guardar registros por (dias)")}><Input type="number" value={s.logDays} onChange={(e) => setS({ ...s, logDays: n(e.target.value) })} /></Field>
      </div>
      <Toggle on={s.showBlips} onChange={(v) => setS({ ...s, showBlips: v })} label={t("Mostrar as lojas no mapa")} />
      <div><Button kind="primary" onClick={save}>{t("Salvar")}</Button></div>
    </Card>
  )
}
