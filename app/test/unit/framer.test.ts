import { describe, expect, it } from 'vitest'
import { LineFramer, LineTooLong } from '../../src/main/core/framer'

describe('LineFramer', () => {
  it('joins a line split across chunks and returns several lines from one chunk', () => {
    const f = new LineFramer()
    expect(f.push(Buffer.from('{"a":'))).toEqual([])
    expect(f.push(Buffer.from('1}\n{"b":2}\n{"c"'))).toEqual(['{"a":1}', '{"b":2}'])
    expect(f.push(Buffer.from(':3}\n'))).toEqual(['{"c":3}'])
  })

  it('keeps a multi-byte character split between chunks intact', () => {
    const f = new LineFramer()
    const bytes = Buffer.from('"é"\n')
    expect(f.push(bytes.subarray(0, 2))).toEqual([])
    expect(f.push(bytes.subarray(2))).toEqual(['"é"'])
  })

  it('throws once a pending line passes the cap', () => {
    const f = new LineFramer(8)
    expect(f.push(Buffer.from('12345'))).toEqual([])
    expect(() => f.push(Buffer.from('6789'))).toThrow(LineTooLong)
  })
})
