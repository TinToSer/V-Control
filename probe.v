// V-Control Probe Agent
// Lightweight remote-command agent for Windows.
// Listens on UDP :40302, decrypts incoming commands,
// executes them and sends the encrypted result back.
//
// AUTHORIZED USE ONLY — see README for legal disclaimer.

module main

import net
import os
import rand
import time

const listen_port = ':40302'
const buf_size    = 65536

fn main() {
	eprintln('[probe] V-Control Probe starting on UDP ${listen_port}')
	mut conn := net.listen_udp(listen_port) or {
		eprintln('[probe] FATAL: cannot bind UDP ${listen_port}: ${err}')
		exit(1)
	}
	defer { conn.close() or {} }

	mut buf := []u8{len: buf_size}
	for {
		read, addr := conn.read(mut buf) or {
			eprintln('[probe] read error: ${err}')
			time.sleep(100 * time.millisecond)
			continue
		}
		if read < 2 {
			continue
		}
		command := decrypt(buf[..read])
		if command.len == 0 {
			continue
		}
		eprintln('[probe] ${time.now().format_ss()} ← ${addr} CMD: ${command.limit(80)}')
		result := os.execute(command)
		output := if result.output.len > 0 { result.output } else { result.exit_code.str() }
		conn.write_to(addr, encrypt(output)) or {
			eprintln('[probe] write_to error: ${err}')
		}
	}
}

// encrypt XOR-enciphers data with a random 1-byte key appended at the end.
fn encrypt(data string) []u8 {
	key  := u8(rand.intn(256) or { 42 })
	mut enc := []u8{len: data.len + 1}
	for i, b in data.bytes() {
		enc[i] = b ^ key
	}
	enc[data.len] = key
	return enc
}

// decrypt reverses the XOR cipher; the last byte carries the key.
fn decrypt(data []u8) string {
	if data.len < 2 { return '' }
	key := data[data.len - 1]
	mut dec := []u8{len: data.len - 1}
	for i in 0 .. data.len - 1 {
		dec[i] = data[i] ^ key
	}
	return dec.bytestr().trim_space()
}
