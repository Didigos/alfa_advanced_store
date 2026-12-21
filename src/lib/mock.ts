// Dados de mentira para abrir a interface no navegador (npm run dev): ?view=shop | pos | manage | admin | hud
import type { AdminPayload, AdminShop, ManageData, PosView, ShopView } from "./types"

const now = () => Math.floor(Date.now() / 1000)

export const mockShop: ShopView = {
  id: 1, location: 1, name: "Conveniência 24h", model: "convenience", ownerName: "Família Silva",
  departments: [{ id: "drinks", name: "Bebidas" }, { id: "food", name: "Lanches" }, { id: "misc", name: "Utilidades" }],
  products: [
    { item: "water", label: "Água mineral", weight: 0.25, dept: "drinks", price: 4, stock: 140, sell: 0 },
    { item: "cola", label: "Refrigerante lata", weight: 0.3, dept: "drinks", price: 6, oldPrice: 8, promo: 25, stock: 88, sell: 0 },
    { item: "energy", label: "Energético", weight: 0.3, dept: "drinks", price: 12, stock: 4, sell: 0 },
    { item: "coffee", label: "Café gelado", weight: 0.3, dept: "drinks", price: 9, stock: -1, sell: 0 },
    { item: "milk", label: "Leite", weight: 1, dept: "drinks", price: 6, stock: 0, sell: 0 },
    { item: "sandwich", label: "Sanduíche natural", weight: 0.4, dept: "food", price: 14, stock: 62, sell: 0 },
    { item: "donut", label: "Rosquinha", weight: 0.2, dept: "food", price: 8, stock: 30, sell: 0 },
    { item: "cellphone", label: "Celular", weight: 1, dept: "misc", price: 600, stock: 8, sell: 150 },
  ],
  payments: { cash: true, bank: true, card: true }, cashier: { name: "Ana Souza" }, queue: 1, selfCheckout: false,
  purchase: null, role: null, buysItems: true,
  lastPurchase: [{ item: "water", label: "Água mineral", amount: 2 }, { item: "sandwich", label: "Sanduíche natural", amount: 1 }],
  balance: { cash: 350, bank: 4820 },
}

export const mockPos: PosView = {
  shopId: 1, location: 1, shopName: "Conveniência 24h", name: "Ana Souza", role: "Caixa", maxDiscount: 10,
  payments: { cash: true, bank: true, card: false }, commission: 5, city: false,
  stats: { sales: 23, total: 1940, commission: 97 },
  queue: [
    { source: 3, name: "Marcos Lima", id: "1042", method: "bank", total: 112, at: now() - 40, lines: [
      { item: "sandwich", label: "Sanduíche natural", amount: 2, price: 14, total: 28 },
      { item: "cola", label: "Refrigerante lata", amount: 4, price: 6, total: 24 },
      { item: "kit", label: "Kit primeiros socorros", amount: 1, price: 40, total: 40 },
      { item: "battery", label: "Bateria de celular", amount: 1, price: 15, total: 15 },
      { item: "water", label: "Água mineral", amount: 1, price: 5, total: 5 },
    ] },
    { source: 4, name: "Júlia Prado", id: "1088", method: "cash", total: 34, at: now() - 70, lines: [{ item: "donut", label: "Rosquinha", amount: 2, price: 8, total: 16 }, { item: "coffee", label: "Café gelado", amount: 2, price: 9, total: 18 }] },
  ],
}

const perDay = [1210, 1480, 1620, 1390, 1850, 1940, 1890].map((total, i) => ({ day: String(i), at: now() - (6 - i) * 86400, total }))

