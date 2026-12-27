"""Collects the SfM points within 32 m of Ahuza, with height above the nearest cameras, for find_trees.py (about 45 s).
  python tools/facade/street_points.py <repo root> <output folder>   -> <output folder>/ah.npy"""
import sys,glob,json,time,numpy as np
from pathlib import Path
from concurrent.futures import ProcessPoolExecutor
R=Path(sys.argv[1]);S=Path(sys.argv[2]);sys.path.insert(0,str(R/'tools/facade'))
M=json.loads((R/'public/map.json').read_text(encoding='utf8'))
SEG=np.array([[*r['p'][i],*r['p'][i+1]] for r in M['r'] if r.get('n')=='אחוזה' for i in range(len(r['p'])-1)],float)
def dist(P):
    d=np.full(len(P),1e9)
    for x1,z1,x2,z2 in SEG:
        a=np.array([x1,z1]);ab=np.array([x2-x1,z2-z1]);t=np.clip(((P-a)@ab)/max(ab@ab,1e-9),0,1);d=np.minimum(d,np.linalg.norm(P-(a+t[:,None]*ab),axis=1))
    return d
def one(f):
    try:d=np.load(f);P=d['p'];C=d['c']
    except Exception:return None
    if not len(P) or not len(C):return None
    # points per recon, ground = median of cameras within 40 m
    lo=SEG.reshape(-1,2).min(0)-40;hi=SEG.reshape(-1,2).max(0)+40
    P=P[(P[:,:2]>lo).all(1)&(P[:,:2]<hi).all(1)]
    if len(P)<50:return None
    P=P[dist(P[:,:2])<32]
    if len(P)<50:return None
    o=[]
    for k in np.unique(P[:,6]):
        c=C[C[:,3]==k];Q=P[P[:,6]==k]
        if len(c)<2:continue
        n=np.argmin(((Q[:,None,:2]-c[None,::max(1,len(c)//60),:2])**2).sum(2),1);z=Q[:,2]-c[::max(1,len(c)//60),2][n]
        m=(z>-1)&(z<30);o.append(np.c_[Q[m,:2],z[m],Q[m,3:6]])
    return np.vstack(o).astype(np.float32) if o else None
if __name__=='__main__':
    t=time.time();F={}
    for f in glob.glob(str(R/'source-assets/pilot-*/sfm/*.npz')):F.setdefault(Path(f).name,f)
    with ProcessPoolExecutor(16) as ex:L=[x for x in ex.map(one,F.values(),chunksize=64) if x is not None]
    A=np.vstack(L);_,i=np.unique(np.round(A[:,:3]*20).astype(int),axis=0,return_index=True);A=A[i]
    np.save(S/'ah.npy',A);print(len(F),len(L),len(A),time.time()-t,[r['w'] for r in M['r'] if r.get('n')=='אחוזה'][:5],SEG.shape)
