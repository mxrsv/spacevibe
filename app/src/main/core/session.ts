// One core process: `winch rpc` started with an argv array (no shell), one NDJSON stream each way.
// Electron-free, so unit tests drive it in plain Node against the built core.
import { spawn, type ChildProcessWithoutNullStreams } from 'node:child_process'
import { LineFramer } from './framer'
import type { CoreFailure } from '../../shared/methods'

export const RESTARTED: CoreFailure = {
  code: -32000,
  status: 500,
  message: 'Winch restarted its engine while this was running, so it may or may not have happened. Check and try again.',
}

type Pending = {
  resolve: (value: unknown) => void
  reject: (failure: CoreFailure) => void
}

export class CoreSession {
  private readonly child: ChildProcessWithoutNullStreams
  private readonly framer = new LineFramer()
  private readonly pending = new Map<number, Pending>()
  private dead = false
  private stderrTail = ''

  constructor(
    binary: string,
    env: NodeJS.ProcessEnv,
    private readonly onNotification: (method: string, params: unknown) => void,
    private readonly onExit: (session: CoreSession) => void,
  ) {
    this.child = spawn(binary, ['rpc'], { env, stdio: ['pipe', 'pipe', 'pipe'] })
    this.child.stdout.on('data', (chunk: Buffer) => this.read(chunk))
    // stderr is the core's log; keep a short tail for diagnostics and never forward it to a screen (S-R3).
    this.child.stderr.on('data', (chunk: Buffer) => {
      this.stderrTail = (this.stderrTail + chunk.toString('utf8')).slice(-4096)
    })
    this.child.on('error', () => this.fail())
    this.child.on('exit', () => this.fail())
    this.child.stdin.on('error', () => this.fail())
  }

  get isDead(): boolean {
    return this.dead
  }

  get lastLog(): string {
    return this.stderrTail
  }

  // Registers the request and writes its line in one step, so a later cancel can never overtake it on the pipe.
  request(id: number, method: string, params: unknown): Promise<unknown> {
    if (this.dead) return Promise.reject(RESTARTED)
    return new Promise((resolve, reject) => {
      this.pending.set(id, { resolve, reject })
      this.write({ jsonrpc: '2.0', id, method, params: params ?? {} })
    })
  }

  cancel(id: number): void {
    if (!this.dead && this.pending.has(id)) this.write({ jsonrpc: '2.0', method: '$/cancelRequest', params: { id } })
  }

  // Closing stdin is the core's shutdown signal: it cancels reads and lets a write inside the lock finish.
  close(): void {
    if (!this.dead) this.child.stdin.end()
  }

  kill(): void {
    this.child.kill('SIGKILL')
  }

  private write(message: object): void {
    try {
      this.child.stdin.write(JSON.stringify(message) + '\n')
    } catch {
      this.fail()
    }
  }

  private read(chunk: Buffer): void {
    let lines: string[]
    try {
      lines = this.framer.push(chunk)
    } catch {
      this.kill()
      this.fail()
      return
    }
    for (const line of lines) {
      if (line.trim() === '') continue
      let message: { id?: unknown; method?: string; params?: unknown; result?: unknown; error?: { code: number; message: string; data?: { status?: number } } }
      try {
        message = JSON.parse(line)
      } catch {
        continue
      }
      if (message.id === undefined || message.id === null) {
        if (typeof message.method === 'string') this.onNotification(message.method, message.params)
        continue
      }
      const waiter = this.pending.get(message.id as number)
      if (!waiter) continue
      this.pending.delete(message.id as number)
      if (message.error) {
        waiter.reject({ code: message.error.code, status: message.error.data?.status, message: message.error.message })
      } else {
        waiter.resolve(message.result)
      }
    }
  }

  private fail(): void {
    if (this.dead) return
    this.dead = true
    for (const waiter of this.pending.values()) waiter.reject(RESTARTED)
    this.pending.clear()
    this.onExit(this)
  }
}
