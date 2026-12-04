//! The ZeroOS wallpaper: a near-black base, two restrained glows, dithered against banding.
//!
//! The character is never part of the wallpaper: Zero's body is drawn separately (docs/agent/06,
//! OS-255). The dither uses Python's Mersenne Twister seeded with 7, the generator the first
//! version of this tool used, so the committed image's pixels are reproduced exactly.

use flate2::Compression;
use flate2::write::ZlibEncoder;
use std::fs;
use std::io::{self, Write};

/// MT19937, seeded the way CPython seeds `random.Random(n)` for a small non-negative integer.
struct Mt {
    state: [u32; 624],
    index: usize,
}

impl Mt {
    /// CPython's `init_by_array` with the key `[seed]`.
    fn new(seed: u32) -> Mt {
        let mut mt = [0u32; 624];
        mt[0] = 19_650_218;
        for i in 1..624 {
            mt[i] = 1_812_433_253u32
                .wrapping_mul(mt[i - 1] ^ (mt[i - 1] >> 30))
                .wrapping_add(i as u32);
        }
        let key = [seed];
        let (mut i, mut j) = (1usize, 0usize);
        for _ in 0..624 {
            mt[i] = (mt[i] ^ (mt[i - 1] ^ (mt[i - 1] >> 30)).wrapping_mul(1_664_525))
                .wrapping_add(key[j])
                .wrapping_add(j as u32);
            i += 1;
            j += 1;
            if i >= 624 {
                mt[0] = mt[623];
                i = 1;
            }
            if j >= key.len() {
                j = 0;
            }
        }
        for _ in 0..623 {
            mt[i] = (mt[i] ^ (mt[i - 1] ^ (mt[i - 1] >> 30)).wrapping_mul(1_566_083_941))
                .wrapping_sub(i as u32);
            i += 1;
            if i >= 624 {
                mt[0] = mt[623];
                i = 1;
            }
        }
        mt[0] = 0x8000_0000;
        Mt {
            state: mt,
            index: 624,
        }
    }

    /// The next 32-bit output.
    fn next_u32(&mut self) -> u32 {
        if self.index >= 624 {
            for k in 0..624 {
                let y = (self.state[k] & 0x8000_0000) | (self.state[(k + 1) % 624] & 0x7fff_ffff);
                let mut v = self.state[(k + 397) % 624] ^ (y >> 1);
                if y & 1 != 0 {
                    v ^= 0x9908_b0df;
                }
                self.state[k] = v;
            }
            self.index = 0;
        }
        let mut y = self.state[self.index];
        self.index += 1;
        y ^= y >> 11;
        y ^= (y << 7) & 0x9d2c_5680;
        y ^= (y << 15) & 0xefc6_0000;
        y ^ (y >> 18)
    }

    /// A float in [0, 1) with 53 random bits, as CPython's `random()`.
    fn random(&mut self) -> f64 {
        let a = f64::from(self.next_u32() >> 5);
        let b = f64::from(self.next_u32() >> 6);
        (a * 67_108_864.0 + b) / 9_007_199_254_740_992.0
    }
}

/// A soft round glow: 1 at the centre, falling off with distance.
fn glow(x: f64, y: f64, cx: f64, cy: f64, radius: f64) -> f64 {
    let d = (x - cx).hypot(y - cy) / radius;
    (-d * d * 2.2).exp()
}

/// The PNG scanlines (filter byte 0, then RGB) of a wallpaper of the given size.
fn render(width: u32, height: u32) -> Vec<u8> {
    let mut rng = Mt::new(7); // fixed seed: the same file every build
    let aspect = f64::from(width) / f64::from(height);
    let mut raw = Vec::with_capacity((height * (width * 3 + 1)) as usize);
    for j in 0..height {
        let v = f64::from(j) / f64::from(height - 1);
        raw.push(0);
        for i in 0..width {
            let u = f64::from(i) / f64::from(width - 1);
            let x = u * aspect;
            // Base: near-black, slightly lighter towards the bottom.
            let (mut r, mut g, mut b) = (7.0 + 4.0 * v, 6.0 + 4.0 * v, 13.0 + 8.0 * v);
            // Violet glow, lower right.
            let k = glow(x, v, 0.70 * aspect, 0.66, 0.75);
            r += 26.0 * k;
            g += 13.0 * k;
            b += 54.0 * k;
            // Deep navy glow, upper left.
            let k = glow(x, v, 0.18 * aspect, 0.22, 0.60);
            r += 4.0 * k;
            g += 7.0 * k;
            b += 22.0 * k;
            let n = rng.random() - 0.5; // one-level dither
            for c in [r, g, b] {
                raw.push(((c + n + 0.5) as i64).clamp(0, 255) as u8);
            }
        }
    }
    raw
}

/// CRC-32 (IEEE) of the bytes, as PNG chunks need.
fn crc32(data: &[u8]) -> u32 {
    let mut crc = 0xffff_ffffu32;
    for &byte in data {
        crc ^= u32::from(byte);
        for _ in 0..8 {
            crc = if crc & 1 != 0 {
                (crc >> 1) ^ 0xedb8_8320
            } else {
                crc >> 1
            };
        }
    }
    !crc
}

/// One PNG chunk: length, tag, data, CRC.
fn chunk(out: &mut Vec<u8>, tag: &[u8; 4], data: &[u8]) {
    out.extend_from_slice(&(data.len() as u32).to_be_bytes());
    let mut body = tag.to_vec();
    body.extend_from_slice(data);
    out.extend_from_slice(&body);
    out.extend_from_slice(&crc32(&body).to_be_bytes());
}

/// Writes `OUT.png [WIDTH HEIGHT]`.
pub fn run(args: &[String]) -> io::Result<bool> {
    let (width, height) = if args.len() == 3 {
        let parse = |s: &str| {
            s.parse::<u32>()
                .map_err(|e| io::Error::new(io::ErrorKind::InvalidInput, e))
        };
        (parse(&args[1])?, parse(&args[2])?)
    } else {
        (2560, 1440)
    };
    if width < 2 || height < 2 {
        return Err(io::Error::new(
            io::ErrorKind::InvalidInput,
            "width and height must be at least 2",
        ));
    }
    let mut encoder = ZlibEncoder::new(Vec::new(), Compression::best());
    encoder.write_all(&render(width, height))?;
    let compressed = encoder.finish()?;
    let mut png = b"\x89PNG\r\n\x1a\n".to_vec();
    let mut header = Vec::new();
    header.extend_from_slice(&width.to_be_bytes());
    header.extend_from_slice(&height.to_be_bytes());
    header.extend_from_slice(&[8, 2, 0, 0, 0]);
    chunk(&mut png, b"IHDR", &header);
    chunk(&mut png, b"IDAT", &compressed);
    chunk(&mut png, b"IEND", &[]);
    fs::write(&args[0], png)?;
    Ok(true)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn matches_cpython_random_seed_7() {
        // random.Random(7).random() in CPython.
        let mut rng = Mt::new(7);
        assert!((rng.random() - 0.32383276483316237).abs() < 1e-15);
    }

    #[test]
    fn crc_of_iend() {
        assert_eq!(crc32(b"IEND"), 0xae42_6082);
    }
}
