# textures des vehicules ajoutes en 0.13 : livrees d'origine, sigles decoupes par la transparence (numero + 100)
src=open('/home/claude/work/vtex.py').read().split('# --- Logan ---')[0]; exec(src)
def plat(k,n,w,h=None):
    im=Image.open(S+f'{k}/t{n}.png').convert('RGBA'); bg=Image.new('RGBA',im.size,(245,245,245,255)); bg.alpha_composite(im); a=np.asarray(bg.convert('RGB').resize((w,h or w),Image.LANCZOS)); sv(mask(a,np.zeros(a.shape[:2])),f'{k}_t{n}')
def sigle(k,n):      # la couleur est etalee sous la transparence : pas de lisere clair au bord
    a=np.asarray(Image.open(S+f'{k}/t{n}.png').convert('RGBA')).copy(); m=a[...,3]>40; i=nd.distance_transform_edt(~m,return_distances=False,return_indices=True); a[...,:3]=a[...,:3][i[0],i[1]]; sv(a,f'{k}_t{n+100}')
for k,L in dict(superb=[(1,256),(2,256),(6,512)],cliors=[(11,512)],symb2=[(0,1024)],m800=[(22,1024),(24,256)],gclass=[(29,1024),(30,1024),(31,1024)],coaster=[(0,1024),(3,128),(4,128),(5,512),(6,1024)],scania=[(12,512),(17,512),(38,512),(9,512)],trailer=[(0,1280),(3,256,128)],tract=[(20,512)]).items():
    for q in L: plat(k,*q)
plat('coaster',2,256,512); plat('coaster',7,512,128); plat('trailer',1,512,256); plat('trailer',2,1310,736)
sigle('fabia',11); sigle('cliors',8); sigle('cliors',15)
