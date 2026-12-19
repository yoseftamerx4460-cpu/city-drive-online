// Tiny HTTP + WebSocket front for the relay.
// Render health-checks the service over HTTP; Godot's WebSocket server answers a
// plain GET with nothing at all, so this answers 200 and pipes the upgrade
// through to Godot on the next port.
const http = require('http');
const net = require('net');

const PORT = parseInt(process.env.PORT || '27015', 10);
const UP = PORT + 1;

const server = http.createServer((req, res) => {
  res.writeHead(200, { 'content-type': 'text/plain' });
  res.end('citydrive relay ok\n');
});

server.on('upgrade', (req, sock, head) => {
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
});

server.listen(PORT, () => console.log('front on ' + PORT + ', relay on ' + UP));