export const mockManage: ManageData = {
  shop: { id: 1, name: "Conveniência 24h", model: "convenience", open: true, ownerName: "Família Silva", ownerKind: "org", since: now() - 8 * 86400,
    vault: 6725, tax: 5, commissionMax: 10, lostAfterDays: 7, refund: 60000, selfCheckout: true, queueLimit: 4,
    commission: { mode: "cashier", percent: 0, radius: 150, online: 2 },
    restock: { auto: true, autoMinutes: 20, freight: 80, mission: true, perCrate: 15, itemsPerCrate: 20 } },
  me: { id: "1001", role: "owner", label: "Dono", perms: { sell: true, restock: true, order: true, delivery: true, prices: true, staff: true, withdraw: true }, discount: 100 },
  stats: { today: 1940, yesterday: 1730, week: 11380, profit: 4210, perDay },
  products: [
    { item: "water", label: "Água mineral", dept: "drinks", stock: 140, max: 200, cost: 2, price: 4, basePrice: 4, min: 3, maxPrice: 6, sold: 212 },
    { item: "sandwich", label: "Sanduíche natural", dept: "food", stock: 62, max: 100, cost: 7, price: 14, basePrice: 14, min: 10, maxPrice: 21, sold: 164 },
    { item: "cola", label: "Refrigerante lata", dept: "drinks", stock: 88, max: 150, cost: 3, price: 8, basePrice: 6, min: 4, maxPrice: 9, sold: 131, promo: { percent: 25, until: now() + 7200 } },
    { item: "energy", label: "Energético", dept: "drinks", stock: 4, max: 80, cost: 6, price: 12, basePrice: 12, min: 8, maxPrice: 18, sold: 77 },
    { item: "milk", label: "Leite", dept: "drinks", stock: 0, max: 60, cost: 3, price: 6, basePrice: 6, min: 4, maxPrice: 9, sold: 40 },
  ],
  low: [{ item: "energy", label: "Energético", stock: 4 }, { item: "milk", label: "Leite", stock: 0 }],
  top: [{ item: "water", label: "Água mineral", amount: 212 }, { item: "sandwich", label: "Sanduíche natural", amount: 164 }, { item: "cola", label: "Refrigerante lata", amount: 131 }],
  recent: [
    { tx: "ST8K2P", name: "Marcos Lima", cashier: "Ana Souza", method: "bank", total: 106, at: now() - 300 },
    { tx: "ST8K1X", name: "Júlia Prado", method: "cash", total: 34, at: now() - 720 },
  ],
  employees: [
    { id: "1003", name: "Paula Silva", role: "manager", commission: 6, earned: 380, status: "offline" },
    { id: "1077", name: "Ana Souza", role: "cashier", commission: 5, earned: 412, status: "register" },
    { id: "1120", name: "Pedro Alves", role: "stock", commission: 0, earned: 0, status: "delivery" },
  ],
  roles: [
    { id: "owner", label: "Dono", perms: { sell: true, restock: true, order: true, delivery: true, prices: true, staff: true, withdraw: true }, discount: 100 },
    { id: "manager", label: "Gerente", perms: { sell: true, restock: true, order: true, delivery: true, prices: true, staff: true, withdraw: false }, discount: 20 },
    { id: "stock", label: "Estoquista", perms: { sell: false, restock: true, order: true, delivery: true, prices: false, staff: false, withdraw: false }, discount: 0 },
    { id: "cashier", label: "Caixa", perms: { sell: true, restock: false, order: false, delivery: true, prices: false, staff: false, withdraw: false }, discount: 10 },
  ],
  cashiers: ["Ana Souza"],
  orders: [{ id: "PD4410", units: 160, crates: 8, mode: "mission", status: "waiting", cost: 640, by: "Carlos Silva", at: now() - 600, lines: [{ item: "energy", label: "Energético", amount: 80 }, { item: "milk", label: "Leite", amount: 60 }] }],
}

export const mockAdminShop: AdminShop = {
  id: 1, name: "Conveniência 24h", model: "convenience", active: true, hours: { open: 0, close: 24 }, blip: { show: true, sprite: 52, color: 2 },
  payments: { cash: true, bank: true, card: false }, groups: "",
  locations: [{ id: 1, label: "Praça Legion", npc: { x: 24.5, y: -1346.6, z: 28.5, h: 270 }, registers: [{ x: 24.9, y: -1344.9, z: 28.5 }, { x: 26.1, y: -1345.6, z: 28.5 }], safe: { x: 28.2, y: -1339.2, z: 28.5 } }],
  departments: [{ id: "drinks", name: "Bebidas" }, { id: "food", name: "Lanches" }],
  products: [
    { item: "water", dept: "drinks", price: 4, cost: 2, max: 200, stock: 140, sell: 0 },
    { item: "sandwich", dept: "food", price: 14, cost: 7, max: 100, stock: 62, sell: 0 },
  ],
  purchasable: { enabled: true, price: 120000, tax: 5, priceMin: 30, priceMax: 50, commissionMax: 10, lostAfterDays: 7, inactiveDays: 14, orgAllowed: true, cityFallback: true, refund: 50, teamRadius: 150 },
  pos: { enabled: true, selfCheckout: true, queueLimit: 4 },
  restock: { auto: true, autoMinutes: 20, freight: 80, mission: true, perCrate: 15, itemsPerCrate: 20, cityRestock: true },
  robbery: { enabled: true, minPolice: 3, cooldown: 45, registerTime: 20, safeTime: 60, register: [200, 600], safe: [1000, 3000], alert: true, takeVault: false, alarm: { enabled: true, sound: "loja", duration: 60, range: 50 } },
  owner: { kind: "org", group: "Silva", name: "Família Silva", since: now() - 8 * 86400 }, vault: 6725,
}

