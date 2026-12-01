import { ApiError, createClient } from '../../vendor/eat-in-wust/client.mjs'

export function createFoodClient(baseUrl: string, options: { fetchImpl?: typeof fetch; timeoutMs?: number; retryDelayMs?: number } = {}) {
  const lifetime = new AbortController()
  const transport = options.fetchImpl ?? globalThis.fetch
  const stopped = () => new DOMException('页面已关闭', 'AbortError')

  async function get<T>(path: string, query?: Record<string, string | number | undefined>): Promise<T> {
    for (let attempt = 0; ; attempt++) {
      if (lifetime.signal.aborted) throw stopped()
      const request = new AbortController()
      const abort = () => request.abort()
      lifetime.signal.addEventListener('abort', abort, { once: true })
      let timeoutSignal: AbortSignal | null | undefined
      const client = createClient({
        baseUrl,
        timeoutMs: options.timeoutMs ?? 15000,
        fetchImpl: (input, init) => {
          timeoutSignal = init?.signal
          timeoutSignal?.addEventListener('abort', abort, { once: true })
          if (timeoutSignal?.aborted || lifetime.signal.aborted) abort()
          return transport(input, { ...init, signal: request.signal })
        },
      })
      try {
        return await client.get<T>(path, query)
      } catch (error) {
        if (lifetime.signal.aborted) throw stopped()
        const transient = request.signal.aborted || (error instanceof ApiError
          && ((error.status === 0 && error.code === 'NETWORK_ERROR') || [502, 503, 504].includes(error.status)))
        if (attempt > 0 || !transient) throw error
      } finally {
        lifetime.signal.removeEventListener('abort', abort)
        timeoutSignal?.removeEventListener('abort', abort)
      }
      await new Promise<void>((resolve, reject) => {
        const cancel = () => { clearTimeout(timer); reject(stopped()) }
        const timer = setTimeout(() => { lifetime.signal.removeEventListener('abort', cancel); resolve() }, options.retryDelayMs ?? 700)
        lifetime.signal.addEventListener('abort', cancel, { once: true })
        if (lifetime.signal.aborted) cancel()
      })
    }
  }
  return { get, dispose: () => lifetime.abort() }
}
