// The source index and its public validator accept the same school domains.
export function isSchoolSource(url) {
  const { protocol, hostname } = new URL(url)
  return ['http:', 'https:'].includes(protocol) && hostname.endsWith('.wust.edu.cn')
}
