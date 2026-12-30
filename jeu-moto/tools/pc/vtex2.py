# textures des vehicules ajoutes en 0.8 (memes conventions que vtex.py : alpha = peinture)
src=open('/home/claude/work/vtex.py').read().split('# --- Logan ---')[0]; exec(src)
def flat_(k,n,sz,ed=None):
    im=Image.open(S+f'{k}/t{n}.png').convert('RGBA'); bg=Image.new('RGBA',im.size,(20,20,21,255) if k in('pic','passat','may') else (245,245,245,255)); bg.alpha_composite(im); im=bg.convert('RGB'); d=ImageDraw.Draw(im)
    if ed: ed(im,d)
    a=np.asarray(im.resize((sz,sz),Image.LANCZOS)); sv(mask(a,np.zeros(a.shape[:2])),f'{k}_t{n}')
# Jetta 1984 : bleu d'origine rendu neutre (teinte par voiture), plaque et sigles remplaces
im=Image.open(S+'jet84/t0.png').convert('RGB'); d=ImageDraw.Draw(im); blue=(3,46,84); d.rectangle([714,48,778,64],fill=blue); d.rectangle([960,48,1012,60],fill=blue); d.ellipse([928,10,960,42],fill=blue)
im.paste(plate(246,48,'07214 184 16',True),(751,151)); q=np.asarray(im).copy(); yy,xx=np.mgrid[0:1024,0:1024]
f=q.astype(float); m=np.clip((f[...,2]-f[...,0]-18)/22,0,1)*np.clip((f[...,2]-f[...,1]-6)/12,0,1); m[:, :190][:300]=0; n0=neutral(q,m); sv(mask(n0,m),'jet84_t0')
flat_('jet84',4,256)
flat_('pic',43,1024); flat_('pic',32,1024); flat_('pic',30,512)
flat_('rs5',3,1024); flat_('rs5',11,1024)
def cap(im,d): s=im.size[0]/400; d.ellipse([54*s,54*s,136*s,136*s],fill=(24,24,25)); d.ellipse([66*s,66*s,124*s,124*s],fill=(70,71,73))
flat_('passat',6,512,cap); flat_('passat',8,1024)
flat_('may',13,1024); flat_('p3008',0,512)
for n in (3,4,5): flat_('renc',n,1024)
flat_('renc',20,512); flat_('pcv1',22,1024); flat_('pcv5',29,1024); flat_('pcv5',34,512)