export const mockAdmin: AdminPayload = {
  currency: "R$",
  settings: { maxShopsPerPlayer: 2, maxShopsPerOrg: 3, showBlips: true, logDays: 30 },
  models: [{ id: "convenience", label: "Conveniência" }, { id: "market", label: "Mercado" }, { id: "tools", label: "Ferramentas" }, { id: "weapons", label: "Armas" }],
  items: [{ id: "water", name: "Água mineral" }, { id: "sandwich", name: "Sanduíche natural" }, { id: "cola", name: "Refrigerante lata" }, { id: "cellphone", name: "Celular" }],
  alarms: [{ id: "loja", label: "Campainha de loja" }, { id: "seguranca", label: "Sirene de segurança" }, { id: "interior", label: "Alarme interno (FIB)" }],
  shops: [
    { id: 1, name: "Conveniência 24h", model: "convenience", active: true, locations: 2, where: "Praça Legion", ownerKind: "org", ownerName: "Família Silva", forSale: false, price: 120000, pos: true, mission: true, robbery: true, revenue: 11380, vault: 6725, products: 12 },
    { id: 2, name: "Mercado Central", model: "market", active: true, locations: 1, where: "Strawberry", ownerKind: "player", ownerName: "Bruno Teles", forSale: false, price: 150000, pos: true, mission: true, robbery: false, revenue: 9020, vault: 3100, products: 24 },
    { id: 3, name: "Ferragens Sandy", model: "tools", active: true, locations: 1, where: "Sandy Shores", ownerKind: "city", forSale: true, price: 85000, pos: false, mission: false, robbery: true, revenue: 2310, vault: 0, products: 11 },
    { id: 4, name: "Loja de armas", model: "weapons", active: false, locations: 2, where: "Downtown", ownerKind: "city", forSale: false, price: 0, pos: false, mission: false, robbery: false, groups: "Police", revenue: 21050, vault: 0, products: 9 },
  ],
}

export function mockCall<T>(event: string, data: unknown): Promise<T> {
  const d = (data || {}) as { name?: string }
  let result: unknown = { success: true }
  if (event === "call") {
    if (d.name === "manage:data") result = { success: true, data: mockManage }
    else if (d.name === "manage:finance") result = { success: true, vault: 6725, logs: [], sales: [] }
    else if (d.name === "admin:shop") result = { success: true, shop: mockAdminShop }
    else if (d.name === "admin:logs") result = { success: true, logs: [{ id: 1, shop: "Conveniência 24h", kind: "sale", author: "Marcos Lima", text: "Venda ST8K2P · R$ 106 (caixa: Ana Souza)", at: now() - 300 }] }
    else if (d.name === "admin:save" || d.name === "admin:create") result = { success: true, id: 1, shops: mockAdmin.shops }
    else if (d.name === "shop:checkout") result = { success: true, tx: "ST9ABC", total: 58, items: [], balance: { cash: 350, bank: 4762 } }
  }
  if (event === "mark") result = { success: true, pos: { x: 1, y: 2, z: 3, h: 90 } }
  return new Promise((resolve) => setTimeout(() => resolve(result as T), 200))
}

export function bootstrapMock(open: (screen: "shop" | "pos" | "manage" | "admin", data: unknown) => void, hud: () => void) {
  const view = new URLSearchParams(window.location.search).get("view") || "shop"
  if (view === "shop") open("shop", mockShop)
  if (view === "pos") open("pos", mockPos)
  if (view === "manage") open("manage", { shops: [{ id: 1, name: "Conveniência 24h", role: "Dono", owner: "Família Silva", model: "convenience" }] })
  if (view === "admin") open("admin", mockAdmin)
  if (view === "hud") hud()
}
