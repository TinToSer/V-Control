// V-Control Master Server
// Web-based remote-command centre for Windows environments.
//
// Architecture:
//   • UDP receiver goroutine   – listens on :40301 for Probe responses
//   • UDP sender loop          – broadcasts encrypted commands to Probes
//   • vweb HTTP server         – serves the management UI on :14710
//
// AUTHORIZED USE ONLY — see README for legal disclaimer.

module main

import net
import vweb
import sync
import json
import time
import rand
import os

// ── constants ───────────────────────────────────────────────────────────────

const web_port     = 14710
const udp_recv     = ':40301'
const buf_size     = 65536
const history_max  = 500        // cap the in-memory history

// ── built-in command aliases ─────────────────────────────────────────────────

const cmd_map = {
	'hostname':     'hostname'
	'macaddress':   'getmac'
	'tasklist':     'tasklist'
	'netstat':      'netstat -an'
	'ipconfig':     'ipconfig /all'
	'systeminfo':   'systeminfo'
	'whoami':       'whoami'
	'uptime':       'net statistics workstation'
	'diskspace':    'wmic logicaldisk get size,freespace,caption'
	'users':        'net user'
	'services':     'sc query type= all state= running'
	'wpe-reboot':   'wpeutil reboot'
	'wpe-shutdown': 'wpeutil shutdown'
	'reboot':       'shutdown /r /f /t 0'
	'shutdown':     'shutdown /s /f /t 0'
}

// ── data types ───────────────────────────────────────────────────────────────

struct Response {
	timestamp string
	output    string
	command   string
}

struct HistoryEntry {
	timestamp string
	target    string
	command   string
}

struct SharedData {
mut:
	responses map[string]Response
	pending   string   // next command to broadcast
	target    string   // target IP / broadcast
	history   []HistoryEntry
}

struct App {
	vweb.Context
	data shared SharedData
}

struct CommandRequest {
	command string
	ips     string
}

// ── main ─────────────────────────────────────────────────────────────────────

fn main() {
	eprintln('[master] V-Control Master v0.3.0 starting')
	shared data := SharedData{
		responses: map[string]Response{}
	}
	go udp_receiver(shared data)
	start_web_server(shared data)
}

// ── UDP layer ─────────────────────────────────────────────────────────────────

fn udp_receiver(shared data SharedData) {
	mut conn := net.listen_udp(udp_recv) or {
		eprintln('[master] FATAL: cannot bind UDP ${udp_recv}: ${err}')
		return
	}
	conn.sock.set_option_bool(.broadcast, true) or {}
	defer { conn.close() or {} }

	// Response-reader goroutine
	go fn (shared data SharedData, mut conn net.UdpConn) {
		mut buf := []u8{len: buf_size}
		for {
			read, addr := conn.read(mut buf) or { continue }
			if read < 2 { continue }
			ip     := addr.str().split(':')[0]
			output := decrypt(buf[..read])
			rlock data { _ = data.pending } // ensure the lock is taken
			lock data {
				pending_cmd := data.pending
				data.responses[ip] = Response{
					timestamp: time.now().format_ss()
					output:    output
					command:   pending_cmd
				}
			}
			eprintln('[master] ← ${ip} (${output.len} bytes)')
		}
	}(shared data, mut conn)

	// Command-sender loop
	for {
		time.sleep(200 * time.millisecond)
		lock data {
			if data.pending == '' { continue }
			raw     := data.pending
			target  := data.target
			data.pending = ''

			resolved := net.resolve_addrs_fuzzy(target, .udp) or { continue }
			if resolved.len == 0 { continue }

			actual_cmd := if raw in cmd_map { cmd_map[raw] } else { raw }
			conn.write_to(resolved[0], encrypt(actual_cmd)) or {
				eprintln('[master] send error: ${err}')
				continue
			}
			eprintln('[master] → ${target} CMD: ${actual_cmd.limit(80)}')
		}
	}
}

// ── crypto (XOR + random key) ─────────────────────────────────────────────────

