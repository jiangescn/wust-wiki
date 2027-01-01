import type { LoginProvider, LoginView } from '../../shared/contracts/login.js'

export type { LoginProvider, LoginView } from '../../shared/contracts/login.js'

export function isLocalLoginRequest(input: { enabled: boolean; host: string; origin: string; address: string; devTransport?: boolean; lanHosts?: string[] }): boolean
export function createLoginStore(): {
  providers: { id: LoginProvider; title: string; scanner: string; description: string; boundary: string; officialUrl: string }[]
  start(owner: string, provider: LoginProvider): Promise<LoginView>
  poll(owner: string): Promise<LoginView>
  clear(owner: string): LoginView
  snapshot(owner: string): LoginView
  dispose(): void
}
