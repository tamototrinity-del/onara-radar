# onara-radar をローカル配信し、iPhone の Safari から開ける LAN のアドレスを表示する（2026-11-22 作り直し。旧PCの版は未 commit で失われた）。
# 用途は試聴（鳴き声・単音・一斉再生）の確認だけ。HTTP なのでマイクは使えない（録音の確認は TestFlight）。
#   .\start.ps1                 … Web 版そのまま（data-brand は index.html のまま）
#   .\start.ps1 -Brand pofu     … 配信時だけ pofu 看板に差し替え（アプリと同じ声で試聴）
#   .\start.ps1 -Port 8081
# 初回は Windows のファイアウォールが node.js の許可を聞いてくる（プライベート ネットワークで許可）。
param([int]$Port = 8080, [ValidateSet('', 'pofu', 'onara')][string]$Brand = '')
$ErrorActionPreference = 'Stop'
if (-not (Get-Command node -ErrorAction SilentlyContinue)) { Write-Error 'node が見つかりません'; exit 1 }

$ips = @(Get-NetIPAddress -AddressFamily IPv4 |
  Where-Object { $_.IPAddress -notmatch '^(127\.|169\.254\.)' -and $_.AddressState -eq 'Preferred' -and
                 $_.InterfaceAlias -notmatch 'vEthernet|Loopback|WSL|VirtualBox|VMware' } |
  Select-Object -ExpandProperty IPAddress)
Write-Host ''
Write-Host 'iPhone（同じ Wi-Fi）の Safari で開く：' -ForegroundColor Cyan
foreach ($ip in $ips) { Write-Host "  http://${ip}:$Port/" -ForegroundColor Green }
if ($ips.Count -eq 0) { Write-Host '  （LAN の IPv4 が見つかりません。Wi-Fi／有線の接続を確認）' -ForegroundColor Yellow }
Write-Host "  （この PC では http://localhost:$Port/）"
if ($Brand) { Write-Host "  看板: $Brand（配信時だけ差し替え）" }
Write-Host 'HTTP なのでマイク（録音）は使えません。試聴の確認用です。止めるときは Ctrl+C' -ForegroundColor DarkGray
Write-Host ''

# 配信本体（node、依存なし）。標準入力から渡すので ASCII のみで書く
$js = @'
const http = require('http'), fs = require('fs'), path = require('path');
const root = path.resolve(process.argv[2]), port = +process.argv[3], brand = process.argv[4] || '';
const MIME = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.json': 'application/json',
  '.png': 'image/png', '.jpg': 'image/jpeg', '.svg': 'image/svg+xml', '.css': 'text/css', '.woff2': 'font/woff2' };
http.createServer((req, res) => {
  let rel;
  try { rel = decodeURIComponent(req.url.split('?')[0]); } catch (e) { res.writeHead(400); res.end(); return; }
  if (rel.endsWith('/')) rel += 'index.html';
  const file = path.join(root, path.normalize(rel));
  if (!file.startsWith(root + path.sep) || !fs.existsSync(file) || fs.statSync(file).isDirectory()) { res.writeHead(404); res.end(); return; }
  let body = fs.readFileSync(file);
  if (brand && path.basename(file) === 'index.html') body = body.toString('utf8').replace(/(<html[^>]*?\sdata-brand=")[^"]*"/, '$1' + brand + '"');
  res.writeHead(200, { 'Content-Type': MIME[path.extname(file)] || 'application/octet-stream', 'Cache-Control': 'no-store' });
  res.end(req.method === 'HEAD' ? undefined : body);
  console.log(new Date().toTimeString().slice(0, 8), req.method, req.url);
}).listen(port, '0.0.0.0', () => console.log('listening on 0.0.0.0:' + port + ' root=' + root));
'@
$js | node - $PSScriptRoot $Port $Brand
