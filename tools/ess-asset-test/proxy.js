// Local test server for ess-asset-test.html.
//
// Business Central on-prem sends no CORS headers, so a page opened in the
// browser cannot call its API directly. This serves the test page and passes
// every /bc/... request on to Business Central with the same method, headers
// (including Authorization) and body.
//
//   node proxy.js http://<bc-server>:7048/<instance>
//   then open http://localhost:8787
//
// Example: node proxy.js http://<bc-server>:7048/ERP
// No packages needed. For testing only - do not leave it running on a shared machine.

const http = require('http');
const fs = require('fs');
const path = require('path');

const target = (process.argv[2] || process.env.BC_URL || '').replace(/\/+$/, '');
const port = Number(process.env.PORT || 8787);

if (!target) {
  console.error('Usage: node proxy.js http://<bc-server>:7048/<instance>');
  process.exit(1);
}

const page = path.join(__dirname, 'ess-asset-test.html');

http.createServer((req, res) => {
  if (req.url === '/' || req.url === '/index.html') {
    res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
    fs.createReadStream(page).pipe(res);
    return;
  }

  if (!req.url.startsWith('/bc/')) {
    res.writeHead(404).end('Not found');
    return;
  }

  const url = new URL(target + req.url.slice(3));
  const headers = { ...req.headers, host: url.host };
  delete headers.origin;
  delete headers.referer;

  const upstream = http.request(url, { method: req.method, headers }, (bcRes) => {
    res.writeHead(bcRes.statusCode, bcRes.headers);
    bcRes.pipe(res);
  });
  upstream.on('error', (err) => {
    res.writeHead(502, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify({ error: { code: 'ProxyError', message: `Could not reach ${target}: ${err.message}` } }));
  });
  req.pipe(upstream);
  console.log(`${req.method} ${url.pathname}${url.search}`);
}).listen(port, () => {
  console.log(`Forwarding /bc/* to ${target}`);
  console.log(`Open http://localhost:${port}`);
});