fn encrypt(data string) []u8 {
	key := u8(rand.intn(256) or { 42 })
	mut enc := []u8{len: data.len + 1}
	for i, b in data.bytes() {
		enc[i] = b ^ key
	}
	enc[data.len] = key
	return enc
}

fn decrypt(data []u8) string {
	if data.len < 2 { return '' }
	key := data[data.len - 1]
	mut dec := []u8{len: data.len - 1}
	for i in 0 .. data.len - 1 {
		dec[i] = data[i] ^ key
	}
	return dec.bytestr().trim_space()
}

// ── web server ────────────────────────────────────────────────────────────────

fn start_web_server(shared data SharedData) {
	eprintln('[master] Web UI → http://localhost:${web_port}')
	mut app := &App{ data: data }
	vweb.run(app, web_port)
}

// ─────────────────────────── HTTP routes ─────────────────────────────────────

@['/']
pub fn (mut app App) index() vweb.Result {
	return app.html(html_ui())
}

@['/send_command'; post]
pub fn (mut app App) send_command() vweb.Result {
	req := json.decode(CommandRequest, app.req.data) or {
		return app.json('{"error":"invalid JSON"}')
	}
	if req.command.trim_space().len == 0 || req.ips.trim_space().len == 0 {
		return app.json('{"error":"command and ips are required"}')
	}
	lock app.data {
		app.data.pending = req.command
		app.data.target  = req.ips
		entry := HistoryEntry{
			timestamp: time.now().format_ss()
			target:    req.ips
			command:   req.command
		}
		app.data.history << entry
		if app.data.history.len > history_max {
			app.data.history = app.data.history[app.data.history.len - history_max..]
		}
	}
	return app.json('{"status":"queued"}')
}

@['/responses']
pub fn (mut app App) responses() vweb.Result {
	rlock app.data {
		return app.json(app.data.responses)
	}
	return app.json('{}')
}

@['/history']
pub fn (mut app App) history() vweb.Result {
	rlock app.data {
		return app.json(app.data.history)
	}
	return app.json('[]')
}

@['/clear'; post]
pub fn (mut app App) clear() vweb.Result {
	lock app.data {
		app.data.responses = map[string]Response{}
	}
	return app.json('{"status":"cleared"}')
}

@['/commands']
pub fn (mut app App) commands() vweb.Result {
	keys := cmd_map.keys()
	return app.json(keys)
}

@['/health']
pub fn (mut app App) health() vweb.Result {
	host := os.hostname() or { 'unknown' }
	return app.json('{"status":"ok","host":"${host}","time":"${time.now().format_ss()}"}')
}

// ── embedded UI (single-file, no external dependencies) ──────────────────────

