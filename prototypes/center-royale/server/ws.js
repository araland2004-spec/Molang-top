// 아주 작은 WebSocket 서버 구현 (의존성 없음, Node 18+)
// - 텍스트 프레임만 다룸 (게임 메시지는 JSON 문자열)
// - 조각난(fragmented) 프레임은 쓰지 않는다고 가정 (브라우저는 짧은 메시지를 한 프레임으로 보냄)
'use strict';
const crypto = require('crypto');
const GUID = '258EAFA5-E914-47DA-95CA-C5AB0DC85B11';
const MAX_PAYLOAD = 64 * 1024;
const MAX_QUEUE = 1024 * 1024; // 못 보내고 쌓인 게 1MB 넘으면(약 20~30초치) 끊음 — 느린 연결 하나가 서버 메모리를 계속 먹지 않게. 클라는 다시 연결함

function encode(op, payload) {
  const len = payload.length;
  let head;
  if (len < 126) { head = Buffer.alloc(2); head[1] = len; }
  else if (len < 65536) { head = Buffer.alloc(4); head[1] = 126; head.writeUInt16BE(len, 2); }
  else { head = Buffer.alloc(10); head[1] = 127; head.writeBigUInt64BE(BigInt(len), 2); }
  head[0] = 0x80 | op;
  return Buffer.concat([head, payload]);
}

class Conn {
  constructor(socket) {
    this.socket = socket; this.buf = Buffer.alloc(0); this.open = true; this.seen = Date.now();
    this.onmessage = null; this.onclose = null;
    socket.setNoDelay(true);
    socket.on('data', d => this._data(d));
    socket.on('close', () => this._closed());
    socket.on('error', () => this._closed());
  }
  send(str) { this.sendFrame(encode(1, Buffer.from(str))); }
  // 이미 만들어 둔 프레임 보내기 (방 전체에 같은 내용을 보낼 때 한 번만 만들게)
  sendFrame(f) {
    if (!this.open) return;
    if (this.socket.writableLength > MAX_QUEUE) { this._closed(); return; }
    try { this.socket.write(f); } catch (e) { this._closed(); }
  }
  get queued() { return this.socket.writableLength; }
  ping() { if (!this.open) return; try { this.socket.write(encode(9, Buffer.alloc(0))); } catch (e) { this._closed(); } } // 브라우저가 알아서 pong 을 돌려줌 → seen 갱신
  close() { if (!this.open) return; try { this.socket.write(encode(8, Buffer.alloc(0))); this.socket.end(); } catch (e) { /* 무시 */ } this._closed(); }
  _closed() { if (!this.open) return; this.open = false; try { this.socket.destroy(); } catch (e) { /* 무시 */ } if (this.onclose) this.onclose(); }
  _data(d) {
    this.seen = Date.now();
    this.buf = Buffer.concat([this.buf, d]);
    for (;;) {
      const b = this.buf; if (b.length < 2) return;
      const op = b[0] & 0x0f, masked = (b[1] & 0x80) !== 0; let len = b[1] & 0x7f, off = 2;
      if (len === 126) { if (b.length < 4) return; len = b.readUInt16BE(2); off = 4; }
      else if (len === 127) { if (b.length < 10) return; len = Number(b.readBigUInt64BE(2)); off = 10; }
      if (len > MAX_PAYLOAD) { this.close(); return; }
      const need = off + (masked ? 4 : 0) + len; if (b.length < need) return;
      let payload = b.subarray(off + (masked ? 4 : 0), need);
      if (masked) { const m = b.subarray(off, off + 4); payload = Buffer.from(payload); for (let i = 0; i < payload.length; i++) payload[i] ^= m[i & 3]; }
      this.buf = b.subarray(need);
      if (op === 1 && this.onmessage) this.onmessage(payload.toString('utf8'));
      else if (op === 8) { this.close(); return; }
      else if (op === 9) { try { this.socket.write(encode(10, payload)); } catch (e) { /* 무시 */ } }
    }
  }
}

// http.Server 의 'upgrade' 이벤트에 붙여 씀
function accept(req, socket) {
  const key = req.headers['sec-websocket-key'];
  if (!key || (req.headers.upgrade || '').toLowerCase() !== 'websocket') { socket.destroy(); return null; }
  const acc = crypto.createHash('sha1').update(key + GUID).digest('base64');
  socket.write('HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: ' + acc + '\r\n\r\n');
  return new Conn(socket);
}
const textFrame = str => encode(1, Buffer.from(str));
module.exports = { accept, textFrame };
