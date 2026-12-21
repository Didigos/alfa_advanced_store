export type Payments = { cash: boolean; bank: boolean; card: boolean }
export type Method = "cash" | "bank" | "card"
export type Point = { x: number; y: number; z: number; h?: number }

export type ShopProduct = {
  item: string; label: string; image?: string; fallback?: string; weight: number; dept: string
  price: number; oldPrice?: number; promo?: number; stock: number; sell: number
}

export type ShopView = {
  id: number; location: number; register?: number | null; name: string; model: string; ownerName?: string
  departments: { id: string; name: string }[]; products: ShopProduct[]; payments: Payments
  cashier?: { name: string } | null; queue: number; selfCheckout: boolean
  purchase?: { price: number; orgs: { group: string; label: string }[] } | null
  role?: string | null; buysItems: boolean
  lastPurchase: { item: string; label: string; amount: number }[]
  balance: { cash: number; bank: number }
}

export type CartLine = { item: string; label: string; amount: number; price: number; total: number }

export type QueueEntry = { source: number; name: string; id: string; lines: CartLine[]; total: number; at: number; method: Method }

export type PosView = {
  shopId: number; location: number; shopName: string; name: string; role: string; maxDiscount: number
  payments: Payments; commission: number; commissionMode?: "cashier" | "team"; city: boolean; register?: number
  stats: { sales: number; total: number; commission: number }
  queue: QueueEntry[]
}

export type PaymentRequest = { shopName: string; cashier: string; lines: CartLine[]; subtotal: number; discount: number; total: number; method: Method }

export type Perms = { sell: boolean; restock: boolean; order: boolean; delivery: boolean; prices: boolean; staff: boolean; withdraw: boolean }
export type Role = { id: string; label: string; perms: Perms; discount: number }

export type ManageProduct = {
  item: string; label: string; image?: string; fallback?: string; dept: string; stock: number; max: number; cost: number
  price: number; basePrice: number; min: number; maxPrice: number; sold: number
  promo?: { percent: number; until: number } | null
}

export type Order = { id: string; units: number; crates: number; mode: "auto" | "mission"; status: "transit" | "waiting" | "delivering"; eta?: number; cost: number; by: string; driver?: string; at: number; lines: { item: string; label: string; amount: number }[] }

export type Employee = { id: string; name: string; role: string; commission: number; earned: number; status: "register" | "delivery" | "online" | "offline" }

export type ManageData = {
  shop: {
    id: number; name: string; model: string; open: boolean; ownerName: string; ownerKind: "player" | "org"; since: number
    vault: number; tax: number; commissionMax: number; lostAfterDays: number; emptySince?: number; refund: number
    selfCheckout: boolean; queueLimit: number
    commission: { mode: "cashier" | "team"; percent: number; radius: number; online: number }
    restock: { auto: boolean; autoMinutes: number; freight: number; mission: boolean; perCrate: number; itemsPerCrate: number }
  }
  me: { id: string; role: string; label: string; perms: Perms; discount: number }
  stats: { today: number; yesterday: number; week: number; profit: number; perDay: { day: string; at: number; total: number }[] }
  products: ManageProduct[]; low: { item: string; label: string; stock: number }[]; top: { item: string; label: string; amount: number }[]
  recent: { tx: string; name: string; cashier?: string; method: Method; total: number; at: number }[]
  employees: Employee[]; roles: Role[]; cashiers: string[]; orders: Order[]
}

export type ShopSummary = {
  id: number; name: string; model: string; active: boolean; locations: number; where?: string
  ownerKind: "city" | "player" | "org"; ownerName?: string; forSale: boolean; price: number
  pos: boolean; mission: boolean; robbery: boolean; groups?: string; revenue: number; vault: number; products: number
}

export type Location = { id: number; label: string; npc?: Point; registers?: Point[]; safe?: Point; dock?: Point; npcModel?: string }
export type AdminProduct = { item: string; dept: string; price: number; basePrice?: number; cost: number; max: number; stock?: number; sell: number; groups?: string; image?: string }

export type AdminShop = {
  id?: number; name: string; model: string; active: boolean
  hours: { open: number; close: number }; blip: { show: boolean; sprite: number; color: number }
  payments: Payments; groups?: string
  locations: Location[]; departments: { id: string; name: string }[]; products: AdminProduct[]
  purchasable: { enabled: boolean; price: number; tax: number; priceMin: number; priceMax: number; commissionMax: number; lostAfterDays: number; inactiveDays: number; orgAllowed: boolean; cityFallback: boolean; refund: number; teamRadius: number }
  pos: { enabled: boolean; selfCheckout: boolean; queueLimit: number }
  restock: { auto: boolean; autoMinutes: number; freight: number; mission: boolean; perCrate: number; itemsPerCrate: number; cityRestock: boolean }
  robbery: { enabled: boolean; minPolice: number; cooldown: number; registerTime: number; safeTime: number; register: [number, number]; safe: [number, number]; alert: boolean; takeVault: boolean; alarm?: { enabled: boolean; sound: string; duration: number; range: number } }
  owner?: { kind: "city" | "player" | "org"; id?: string; group?: string; name?: string; since?: number }
  vault?: number
  employees?: { id: string; name: string; role: string }[]
}

export type CatalogItem = { id: string; name: string; image?: string; fallback?: string; weight?: number }
export type Model = { id: string; label: string; icon?: string }
export type Settings = { maxShopsPerPlayer: number; maxShopsPerOrg: number; showBlips: boolean; logDays: number }
export type Alarm = { id: string; label: string }
export type AdminPayload = { shops: ShopSummary[]; models: Model[]; settings: Settings; items: CatalogItem[]; currency: string; alarms?: Alarm[] }
export type LogRow = { id: number; shop_id?: number; shop?: string; kind: string; passport?: string; author: string; text: string; at: number }

export type Brand = { name: string; logo?: { light?: string; dark?: string } }
export type UiPayload = { locale?: Record<string, string>; currency?: string; brand?: Brand }

export type Prompt = { key: string; text: string; sub?: string; key2?: string; text2?: string; danger?: boolean }
export type Mission = { order: string; shopName: string; crates: number; delivered: number; loaded?: number; capacity?: number; trip?: number; cancelKey?: string; pay: number; step: string; endsAt: number; now: number; receivedAt: number }
