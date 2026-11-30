// V-Control Probe Agent
// Lightweight remote-command agent for Windows.
// Listens on UDP :40302, decrypts incoming commands,
// executes them and sends the encrypted result back.
//
// Execution model
// ───────────────
// Each incoming command is dispatched to its own goroutine so the UDP
// receive loop never blocks.  A per-command timeout controls how long we
// wait before replying:
//
//   • Fast commands  (< response_timeout_ms)  → reply with captured stdout/stderr
//   • Slow / GUI apps (≥ response_timeout_ms) → reply immediately with
//     "[started — running in background]" and let the process live on.
//
// This means opening Notepad, a setup wizard, or any long-lived process will
// never freeze the probe, and the caller gets an instant acknowledgement.
//
// AUTHORIZED USE ONLY — see README for legal disclaimer.

module main

import net
import os
import rand
import time

const listen_port        = ':40302'
const buf_size           = 65536
// How long (ms) to wait for a command to finish before treating it as
// a background/GUI process and sending the "started" ack.
const response_timeout_ms = 8_000

fn main() {
	eprintln('[probe] V-Control Probe starting on UDP ${listen_port}')
	eprintln('[probe] Response timeout: ${response_timeout_ms} ms — longer processes run detached')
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
		ts := time.now().format_ss()
		eprintln('[probe] ${ts} ← ${addr} CMD: ${command.limit(80)}')

		// Snapshot the bytes we need to send a reply — the buffer will be
		// reused on the next read, so capture before the goroutine runs.
		reply_addr := addr
		reply_cmd  := command

		go fn (mut conn net.UdpConn, addr net.UdpAddr, command string) {
			output := execute_timed(command)
			conn.write_to(addr, encrypt(output)) or {
				eprintln('[probe] write_to ${addr} error: ${err}')
			}
		}(mut conn, reply_addr, reply_cmd)
	}
}

// execute_timed runs `command` in a goroutine and waits up to
// response_timeout_ms for it to finish.
//
//   • Finished within timeout → returns captured output (stdout + stderr).
//   • Still running at timeout → returns an informational "[started …]"
//     string; the child process keeps running independently.
fn execute_timed(command string) string {
	ch := chan string{cap: 1}

	go fn (command string, ch chan string) {
		result := os.execute(command)
		output := if result.output.trim_space().len > 0 {
			result.output
		} else {
			'exit code ${result.exit_code}'
		}
		ch <- output
	}(command, ch)

	select {
		output := <-ch {
			return output
		}
		response_timeout_ms * time.millisecond {
			// Process is still running — it's a long-lived / GUI app.
			// Return an ack so the UI knows the command was received.
			eprintln('[probe] timeout — process running in background: ${command.limit(60)}')
			return '[started — running in background]\nCommand: ${command}'
		}
	}
	return ''   // unreachable; satisfies the compiler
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
