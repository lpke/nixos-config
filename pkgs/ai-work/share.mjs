// A deliberately PC-only bridge. Never bind a wildcard. The app stays on loopback.
// systemd owns this process, its private socket directory and the foreground Serve child.
import { createServer, request } from 'node:http';
import { execFileSync, spawn } from 'node:child_process';
import { networkInterfaces } from 'node:os';
import { writeFileSync } from 'node:fs';
import { once } from 'node:events';

const mode = process.argv[2];
const runtime = process.env.RUNTIME_DIRECTORY;
const port = 7100;
const local = '127.0.0.1:' + port;
const tailscale = (...args) =>
  JSON.parse(execFileSync('tailscale', [...args, '--json'], { timeout: 5000 }));

function bridge(origin, allow) {
  return createServer((req, res) => {
    // Forward only app headers. Validate the actual browser origin before translating it.
    if (
      !allow(req) ||
      !['GET', 'POST'].includes(req.method) ||
      !/^\/(?!\/)/.test(req.url) ||
      ((req.headers.origin !== undefined || req.method === 'POST') && req.headers.origin !== origin)
    ) {
      res.writeHead(403).end();
      return;
    }
    const headers = { host: local };
    if (req.headers.origin) headers.origin = 'http://' + local;
    for (const name of ['content-type', 'x-workspace', 'sec-fetch-dest'])
      if (req.headers[name]) headers[name] = req.headers[name];
    const backend = request(
      { host: '127.0.0.1', port, path: req.url, method: req.method, headers, agent: false },
      (reply) => {
        res.writeHead(reply.statusCode, reply.headers);
        reply.on('error', () => res.destroy());
        reply.pipe(res);
      },
    );
    backend.on('error', () => (res.headersSent ? res.destroy() : res.writeHead(502).end()));
    res.once('close', () => backend.destroy());
    req.on('error', () => backend.destroy());
    req.pipe(backend);
  });
}

if (mode === 'remote') {
  const status = tailscale('status');
  const user = status.User?.[status.Self.UserID]?.LoginName;
  const name = status.Self.DNSName.replace(/\.$/, '');
  if (!name || !user || status.BackendState !== 'Running') throw Error('Connect to your tailnet first.');
  const host = name + ':' + port;
  const origin = 'https://' + host;
  const config = tailscale('serve', 'status');
  for (const tree of [config, ...Object.values(config.Foreground ?? {})])
    if (tree.TCP?.[port] || tree.AllowFunnel?.[host]) throw Error('Port ' + port + ' already configured.');
  const socket = runtime + '/app.sock';
  const server = bridge(
    origin,
    (req) => req.headers['x-forwarded-host'] === host && req.headers['tailscale-user-login'] === user,
  );
  server.listen(socket);
  await once(server, 'listening');
  const child = spawn('tailscale', ['serve', '--https=' + port, '--yes', 'unix:' + socket], {
    stdio: 'inherit',
  });
  child.on('exit', () => process.exit(1));
  writeFileSync(runtime + '/url', origin);
} else if (mode === 'lan') {
  // Only the PC's home networks, and only peers on the same subnet as the listener.
  const addresses = [];
  for (const [nic, prefix] of [
    ['eno2', '192.168.20.'],
    ['wlan0', '192.168.18.'],
  ]) {
    const ip = networkInterfaces()[nic]?.find(
      (a) => a.address.startsWith(prefix) && a.cidr.endsWith('/24'),
    )?.address;
    if (!ip) continue;
    const host = ip + ':' + port;
    const server = bridge(
      'http://' + host,
      (req) => req.headers.host === host && req.socket.remoteAddress.startsWith(prefix),
    );
    server.listen(port, ip);
    await once(server, 'listening');
    addresses.push('http://' + host);
  }
  if (!addresses.length) throw Error('No home network interface available.');
  writeFileSync(runtime + '/url', addresses.join('\n'));
} else throw Error('Expected lan or remote');
