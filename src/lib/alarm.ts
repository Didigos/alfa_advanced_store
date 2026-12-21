// Alarme com arquivo próprio (Config.Alarms com file): toca pela interface, o client manda o volume pela distância
const playing = new Map<string, HTMLAudioElement>()

export type AlarmMessage = { key: string; file?: string; volume?: number; stop?: boolean }

const source = (file: string) => (/^[a-z]+:\/\//i.test(file) ? file : `sounds/${file}`)

export function alarm(message: AlarmMessage) {
  const current = playing.get(message.key)
  if (message.stop) {
    if (current) {
      current.pause()
      current.src = ""
    }
    playing.delete(message.key)
    return
  }
  let audio = current
  if (!audio && message.file) {
    audio = new Audio(source(message.file))
    audio.loop = true
    audio.volume = 0
    playing.set(message.key, audio)
    audio.play().catch(() => playing.delete(message.key))
  }
  if (audio && typeof message.volume === "number") audio.volume = Math.max(0, Math.min(1, message.volume))
}
