#!/usr/bin/env python3
"""Regenerates the ground textures that were not recoverable from the APK. Tileable 512x512."""
import numpy as np
from PIL import Image, ImageFilter
N = 512
rng = np.random.default_rng(20261206)

def noise(scale, amp=1.0):
    a = rng.random((N // scale, N // scale)).astype(np.float32)
    im = Image.fromarray((a * 255).astype(np.uint8)).resize((N, N), Image.BICUBIC)
    return (np.asarray(im, dtype=np.float32) / 255.0 - 0.5) * amp

def fbm(base=64, octaves=4, amp=1.0):
    t = np.zeros((N, N), np.float32)
    for o in range(octaves):
        t += noise(max(2, base >> o), amp / (2 ** o))
    return t

def col(rgb, v):
    out = np.zeros((N, N, 3), np.float32)
    for i in range(3):
        out[..., i] = rgb[i] / 255.0 + v
    return out

def save(name, arr):
    arr = np.clip(arr, 0, 1)
    Image.fromarray((arr * 255).astype(np.uint8)).save(f"assets/tex/{name}.png")

# grass: blades of two greens plus clumps
g = col((84, 124, 56), fbm(32, 4, 0.12) + noise(2, 0.10))
g[..., 1] += fbm(8, 3, 0.10)
save("grass", g)

# sidewalk: pale concrete slabs with joints and stains
s = col((156, 154, 148), fbm(64, 4, 0.10) + noise(1, 0.05))
step = N // 4
for k in range(0, N, step):
    s[k:k + 3, :, :] -= 0.16
    s[:, k:k + 3, :] -= 0.16
for i in range(4):
    for j in range(4):
        s[i*step:(i+1)*step, j*step:(j+1)*step, :] += rng.normal(0, 0.018)
save("sidewalk", s)

# paving: small brick-bond pavers
p = col((142, 118, 100), noise(2, 0.10))
bh, bw = 32, 64
for r in range(N // bh):
    off = (bw // 2) if r % 2 else 0
    y0 = r * bh
    p[y0:y0 + 2, :, :] -= 0.28
    for c in range(-1, N // bw + 1):
        x0 = (c * bw + off) % N
        p[y0:y0 + bh, x0:x0 + 2, :] -= 0.28
        tint = rng.normal(0, 0.04)
        p[y0 + 2:y0 + bh, (x0 + 2) % N:min(N, (x0 + bw) % N or N), :] += tint
save("paving", p)

# roof: bitumen with seams and gravel speckle
r = col((86, 82, 80), fbm(64, 3, 0.10) + noise(1, 0.07))
for k in range(0, N, 128):
    r[k:k + 2, :, :] -= 0.10
save("roof", r)

# metal: brushed grey
m = col((176, 180, 186), 0)
streak = np.asarray(Image.fromarray((rng.random((N, 8)) * 255).astype(np.uint8)).resize((N, N), Image.BICUBIC), dtype=np.float32) / 255.0 - 0.5
m += streak[..., None] * 0.10
save("metal", m)

# paint: clean white road paint with slight wear
w = col((236, 236, 232), fbm(32, 3, 0.05) + noise(1, 0.03))
save("paint", w)

# shopfront: dark glazing with mullions and a lit sign strip
f = col((38, 48, 58), fbm(64, 3, 0.05))
for x in range(0, N, 128):
    f[:, x:x + 5, :] = 0.12
f[0:6, :, :] = 0.12
f[N - 40:N, :, :] = 0.16
f[N - 40:N - 36, :, :] = 0.30
save("shopfront", f)

# water: deep blue-green with ripple bands
wv = col((46, 98, 126), fbm(48, 4, 0.07))
yy = np.arange(N, dtype=np.float32)[:, None]
wv += 0.05 * np.sin(yy / 14.0 + fbm(64, 2, 3.0))[..., None]
save("water", wv)
print("textures regenerated")
