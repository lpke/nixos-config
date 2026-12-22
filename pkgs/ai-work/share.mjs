// A deliberately PC-only bridge. Never bind a wildcard. The app stays on loopback.
// systemd owns this process, its private socket directory and the foreground Serve child.
import { createServer, request } from 'node:http';
import { execFileSync, spawn } from 'node:child_process';
import { networkInterfaces } from 'node:os';
import { writeFileSync } from 'node:fs';
import { once } from 'node:events';
import { setTimeout as delay } from 'node:timers/promises';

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
      req.headers['x-ai-work-access'] !== undefined ||
      !['GET', 'POST'].includes(req.method) ||
      !/^\/(?!\/)/.test(req.url) ||
      ((req.headers.origin !== undefined || req.method === 'POST') && req.headers.origin !== origin)
    ) {
      res.writeHead(403).end();
      return;
    }
    // The remote listener has already verified the tailnet login and host.
    // Carry that identity across all app requests, including new API routes.
    const site = req.headers['sec-fetch-site'];
    const owner = mode === 'remote' && (!site || site === 'same-origin');
    const headers = { host: local, 'x-ai-work-access': owner ? 'owner' : 'lan' };
    if (req.headers.origin) headers.origin = 'http://' + local;
    for (const name of ['content-type', 'x-workspace', 'sec-fetch-dest', 'range', 'accept-encoding', 'if-none-match'])
      if (req.headers[name]) headers[name] = req.headers[name];
    // Media elements fetch a granted file separately, without the Skills POST header.
    const skills = req.method === 'POST' && req.url === '/api/skills';
    const file = req.method === 'GET' && /^\/api\/file\/[\w-]+(?:\?|$)/.test(req.url);
    if (skills || file) {
      if (!owner || (skills && req.headers['x-ai-work-skills'] !== '1')) {
        res.writeHead(403).end();
        return;
      }
      if (skills) headers['x-ai-work-skills'] = '1';
    }
    // The document viewer checks the browser's own site classification before running scripts.
    if (mode === 'remote' && req.method === 'GET' && headers['sec-fetch-dest'] === 'iframe' && site)
      headers['sec-fetch-site'] = site;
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
  const user = status.User?.[status.Self?.UserID]?.LoginName;
  const name = status.Self?.DNSName?.replace(/\.$/, '');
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
  // Wi-Fi and Ethernet come up independently, often well after the user manager.
  const networks = [
    ['eno2', '192.168.20.'],
    ['wlan0', '192.168.18.'],
  ];
  const listeners = new Map();
  for (;;) {
    const interfaces = networkInterfaces();
    for (const [nic, prefix] of networks) {
      const ip = interfaces[nic]?.find(
        (a) => a.address.startsWith(prefix) && a.cidr?.endsWith('/24'),
      )?.address;
      const previous = listeners.get(nic);
      if (previous?.ip === ip) continue;
      if (previous) {
        previous.server.close();
        previous.server.closeAllConnections();
        listeners.delete(nic);
      }
      if (ip) {
        const host = ip + ':' + port;
        const server = bridge(
          'http://' + host,
          (req) => req.headers.host === host && req.socket.remoteAddress.startsWith(prefix),
        );
        server.listen(port, ip);
        await once(server, 'listening');
        listeners.set(nic, { ip, server, url: 'http://' + host });
      }
      writeFileSync(runtime + '/url', [...listeners.values()].map((l) => l.url).join('\n'));
    }
    await delay(10000);
  }
} else throw Error('Expected lan or remote');
