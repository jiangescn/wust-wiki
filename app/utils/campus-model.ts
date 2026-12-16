function parsePart(value: unknown, manifestUrl: string) {
  if (!value || typeof value !== 'object'
    || !('path' in value) || typeof value.path !== 'string' || !value.path
    || !('bytes' in value) || typeof value.bytes !== 'number'
    || !Number.isSafeInteger(value.bytes) || value.bytes <= 0) {
    throw new Error('模型分块清单无效')
  }
  return { url: new URL(value.path, manifestUrl).href, bytes: value.bytes }
}

export function parseCampusManifest(value: unknown, manifestUrl: string) {
  if (!value || typeof value !== 'object'
    || !('version' in value) || typeof value.version !== 'string' || !value.version
    || !('parts' in value) || !Array.isArray(value.parts) || !value.parts.length) {
    throw new Error('模型版本清单无效')
  }
  const parts = value.parts.map((entry: unknown) => parsePart(entry, manifestUrl))
  let overview
  if ('overview' in value) {
    try {
      overview = parsePart(value.overview, manifestUrl)
    } catch {
      // The overview is optional. A broken preview must not block the full model.
    }
  }
  return { version: value.version, parts, overview }
}

export async function fetchCampusResource(url: string, signal: AbortSignal, timeoutMs = 90000) {
  const timeout = AbortSignal.timeout(timeoutMs)
  const response = await fetch(url, { signal: AbortSignal.any([signal, timeout]) })
  if (!response.ok) throw new Error(`模型请求失败 HTTP ${response.status}`)
  return response.arrayBuffer()
}