fn html_ui() string {
	return '<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>V-Control — Remote Management</title>
<style>
:root{--bg:#0f1117;--surface:#1a1d27;--surface2:#22263a;--border:#2e3350;--accent:#5b7cf6;--accent2:#7c3aed;--green:#22c55e;--red:#ef4444;--yellow:#f59e0b;--text:#e2e8f0;--muted:#64748b;--font:"Inter",system-ui,sans-serif}
*{box-sizing:border-box;margin:0;padding:0}
body{background:var(--bg);color:var(--text);font-family:var(--font);min-height:100vh;display:flex;flex-direction:column}
header{background:var(--surface);border-bottom:1px solid var(--border);padding:12px 24px;display:flex;align-items:center;gap:16px;position:sticky;top:0;z-index:100}
header h1{font-size:1.1rem;font-weight:700;background:linear-gradient(135deg,var(--accent),var(--accent2));-webkit-background-clip:text;-webkit-text-fill-color:transparent;letter-spacing:-.3px}
.badge{font-size:.65rem;background:var(--accent2);color:#fff;border-radius:9px;padding:2px 8px;font-weight:600}
.status-dot{width:8px;height:8px;border-radius:50%;background:var(--green);animation:pulse 2s infinite}
@keyframes pulse{0%,100%{opacity:1}50%{opacity:.4}}
main{flex:1;padding:20px 24px;max-width:1300px;width:100%;margin:0 auto;display:flex;flex-direction:column;gap:20px}
.card{background:var(--surface);border:1px solid var(--border);border-radius:12px;padding:20px}
.card-title{font-size:.75rem;font-weight:600;color:var(--muted);text-transform:uppercase;letter-spacing:.8px;margin-bottom:14px}
.control-row{display:flex;flex-wrap:wrap;gap:10px;align-items:center}
input,select{background:var(--surface2);border:1px solid var(--border);color:var(--text);border-radius:8px;padding:9px 14px;font-size:.9rem;outline:none;transition:border .2s}
input:focus,select:focus{border-color:var(--accent)}
input.ip{width:220px} input.custom{flex:1;min-width:200px}
select{cursor:pointer}
select option{background:var(--surface2)}
button{cursor:pointer;border:none;border-radius:8px;padding:9px 18px;font-size:.88rem;font-weight:600;transition:all .15s}
.btn-primary{background:var(--accent);color:#fff} .btn-primary:hover{filter:brightness(1.15)}
.btn-danger{background:var(--red);color:#fff} .btn-danger:hover{filter:brightness(1.15)}
.btn-ghost{background:transparent;border:1px solid var(--border);color:var(--muted)} .btn-ghost:hover{border-color:var(--accent);color:var(--text)}
.agents-table{width:100%;border-collapse:collapse;font-size:.87rem}
.agents-table th{color:var(--muted);font-size:.72rem;text-transform:uppercase;letter-spacing:.6px;padding:8px 12px;text-align:left;border-bottom:1px solid var(--border)}
.agents-table td{padding:10px 12px;border-bottom:1px solid var(--border);vertical-align:middle}
.agents-table tr:last-child td{border-bottom:none}
.agents-table tr:hover td{background:var(--surface2)}
.ip-pill{font-family:monospace;background:var(--surface2);border:1px solid var(--border);border-radius:6px;padding:3px 10px;font-size:.82rem;color:var(--accent)}
.ts{color:var(--muted);font-size:.8rem;font-family:monospace}
.btn-view{background:var(--surface2);border:1px solid var(--border);color:var(--text);border-radius:6px;padding:5px 14px;font-size:.78rem;cursor:pointer}
.btn-view:hover{border-color:var(--accent);color:var(--accent)}
.btn-vnc{background:var(--surface2);border:1px solid var(--accent2);color:var(--accent2);border-radius:6px;padding:5px 14px;font-size:.78rem;cursor:pointer}
.btn-vnc:hover{background:var(--accent2);color:#fff}
.empty{text-align:center;padding:40px;color:var(--muted);font-size:.9rem}
.history-list{max-height:200px;overflow-y:auto;display:flex;flex-direction:column;gap:4px}
.h-entry{display:flex;gap:12px;font-size:.8rem;padding:5px 8px;border-radius:6px;background:var(--surface2)}
.h-ts{color:var(--muted);font-family:monospace;white-space:nowrap}
.h-ip{color:var(--accent);font-family:monospace}
.h-cmd{color:var(--text);font-family:monospace;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
/* modal */
#modal{display:none;position:fixed;inset:0;background:rgba(0,0,0,.7);z-index:200;align-items:center;justify-content:center}
#modal.open{display:flex}
.modal-box{background:var(--surface);border:1px solid var(--border);border-radius:14px;width:min(90vw,780px);max-height:80vh;display:flex;flex-direction:column}
.modal-header{display:flex;justify-content:space-between;align-items:center;padding:16px 20px;border-bottom:1px solid var(--border)}
.modal-title{font-size:.9rem;font-weight:600}
.modal-close{cursor:pointer;background:none;border:none;color:var(--muted);font-size:1.3rem;line-height:1}
.modal-body{padding:16px 20px;overflow-y:auto;flex:1}
pre{background:var(--surface2);border:1px solid var(--border);border-radius:8px;padding:14px;font-size:.8rem;line-height:1.6;white-space:pre-wrap;word-break:break-all;color:var(--green)}
.stats-row{display:flex;gap:16px;flex-wrap:wrap}
.stat{background:var(--surface2);border:1px solid var(--border);border-radius:10px;padding:14px 20px;flex:1;min-width:120px}
.stat-val{font-size:1.6rem;font-weight:700;color:var(--accent)}
.stat-lbl{font-size:.72rem;color:var(--muted);margin-top:2px}
footer{text-align:center;padding:14px;color:var(--muted);font-size:.72rem;border-top:1px solid var(--border)}
</style>
</head>
<body>
<header>
  <span class="status-dot" id="dot"></span>
  <h1>V-Control</h1>
  <span class="badge">v0.3.0</span>
  <span style="margin-left:auto;font-size:.8rem;color:var(--muted)" id="hdr-status">Connecting…</span>
</header>
<main>
  <!-- Stats row -->
  <div class="stats-row">
    <div class="stat"><div class="stat-val" id="stat-agents">0</div><div class="stat-lbl">Online Agents</div></div>
    <div class="stat"><div class="stat-val" id="stat-cmds">0</div><div class="stat-lbl">Commands Sent</div></div>
    <div class="stat"><div class="stat-val" id="stat-last">—</div><div class="stat-lbl">Last Response</div></div>
  </div>

  <!-- Command card -->
  <div class="card">
    <div class="card-title">Send Command</div>
    <div class="control-row">
      <input id="ip" class="ip" type="text" placeholder="Target IP / broadcast (e.g. 192.168.1.255)" value="192.168.1.255">
      <select id="preset" onchange="onPresetChange()">
        <option value="">— Quick Commands —</option>
        <option value="hostname">hostname</option>
        <option value="macaddress">macaddress</option>
        <option value="tasklist">tasklist</option>
        <option value="netstat">netstat</option>
        <option value="ipconfig">ipconfig</option>
        <option value="systeminfo">systeminfo</option>
        <option value="diskspace">diskspace</option>
        <option value="whoami">whoami</option>
        <option value="uptime">uptime</option>
        <option value="users">users</option>
        <option value="services">services</option>
        <option value="reboot">⚡ reboot</option>
        <option value="shutdown">⚡ shutdown</option>
        <option value="wpe-reboot">wpe-reboot</option>
        <option value="wpe-shutdown">wpe-shutdown</option>
        <option value="_custom">✏️ Custom…</option>
      </select>
      <input id="custom" class="custom" type="text" placeholder="Custom command" style="display:none" onkeydown="if(event.key===\'Enter\')send()">
      <button class="btn-primary" onclick="send()">▶ Execute</button>
      <button class="btn-ghost" onclick="clearAll()">✕ Clear</button>
    </div>
  </div>

  <!-- Agents table -->
  <div class="card">
    <div class="card-title" style="display:flex;justify-content:space-between">
      <span>Agent Responses</span>
      <span style="font-size:.78rem;color:var(--muted)" id="refresh-ts">—</span>
    </div>
    <div id="agents-container">
      <div class="empty">No agents have responded yet.<br>Send a command to discover agents on the network.</div>
    </div>
  </div>

  <!-- History -->
  <div class="card">
    <div class="card-title">Command History</div>
    <div class="history-list" id="history-list">
      <div class="empty" style="padding:14px">No commands sent yet.</div>
    </div>
  </div>
</main>
<footer>V-Control — Authorized Use Only &nbsp;|&nbsp; <a href="https://github.com/TinToSer/V-Control" style="color:var(--accent);text-decoration:none">GitHub</a></footer>

<!-- Modal -->
<div id="modal">
  <div class="modal-box">
    <div class="modal-header">
      <span class="modal-title" id="modal-title">Output</span>
      <button class="modal-close" onclick="closeModal()">×</button>
    </div>
    <div class="modal-body"><pre id="modal-pre"></pre></div>
  </div>
</div>

<script>
let cmdCount = 0, lastTs = "—";

function onPresetChange() {
  const v = document.getElementById("preset").value;
  document.getElementById("custom").style.display = v === "_custom" ? "inline-block" : "none";
}

async function send() {
  const ip  = document.getElementById("ip").value.trim();
  const sel = document.getElementById("preset").value;
  const cmd = sel === "_custom" ? document.getElementById("custom").value.trim() : sel;
  if (!ip || !cmd) { alert("Enter a target IP and select/type a command."); return; }
  const r = await fetch("/send_command", {
    method: "POST", headers: {"Content-Type":"application/json"},
    body: JSON.stringify({ips: ip, command: cmd})
  });
  if (r.ok) { cmdCount++; document.getElementById("stat-cmds").textContent = cmdCount; }
}

async function clearAll() {
  await fetch("/clear", {method:"POST"});
  document.getElementById("agents-container").innerHTML =
    \'<div class="empty">Cleared. Send a command to repopulate.</div>\';
  document.getElementById("stat-agents").textContent = "0";
}

function showModal(ip, ts, cmd, output) {
  document.getElementById("modal-title").textContent = ip + " — " + ts;
  document.getElementById("modal-pre").textContent   = "$ " + cmd + "\\n\\n" + output;
  document.getElementById("modal").classList.add("open");
}
function closeModal() { document.getElementById("modal").classList.remove("open"); }
document.getElementById("modal").addEventListener("click", e => { if(e.target===e.currentTarget) closeModal(); });

async function fetchResponses() {
  try {
    const r = await fetch("/responses"); if (!r.ok) return;
    const data = await r.json();
    const entries = Object.entries(data);
    document.getElementById("stat-agents").textContent = entries.length;
    if (entries.length === 0) return;
    lastTs = entries.map(([,v])=>v.timestamp).sort().reverse()[0] || "—";
    document.getElementById("stat-last").textContent = lastTs;
    document.getElementById("refresh-ts").textContent = "Updated " + new Date().toLocaleTimeString();
    let rows = entries.map(([ip,v]) => `
      <tr>
        <td><span class="ip-pill">${ip}</span></td>
        <td><span class="ts">${v.timestamp}</span></td>
        <td><span style="font-family:monospace;font-size:.8rem;color:var(--muted)">${(v.command||"").slice(0,40)}</span></td>
        <td>
          <button class="btn-view" onclick=\'showModal("${ip}","${v.timestamp}","${(v.command||"").replace(/\'/g,"&#39;")}",${JSON.stringify(v.output)})\'>View Output</button>
          &nbsp;
          <button class="btn-vnc" onclick="window.location.href=\'vnc://${ip}\'">🖥 VNC</button>
        </td>
      </tr>`).join("");
    document.getElementById("agents-container").innerHTML =
      `<table class="agents-table"><thead><tr><th>IP Address</th><th>Last Seen</th><th>Last Command</th><th>Actions</th></tr></thead><tbody>${rows}</tbody></table>`;
    document.getElementById("dot").style.background = "var(--green)";
    document.getElementById("hdr-status").textContent = entries.length + " agent(s) online";
  } catch(e) {
    document.getElementById("dot").style.background = "var(--red)";
    document.getElementById("hdr-status").textContent = "Connection lost";
  }
}

async function fetchHistory() {
  try {
    const r = await fetch("/history"); if (!r.ok) return;
    const hist = await r.json();
    if (!hist || hist.length === 0) return;
    const rows = hist.slice().reverse().slice(0,50).map(h =>
      `<div class="h-entry"><span class="h-ts">${h.timestamp}</span><span class="h-ip">${h.target}</span><span class="h-cmd">${h.command}</span></div>`
    ).join("");
    document.getElementById("history-list").innerHTML = rows;
  } catch(_){}
}

setInterval(fetchResponses, 3000);
setInterval(fetchHistory, 5000);
fetchResponses();
fetchHistory();
</script>
</body>
</html>'
}
