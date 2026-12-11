import { useEffect, useRef } from "react"
import { mockCall } from "./mock"

// invokeNative só existe dentro do FiveM; no navegador comum ele é undefined
export const isBrowser = (): boolean => !(window as Window & { invokeNative?: unknown }).invokeNative

const resourceName = () => (window as Window & { GetParentResourceName?: () => string }).GetParentResourceName?.() ?? "alfa_advanced_store"

export type Result<T = object> = ({ success: true } & T) | { success: false; message?: string; [key: string]: unknown }

// NUI callback do client (close, call, mark, paymentDone)
export async function nui<T = unknown>(event: string, data: unknown = {}): Promise<T> {
  if (isBrowser()) return mockCall<T>(event, data)
  const response = await fetch(`https://${resourceName()}/${event}`, {
    method: "POST",
    headers: { "Content-Type": "application/json; charset=UTF-8" },
    body: JSON.stringify(data),
  })
  return response.json()
}

// ação no servidor (ele confere permissão e distância)
export function call<T = object>(name: string, data: unknown = {}): Promise<Result<T>> {
  return nui<Result<T>>("call", { name, data }).then((r) => (r && typeof r === "object" ? r : ({ success: false } as Result<T>)))
}

// no Lua uma tabela vazia vira {} no JSON: garante lista
export const asList = <T>(value: unknown): T[] => (Array.isArray(value) ? (value as T[]) : [])

type NuiMessage<T> = { Action?: string; Payload?: T }

export const useNuiEvent = <T = unknown>(action: string, handler: (payload: T) => void) => {
  const handlerRef = useRef(handler)
  useEffect(() => {
    handlerRef.current = handler
  }, [handler])
  useEffect(() => {
    const onMessage = (event: MessageEvent<NuiMessage<T>>) => {
      if (typeof event?.data !== "object" || event.data === null) return
      if (event.data.Action !== "alfa/store:" + action) return
      handlerRef.current(event.data.Payload as T)
    }
    window.addEventListener("message", onMessage)
    return () => window.removeEventListener("message", onMessage)
  }, [action])
}
