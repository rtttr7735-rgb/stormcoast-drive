"""Builds the car: python3 build.py  ->  ../audi-80.glb and ../floor.png (and the file size noted in ../cars.js).

python3 build.py 100      builds the Audi 100 instead  ->  ../audi-100.glb and ../floor-100.png
python3 build.py --text   also writes ../audi-80.json (or audi-100.json), the same car as text, for hosts that do not hand out .glb files.

Axes while modelling: x backwards from the front axle, y to the car's right, z up, metres.
Axes in the file: nose towards -x, y up, the car's left side towards +z, middle of the wheelbase at x = 0.
"""
import base64, importlib, json, os, re, sys, time
sys.dont_write_bytecode = True                     # leave no __pycache__ on the site
from multiprocessing import Pool
os.environ.setdefault('OMP_NUM_THREADS', '1')      # the jobs below already use every core
import numpy as np
if '100' in sys.argv: os.environ['CAR'] = '100'
import glb
from shape import C4, grow, grown
from ao import bake_ao

HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.dirname(HERE)
MODULES = ['body', 'glass', 'front', 'rear', 'trim', 'wheels', 'cabin', 'small']
MIDDLE = 1.3435 if C4 else 1.306                                     # half of the wheelbase
# Parts are built for one side and shown twice, the second time mirrored: names ending in _s, and these
MIRRORED = {'fender', 'bonnet', 'doorF', 'doorR', 'lid'}
FLIP = {'sideL'}                                   # built on the right, used on the left (the right one has the fuel flap)
NO_SHADOW = {'mirrors_s', 'badges', 'repeater_s', 'handles_s', 'wipers', 'moulding_s'}      # would only leave speckles in the soft shading
WHEELS = {'wheelFR': (0, .724, 1), 'wheelFL': (0, -.724, -1), 'wheelRR': (2.612, .7355, 1), 'wheelRL': (2.612, -.7355, -1)}
if C4: WHEELS = {'wheelFR': (0, .763, 1), 'wheelFL': (0, -.763, -1), 'wheelRR': (2.687, .762, 1), 'wheelRL': (2.687, -.762, -1)}
NAME, SHADE = ('audi-100', 'floor-100.png') if C4 else ('audi-80', 'floor.png')

JOBS = {}
for m in MODULES: JOBS.update(importlib.import_module(m).JOBS)

def job(name):
    o = JOBS[name]()
    for (node, mat), l in o.p.items():
        if node != 'wheel': l[:] = [(*grown(np.asarray(V, float), N), F) for V, N, F in l]
    return name, o
def turn(V, middle=0.): return np.stack([V[:, 0]-middle, V[:, 2], -V[:, 1]], 1)

def main():
    start = time.time(); cores = os.cpu_count() or 4
    with Pool(cores) as pool: parts = dict(pool.imap_unordered(job, JOBS))
    raw = {}                                       # (node, material) -> list of meshes
    for name in sorted(parts):
        o = parts[name].mirror() if name in FLIP else parts[name]; half = name in MIRRORED or name.endswith('_s')
        for (node, mat), meshes in o.p.items():
            raw.setdefault(('half' if half and node == 'body' else node, mat), []).extend((V, N, F, name not in NO_SHADOW) for V, N, F in meshes)
    G = {}
    for (node, mat), meshes in sorted(raw.items()):
        at = np.cumsum([0]+[len(V) for V, *_ in meshes]); V, N, F, shadow = zip(*meshes)
        assert all(np.isfinite(v).all() for v in V), (node, mat)
        G.setdefault(node, []).append([mat, turn(np.vstack(V), 0. if node == 'wheel' else MIDDLE), turn(np.vstack(N)),      # a wheel is modelled around its own centre
                                       np.vstack([f+a for f, a in zip(F, at)]), None, np.concatenate([np.full(len(f), s) for f, s in zip(F, shadow)])])
    here, same = (0, 0, 0), (0, 0, 0, 1); nodes = []
    for name in G:
        if name == 'wheel': nodes += [(w, 'wheel', (x-MIDDLE, .302, -y), same if side > 0 else (0, 1, 0, 0), (1, 1, 1)) for w, (x, y, side) in WHEELS.items()]
        elif name == 'half': nodes += [('right', 'half', here, same, (1, 1, 1)), ('left', 'half', here, same, (1, 1, -1))]
        else: nodes.append((name, name, here, same, (1, 1, 1)))
    floor = bake_ao(G, nodes, 128, cores)
    from PIL import Image
    Image.fromarray((np.clip(floor, 0, 1)*255).round().astype(np.uint8)).save(os.path.join(OUT, SHADE))
    path = os.path.join(OUT, NAME+'.glb'); size = glb.write(path, {k: [tuple(p[:5]) for p in v] for k, v in G.items()}, nodes)
    page = os.path.join(OUT, 'cars.js'); text = open(page, encoding='utf-8').read()
    open(page, 'w', encoding='utf-8').write(re.sub(rf"(file: '{NAME}', bytes: )\d+", rf'\g<1>{size}', text))
    if '--text' in sys.argv:
        b = open(path, 'rb').read(); n = 48*1024    # a multiple of 3: every row decodes on its own
        open(os.path.join(OUT, NAME+'.json'), 'w').write('[\n'+',\n'.join(json.dumps(base64.b64encode(b[i:i+n]).decode()) for i in range(0, len(b), n))+'\n]\n')
    print(f'{size/1e6:.2f} MB, {sum(len(p[3]) for v in G.values() for p in v)} triangles, {time.time()-start:.0f} s')

if __name__ == '__main__': main()
