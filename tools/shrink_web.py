# Makes the browser game light to download: smaller pictures and the uniforms without a flag. Originals stay in backup-browser/assets.
import cv2,glob,os,shutil,numpy as np
A='public/assets/';B='backup-browser/assets/'
def keep(p):
    q=B+p[len(A):].replace('\\','/')
    if not os.path.exists(q): os.makedirs(os.path.dirname(q),exist_ok=True); shutil.copy2(p,q)
    return q
def read(p): return cv2.imdecode(np.fromfile(p,np.uint8),-1)
def webp(p,im,q): cv2.imencode('.webp',im,[cv2.IMWRITE_WEBP_QUALITY,q])[1].tofile(p)
for p in glob.glob(A+'tex/*.webp'):
    im=read(keep(p)); s=1024 if '_nor' in p or '_Diffuse' in p else 512
    webp(p,cv2.resize(im,(s,s),interpolation=cv2.INTER_AREA) if im.shape[0]>s else im,86 if '_nor' in p else 80)
for p in glob.glob(A+'models/*/textures/*'):
    k=keep(p); im=read(k); e=p.rsplit('.',1)[1]
    if im is None: print('skip',p); continue
    s=1024 if any(x in p for x in('pistol','rifle')) else 512
    if max(im.shape[:2])>s: im=cv2.resize(im,(s*im.shape[1]//max(im.shape[:2]),s*im.shape[0]//max(im.shape[:2])),interpolation=cv2.INTER_AREA)
    cv2.imencode('.'+e,im,[cv2.IMWRITE_JPEG_QUALITY,85] if e in('jpg','jpeg') else [])[1].tofile(p)
p=A+'sky.hdr';k=keep(p);im=cv2.imread(k,-1);cv2.imwrite(p,cv2.resize(im,(1024,512),interpolation=cv2.INTER_AREA));print('sky',im.shape)
def tga(p):
    b=np.fromfile(p,np.uint8);t=b[2];w=int(b[12])+256*int(b[13]);h=int(b[14])+256*int(b[15]);n=int(b[16])//8;o=18+int(b[0]);assert t==2,('type',t)
    im=b[o:o+w*h*n].reshape(h,w,n);return im if b[17]&32 else im[::-1]
for p in glob.glob('source-assets/chars/*/*_body_color_plain.tga'):
    d=p.replace('\\','/').split('/')[2];o=A+f'chars/{d}_body_color.webp';old=read(keep(o));im=tga(p)[...,:3]
    webp(o,cv2.resize(im.copy(),(old.shape[1],old.shape[0]),interpolation=cv2.INTER_AREA),88);print(d,im.shape,old.shape,float(np.abs(cv2.resize(im.copy(),(old.shape[1],old.shape[0])).astype(int)-old[...,:3]).mean()))
