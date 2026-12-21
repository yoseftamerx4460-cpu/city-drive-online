// Tiny HTTP + WebSocket front for the relay.
// Render health-checks the service over HTTP; Godot's WebSocket server answers a
// plain GET with nothing at all, so this answers 200 and pipes the upgrade
// through to Godot on the next port. /stats reports the relay's own counters.
const http = require('http');
const net = require('net');
const fs = require('fs');

const PORT = parseInt(process.env.PORT || '27015', 10);
const UP = PORT + 1;
const STATS = '/tmp/netstats.json';

const server = http.createServer((req, res) => {
  if (req.url && req.url.startsWith('/stats')) {
    fs.readFile(STATS, 'utf8', (err, data) => {
      if (err) {
        res.writeHead(200, { 'content-type': 'application/json' });
        res.end('{"error":"no stats yet"}');
        return;
      }
      res.writeHead(200, { 'content-type': 'application/json' });
      res.end(data);
    });
    return;
  }
  if (req.url === '/' || req.url === '/health') {
    // The platform check: is this web process answering? It must never depend on
    // the relay being awake, or a booting instance fails its own health check and
    // the host restarts it in a loop. The relay's state is reported, not enforced.
    const probe = net.connect(UP, '127.0.0.1');
    probe.once('connect', () => {
      probe.destroy();
      fs.stat(STATS, (err, st) => {
        const fresh = !err && (Date.now() - st.mtimeMs < 15000);
        res.writeHead(200, { 'content-type': 'application/json' });
        res.end(JSON.stringify({ ok: true, service: 'up', relay: 'listening', stats_fresh: fresh }) + '\n');
      });
    });
    probe.once('error', () => {
      probe.destroy();
      res.writeHead(200, { 'content-type': 'application/json' });
      res.end(JSON.stringify({ ok: true, service: 'up', relay: 'starting' }) + '\n');
    });
    return;
  }
  if (req.url === '/health/relay') {
    // The deep check we read ourselves: the relay must be listening and writing
    // fresh counters. This is the one that answers 503.
    const probe = net.connect(UP, '127.0.0.1');
    probe.once('connect', () => {
      probe.destroy();
      fs.stat(STATS, (err, st) => {
        const fresh = !err && (Date.now() - st.mtimeMs < 15000);
        res.writeHead(fresh ? 200 : 503, { 'content-type': 'application/json' });
        res.end(JSON.stringify({ ok: fresh, relay: 'listening', stats_fresh: fresh }) + '\n');
      });
    });
    probe.once('error', () => {
      probe.destroy();
      res.writeHead(503, { 'content-type': 'application/json' });
      res.end(JSON.stringify({ ok: false, relay: 'not listening' }) + '\n');
    });
    return;
  }
  res.writeHead(200, { 'content-type': 'text/plain' });
  res.end('citydrive relay ok\n');
});

function pipeToRelay(req, sock, head) {
  const up = net.connect(UP, '127.0.0.1', () => {
    let raw = req.method + ' ' + req.url + ' HTTP/1.1\r\n';
    for (let i = 0; i < req.rawHeaders.length; i += 2) {
      raw += req.rawHeaders[i] + ': ' + req.rawHeaders[i + 1] + '\r\n';
    }
    raw += '\r\n';
    up.write(raw);
    if (head && head.length) up.write(head);
    sock.pipe(up);
    up.pipe(sock);
  });
  up.on('error', () => sock.destroy());
  sock.on('error', () => up.destroy());
}

server.on('upgrade', (req, sock, head) => {
  // Only accept the WebSocket once the relay is actually listening. Otherwise
  // answer 503 so the client reads it as "not ready yet" and retries, instead of
  // a half-open socket that looks like a network failure.
  const probe = net.connect(UP, '127.0.0.1');
  probe.once('connect', () => {
    probe.destroy();
    pipeToRelay(req, sock, head);
  });
  probe.once('error', () => {
    probe.destroy();
    console.log('relay not listening, refusing upgrade with 503');
    sock.end('HTTP/1.1 503 Service Unavailable\r\nRetry-After: 5\r\nConnection: close\r\nContent-Length: 0\r\n\r\n');
  });
});

server.listen(PORT, () => console.log('front on ' + PORT + ', relay on ' + UP));
