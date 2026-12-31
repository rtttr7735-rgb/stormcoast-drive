"""Which car is being built, and how the Audi 100 differs in shape from the Audi 80.

CAR=80 (default) or CAR=100. Both saloons share their build-up, so the Audi 100 (C4) is modelled in the coordinates of the
Audi 80 and then every point moves by one smooth change of shape. It was found by matching points of the body on photos of
real cars (audi-100.json: where a point is, by how much it moves, how strictly).
"""
import json, os
import numpy as np
C4 = os.environ.get('CAR', '80') == '100'
_f = None
def _shift(P):
    global _f
    if _f is None:
        from scipy.interpolate import RBFInterpolator
        d = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'audi-100.json')))
        p, m, w = np.array(d['at']), np.array(d['move']), np.array(d['weight']); s = p[:, 1] > 1e-6
        _f = RBFInterpolator(np.vstack([p, p[s]*[1, -1, 1]]), np.vstack([m, m[s]*[1, -1, 1]]), kernel='cubic', degree=1, smoothing=d['smoothing']/np.r_[w, w[s]])
    return _f(P)
def grow(P):                # from the coordinates of the 80 to the real ones
    P = np.asarray(P, float); return P+_shift(P.reshape(-1, 3)).reshape(P.shape) if C4 else P
def slopes(P, h=2e-3):      # how the change of shape stretches space around each point
    P = np.asarray(P, float); return np.stack([(grow(P+np.eye(3)[i]*h)-grow(P-np.eye(3)[i]*h))/(2*h) for i in range(3)], -1)
def grown(V, N):            # points and their normals
    if not C4: return V, N
    n = np.linalg.solve(np.swapaxes(slopes(V), 1, 2), N[..., None])[..., 0]; return grow(V), n/np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
def shrink(Q):              # the way back
    X = np.array(Q, float)
    for _ in range(14): X -= grow(X)-Q
    return X
def keep(o, c, turn=False): # parts in o keep their size and round shape: only their middle c moves, and with turn they follow the slope of the body
    if not C4: return o
    c = np.asarray(c, float); to = grow(c[None])[0]; R = np.eye(3)
    if turn: u, _, v = np.linalg.svd(slopes(c[None])[0]); R = u@v
    for k, l in o.p.items():
        for i, (V, N, F) in enumerate(l): X = shrink(to+(np.asarray(V, float)-c)@R.T); l[i] = (X, np.einsum('nij,ni->nj', slopes(X), N@R.T), F)
    return o
