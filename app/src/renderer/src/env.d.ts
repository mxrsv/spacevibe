import type { WinchBridge } from '@shared/methods'

declare global {
  interface Window {
    winch: WinchBridge
  }
}
