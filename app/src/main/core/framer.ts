// Splits the core's stdout into NDJSON lines. Each new chunk is scanned once for a newline (searching the whole
// buffer again per chunk is quadratic on a 20 MiB line). A line past the response cap plus slack for the envelope
// fails the session (core-protocol.md, "Swift client" rules carried over).
export const MAX_LINE_BYTES = 64 * 1024 * 1024 + 1024 * 1024

export class LineTooLong extends Error {
  constructor() {
    super('The core sent a line past the size cap.')
  }
}

export class LineFramer {
  private parts: Buffer[] = []
  private size = 0

  constructor(private readonly maxBytes = MAX_LINE_BYTES) {}

  // Returns every complete line in this chunk, without the newline. Throws LineTooLong once the pending line
  // passes the cap.
  push(chunk: Buffer): string[] {
    const lines: string[] = []
    let start = 0
    for (;;) {
      const nl = chunk.indexOf(0x0a, start)
      if (nl === -1) break
      const piece = chunk.subarray(start, nl)
      this.check(piece.length)
      this.parts.push(piece)
      lines.push(Buffer.concat(this.parts).toString('utf8'))
      this.parts = []
      this.size = 0
      start = nl + 1
    }
    if (start < chunk.length) {
      const rest = chunk.subarray(start)
      this.check(rest.length)
      this.parts.push(rest)
      this.size += rest.length
    }
    return lines
  }

  private check(adding: number): void {
    if (this.size + adding > this.maxBytes) {
      this.parts = []
      this.size = 0
      throw new LineTooLong()
    }
  }
}
