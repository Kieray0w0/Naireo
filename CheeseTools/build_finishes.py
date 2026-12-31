"""Bake seamless colour and tangent-normal maps; the normal map's alpha stores roughness."""
from pathlib import Path
import numpy as np
from PIL import Image

out = Path(__file__).resolve().parents[1] / "CheeseRun" / "finishes"
out.mkdir(exist_ok=True)
n = 512
y, x = np.mgrid[:n, :n] / n
rng = np.random.default_rng(209)


def noise(cols, rows):
    lattice = rng.normal(size=(rows, cols))
    u, v = x*cols, y*rows
    i, j = u.astype(int), v.astype(int)
    u, v = u-i, v-j
    u, v = u*u*(3-2*u), v*v*(3-2*v)
    a = lattice[j, i]*(1-u)+lattice[j, (i+1)%cols]*u
    b = lattice[(j+1)%rows, i]*(1-u)+lattice[(j+1)%rows, (i+1)%cols]*u
    return a*(1-v)+b*v


def save(name, height, tone, rough, strength):
    dx = (np.roll(height,1,1)-np.roll(height,-1,1))*strength
    dy = (np.roll(height,-1,0)-np.roll(height,1,0))*strength
    normals = np.stack((dx,dy,np.ones_like(dx)),axis=2)
    normals /= np.linalg.norm(normals,axis=2,keepdims=True)
    rgba = np.dstack((normals*.5+.5, np.clip(rough,.1,1)))
    Image.fromarray(np.uint8(np.clip(rgba,0,1)*255)).save(out/f"{name}_nr.png")
    Image.fromarray(np.uint8(np.clip(tone,0,1)*255)).convert("RGB").save(out/f"{name}.png")


warp = .24*np.sin(2*np.pi*x)+.42*noise(2,6)+.09*noise(6,16)
annual = np.maximum(0,.5+.5*np.sin(2*np.pi*(13*y+warp)))**3
pore = np.maximum(0,-noise(19,194)-.50)
grain = -.09*annual+.13*noise(9,95)-.23*pore
save("walnut",grain,.92-.056*annual+.034*noise(6,48)-.047*pore,.76+.13*grain,.77)

u, v = x*32+.13*noise(8,9), y*36+.10*noise(8,9)
over = ((np.floor(u)+np.floor(v))%2)==0
a, b = np.sin(np.pi*u)**2, np.sin(np.pi*v)**2
weave = np.where(over,a+.16*b,b+.16*a)
save("weave",weave,.76+.17*weave+.036*noise(40,40),.91+.06*weave,1.03)

pebble = noise(53,58)*.31 + noise(168,162)*.12
crease = np.maximum(0,.28-np.abs(noise(18,18)))*1.35
save("leather",pebble-crease,.88+.10*pebble-.10*crease,.69+.16*pebble+.1*crease,1.65)

chip = noise(110,110)*.16+noise(32,32)*.25
glaze = np.clip(noise(7,7),-2,2)
save("ceramic",chip,.92+.026*glaze+.065*chip,.63+.14*chip+.06*glaze,.85)

threads = .55*noise(90,176)+.35*noise(170,242)
save("nap",threads,.92+.057*threads,.91+.045*threads,.46)

scrub = .17*noise(9,173)+.08*noise(57,78)
save("keytop",scrub,.965+.05*scrub,.63+.23*scrub+.06*noise(8,9),.85)
