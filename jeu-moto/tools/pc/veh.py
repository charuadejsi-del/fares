# Dzair Moto : prepare un vehicule (retire l'invisible, separe les roues, 3 niveaux de detail, un GLB par niveau)
import numpy as np, json, sys, os, struct, trimesh, math
import meshoptimizer as mo
from trimesh.ray.ray_pyembree import RayMeshIntersector
from PIL import Image
Image.MAX_IMAGE_PIXELS=None
import ctypes as ct
from meshoptimizer import simplifier as _sm
_f=_sm.lib.meshopt_simplifyWithAttributes; _u=ct.c_void_p; _z=ct.c_size_t
_f.argtypes=[_u,_u,_z,_u,_z,_z,_u,_z,_u,_z,_u,_z,ct.c_float,ct.c_uint,_u]; _f.restype=_z
W='/home/claude/work/veh/'
#  front : direction de l'avant dans le modele source ; L : longueur reelle (m)
C={
 'logan':dict(front='+X',L=4.35,tex={'exterior':0,'exterior_transparent':0,'interior':4},glass=['exterior_transparent'],bud=(21000,9000,1900)),
 'golf4':dict(front='-Y',L=4.15,sx=.86,atlas=1,glass=['Extra21Mtl','Extra20141Mtl'],bud=(33000,9000,1900)),
 'skoda':dict(front='+Y',L=4.36,tex={'Material.003':5,'Default_OBJ':6,'Material.004':6,'Material.006':10},glass=['Default_OBJ_041'],bud=(46000,10000,2200),pick='near',col={'Material.014 doo':(.8,.8,.8),'tyre':(.03,.03,.03),'chair_inner_map':(.06,.06,.06),'inner__map':(.07,.07,.07),'door_inner_map':(.06,.06,.06)},rgh={'tyre':.85,'plastic':.55,'Material.014':.25,'Material.003':.22,'Default_OBJ':.22,'Material.004':.22,'Material.006':.22},met={'plastic':0,'tyre':0,'chair_inner_map':0,'inner__map':0,'door_inner_map':0,'BAD_L':.3}),
 'rv':dict(front='-Y',L=4.64,paint=['CarPaint'],glass=['Windows','D_glass','Glass_Light','red_glass'],pal=1,bud=(50000,10000,2200)),
 'sav':dict(front='+Y',L=4.47,paint=['CarPaint'],glass=['Windows','STR_Glass','Glass_Light','red_glass'],pal=1,bud=(46000,10000,2200),drop=['Shadow']),
 'vanhool':dict(front='-X',L=11.9,tex={'Material.011':0,'Material.069':0,'Material.070':1,'Material.074':2},wo='^Object_49',bud=(70000,26000,9000)),
 'ambu':dict(front='-Y',L=5.95,tex={'55':0,'Material.047':0,'Material.050':1},wo='^mesh1(0|7|6.*)$',bud=(50000,11000,2400)),
 'police':dict(front='-Y',L=4.76,tex={'Material.007':3,'bodyParts':0,'v_interior':4,'tirel':9,'paint.002':8,'Material.005':7,'Untitled66_20261024131542':11},wo=r'^w[fr][lr]_',bud=(50000,11000,2400)),
 'patrol':dict(front='-Y',L=5.05,tex={'carpaint':0},drop=['material_0'],wo=r'^Object_(37\.001|6\.002|68|69|72|73|65|67|33|36|6|48)$',level=1,bud=(48000,11000,2400)),
 'bri':dict(front='-Y',L=4.87,tex={'Material.051':0,'Material.014':0},wo=r'^Wheel_dirt(\.00[234])?$',dropo=r'^(Wheel_dirt\.001|Object_682\.004|Object_700|Object_706|Object_704x)$',bud=(60000,18000,5000)),
 'symbol':dict(front='-Y',L=4.35,paint=['Material.001'],wo=r'\.03[2456]$',tex={'Material.030':0},bud=(46000,10000,2200)),
 'toyota':dict(front='-Y',L=7.0,tex={'Material.019':0},bud=(48000,11000,2400)),
}
RUB_=((.022,.022,.023),.88,0); NO=((.012,.012,.013),.55,0); CH=((.62,.62,.63),.14,.95); AL=((.45,.45,.46),.32,.8); BRK=((.35,.02,.02),.35,0); PN=((.010,.010,.011),.12,0)
B3=(60000,18000,5000)
C.update({
 'pic':dict(front='-X',L=3.67,pal=1,paint=['Base_carbody_white','CarPaint_AO2','CaarP_3'],glass=['Light_glass','window','back_redlamp'],tex={'A_F_Light':43,'B-FUNCTIONAL_PROJECTION':43,'RearBumperFogLampL':32,'backlight':32,'Lamp_Alpha':32,'GT_grill_tex':30},drop=['logo'],bud=B3,mat={'carblack':NO,'carblack_2':NO,'black_p':NO,'GT_hand_crom':CH,'tire_side5':RUB_,'tire_tile5':RUB_,'rubber':NO,'badak':NO,'under_Mapping':NO,'Under_Black':NO,'window_black_film':PN,'brakedisk':AL,'brake_metal':AL}),
 'sport':dict(front='+Y',L=4.66,pal=1,paint=['CarPaint'],glass=['glass_Clear','window','light','red_glass','glass_tinted','red_light'],bud=B3,mat={'tire':RUB_,'Black_Paint':PN,'breaks':AL,'plate':((.8,)*3,.4,0),'csrpet':NO,'st_white':((.5,)*3,.6,0),'wheel_lgo':NO}),
 'rs5':dict(front='-Y',L=4.78,pal=1,paint=['rs5:Car_paint3'],glass=['rs5:Tail_cover4','rs5:Windshiled2','rs5:Roof_black2','rs5:HL_Cover2'],tex={'rs5:HL_texture1':3,'rs5:Tail4':11},bud=B3,mat={'rs5:Pianoblack2':PN,'rs5:Alloy2':((.30,.30,.31),.3,.75),'rs5:Chrome3':((.05,.05,.052),.2,.6),'rs5:Black_palastic4':NO,'rs5:RS5_Texture2':((.03,)*3,.8,0),'rs5:Front_Caliper1':BRK,'rs5:Silver2':AL,'rs5:Break_Rear2':AL,'rs5:Exhaust2':PN,'rs5:Matte_Black2':NO,'rs5:Exhaust_Chrome1':CH,'rs5:LED4':((.7,)*3,.3,0),'rs5:Int1':((.02,)*3,.75,0),'carbon':NO,'rs5:til':RUB_,'rs5:Matal_Black2':NO}),
 'golf2':dict(front='-Y',L=3.985,pal=1,paint=['carpaint'],glass=['glass','orange_glass','red_glass'],palm=['internal','light_R','disk'],bud=(33000,14000,4500),mat={'rim':((.5,.5,.51),.3,.7),'tire':RUB_,'plasti':((.03,)*3,.6,0)}),
 'golfr':dict(front='+Y',L=4.29,pal=1,paint=['CarPaint'],glass=['windows','glass_light','red_glass','D_glass'],palm=['atlas'],bud=B3,mat={'tire':RUB_,'blue':((.03,.08,.35),.35,0)}),
 'jet84':dict(front='-Y',L=4.385,tex={'vehicle_vw_jetta_INST':0,'vehicle_Wheels_VW_Jetta_INST':4},glass=['Mtavari_Glass_INST'],drop=['-'],bud=(7000,6000,3500)),
 'jetgli':dict(front='+Y',L=4.74,pal=1,paint=['CarPaint'],glass=['Windwos','Glas_Clear','Red_glass','D_glass'],palm=['Atlas','Atlas_Lights'],bud=B3,mat={'tire':RUB_,'Caliper_color':BRK,'disk':AL,'rooof':PN}),
 'passat':dict(front='-Y',L=4.99,pal=1,paint=['CarPaint_AO'],glass=['glass_light','glass','dark_glass'],tex={'tire_Map':6,'ext_texture_Map':8},drop=['map_C_transp'],bud=B3,mat={'white':((.6,)*3,.4,0),'line':((.6,)*3,.4,0),'breaks_map':AL,'metal':AL}),
 'tig':dict(front='-Y',L=4.54,pal=1,paint=['Car_Paint'],glass=['Glass_Light','Windows','D_Glass'],palm=['Map_Atlas','Atlas_Light'],bud=B3,mat={'tyre':RUB_,'CarPaint_2':PN,'roof':PN,'Breaks':AL}),
 'may':dict(front='-Y',L=5.47,glass=['Mphong13SG1','Mphong3SG1','Material.043','Mphong2SG1'],tex={'Mphong11SG1':13},dropo=r'^Plane|HQinterior',bud=B3),
 'expert':dict(front='+Y',L=4.96,paint=['carpaint'],glass=['glass'],bud=B3,mat={'Tire_01_DM':RUB_,'Brakes_01_BM':AL,'black.001':NO,'black.003':NO,'black.002':NO,'dinghyblack':NO,'black':CH}),
 'j5':dict(front='-Y',L=4.76,paint=['Caros'],bud=B3,mat={'Noir':((.016,)*3,.65,0),'Material.011':NO}),
 'dyna':dict(front='-Y',L=6.0,bud=B3,mat={'tire':RUB_,'black':((.014,)*3,.6,0),'Material.003':((.012,)*3,.4,0)}),
 'renc':dict(front='-Y',L=9.5,tex={'Material.034':3,'Material.015':5,'Material.016':4,'Phare':20},bud=(70000,22000,7000)),
 'pcv1':dict(front='-Y',L=5.97,tex={'Material.002':22},bud=(75000,22000,7000),mat={'Wheel':((.014,)*3,.85,0),'M_Rim':((.018,)*3,.35,.5)}),
 'pcv5':dict(front='-Y',L=4.87,tex={'Material.056':29,'Material.058':34},bud=(75000,22000,7000),mat={'Wheel.001':((.014,)*3,.85,0),'M_Rim.001':((.018,)*3,.35,.5),'Material.035':((.02,)*3,.5,0),'MMercedesAMG_G63SUVRewardRecycled_2018Paint_Material.001':((.55,.012,.008),.3,0)}),
 'tipo':dict(front='+Y',L=4.53,flip=1,pal=1,paint=['body'],glass=['r_glass','glass','d_glass','milk_glass'],bud=B3,mat={'tire_mat1':RUB_,'brakes1':AL,'black_matt':NO,'black_shiny':PN,'silver':AL,'silver_d':((.25,)*3,.35,.7),'plate':((.8,)*3,.4,0)}),
 'p3008':dict(front='-Y',L=4.45,paint=['CarPaint_Flip1'],opq=1,glass=['Material.014'],palm=['Material.011'],bud=B3,mat={'Material.phare.001':((.30,.31,.33),.12,.5),'Material.008':RUB_,'wheel.001':RUB_,'rims_black.001':((.30,.30,.31),.3,.7),'Metal_Bling chrome':CH,'Chrome.001':CH,'Material.020':PN,'Material.012':((.75,)*3,.3,0),'Material.007':PN,'Material.021':((.55,.01,.01),.2,0),'Material.lar':((.45,.01,.01),.2,0),'Material.016':((.35,.01,.01),.2,0)}),
 'p106':dict(front='-Y',L=3.68,trim='^F_Emblem$',paint=['carclr'],glass=['glass','flights'],dropo=r'^(Peugeot_106_Underbody|106_|battery|Kit_Rallye|kit_106|F_Windsh|R_Windsh|Peugeot_106_Mirror)',bud=(40000,14000,4500),mat={'chrome':((.5,)*3,.3,.8),'plastics':NO,'black':NO,'-':RUB_,'Material #130':((.6,.6,.6),.15,.4),'Material #131':((.3,.01,.01),.2,0)}),
})
# --- 0.13 : modeles recus le 31/12 ---
def TX(k,m):      # materiaux portant la texture n -> etiquette (n + 100 : decoupe par la transparence, pour les sigles)
    try: I=json.load(open(W+k+'/info.json'))['info']
    except Exception: return {}
    return {n:m[int(d['tx_c'].split('/t')[-1][:-4])] for n,d in I.items() if d.get('tx_c') and int(d['tx_c'].split('/t')[-1][:-4]) in m}
def GL(k,rx):
    try: return [n for n in json.load(open(W+k+'/info.json'))['mats'] if re_.search(rx,n)]
    except Exception: return []
import re as re_
B4=(85000,24000,6000); INT=((.030,.030,.032),.75,0)
WHI=((.78,.78,.76),.18,0)
C.update({
 'gclass':dict(front='+Y',L=4.87,pick='near',side=1,tex=TX('gclass',{29:29,30:30,31:31}),palm=list(TX('gclass',{4:4,2:2})),bud=(75000,24000,7000),mat={n:(((.014,)*3,.85,0) if 'heel' in n or 'ire' in n else NO) for n in GL('gclass','Tire|Wheel_|tire')}),
 'cliors':dict(front='-Y',L=4.09,paint=['body_livery_carbon_damage'],glass=GL('cliors','^glass_|lens_'),tex=TX('cliors',{8:108,15:115,11:11}),bud=B4),
 'superb':dict(front='+Y',L=4.86,paint=['primary'],glass=GL('superb','^glass'),tex=TX('superb',{1:1,2:2,6:6}),palm=list(TX('superb',{0:0,3:3})),plate=['bump_front_ok.8'],drop=GL('superb','enginebay'),bud=B4,mat={'chassis.6':NO,'wheel.0':AL,'wheel.3':CH,'lights.6':CH,'lights.7':CH,'boot_ok.12':CH}),
 'fabia':dict(front='-Y',L=4.11,paint=['M_Carpaint'],glass=['Windwos','e_glass_Red.008','e_glass.006','e_glass_Signature'],tex=TX('fabia',{11:111}),palm=list(TX('fabia',{1:1})),drop=GL('fabia','^Stitch'),bud=B4,mat={'M_tire':RUB_,'M_Flat_black':NO,'e_plastic_Black_gloss.006':PN,'e_wheel_Black_Met':PN,'E_Chrome.012':CH}),
 'symb2':dict(front='-Y',L=4.17,pal=1,paint=['Carro_Pintura'],glass=['Carro_Vidro_R_','PLACK_GLASS'],tex=TX('symb2',{0:0}),bud=B4,mat={'CHASSIS':NO,'Carro_Interno':((.10,)*3,.8,0),'INTERIOR_TELA':((.07,)*3,.85,0),'Carro_Plastico':((.055,)*3,.6,0),'Carro_Roda':((.05,)*3,.5,0),'Carro_Roda_1':AL,'CHROME':CH,'Carro_Cromado':CH,'Carro_Metal_Farol':CH,'Carro_Refletor_Lanterna':((.7,.7,.72),.12,.6),'Carro_Metal_Vermelho':((.45,.01,.01),.12,0),'Carro_Metal_Vermelho_1':((.75,.28,.02),.12,0)}),
 'm800':dict(wo='^rim_rf',front='+Y',L=3.335,paint=['primary.001'],glass=['glass.001'],drop=['Material.001'],tex=TX('m800',{22:22,24:24}),palm=[],bud=(70000,22000,6000)),
 'p208':dict(front='-Y',L=4.055,opq=1,paint=['body'],glass=['d_glass','vd_glass','glass','lights_glass','r_glass'],bud=B4,mat={'interior':INT,'black':NO,'black_matt':((.016,)*3,.62,0),'black_shiny':PN,'tire_mat1':RUB_,'brakes1':AL,'chrome':CH,'silver':AL,'silver_d':((.22,)*3,.3,.75)}),
 'clio5':dict(front='-Y',L=4.05,opq=1,paint=['body'],glass=['d_glass','glass','r_glass'],bud=B4,mat={'interior':INT,'black':NO,'black_matt':((.016,)*3,.62,0),'black_shiny':PN,'tire_mat1':RUB_,'brakes1':AL,'chrome':CH,'silver':AL,'silver_d':((.40,)*3,.25,.8),'d_red':((.30,.01,.01),.2,0),'r_lights':((.5,.01,.01),.2,0),'lights':((.75,)*3,.15,.3),'material':((.10,)*3,.5,0),'copper':((.4,.2,.1),.3,.8),'rs_line':CH}),
 'coaster':dict(front='-Y',L=7.1,glass=['Material.033','Material.034'],tex=TX('coaster',{0:0,5:5,6:6,7:7,2:2,3:3,4:4}),bud=(85000,26000,8000)),
 'scania':dict(wo='^Object_(40|316)$',nax=3,front='-Y',L=13.7,glass=['GL_Glass_25_transparent_3mm','GL_Glass_30_transparent_3mm','GL_Glass_25_transparent_3mm_1','glas_clear','Glass_Covers'],tex=TX('scania',{38:38,9:9,12:12,17:17}),bud=(90000,28000,9000),mat={'GL_Glass_25_transparent_3mm_withOpacityM':PN,'glass_black':PN,'Main_Body_Colur_RAL9016':((.80,.81,.79),.2,0),'paint_white_uni':((.80,)*3,.2,0)}),
 'tract':dict(front='-Y',L=6.35,cour=(2.1,8.12,6.25),dropo=r'^(Cube(\.00[1235679]|\.01[0-5])?|Cylinder(\.0(0[1-9]|10))?|NurbsPath\.001|Text(\.001)?|Object_344)$',wo=r'^Object_5[68]\.00[123]$',tex={'Phare':20},mat={n:WHI for n in('Material.034','Material.015','Material.016','Material.052')},bud=(60000,19000,6000)),
 'trailer':dict(dropo='^__mat_[0-9]',wo='^wheel_L_R',nax=3,front='-Y',L=12.4,tex=TX('trailer',{0:0,2:2,1:1,3:3}),bud=(60000,18000,6000)),
})
def srgb(c): c=np.clip(np.asarray(c,float),0,1); return np.where(c<=.0031308,c*12.92,1.055*c**(1/2.4)-.055)
def lin(c): c=np.asarray(c,float); return np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
def glb(path,surfs,name):
    bin_=b''; acc=[];bv=[];prims=[];mats=[]
    def add(a,typ,ct,target,mm=False):
        nonlocal bin_
        while len(bin_)%4: bin_+=b'\0'
        b=a.tobytes(); bv.append(dict(buffer=0,byteOffset=len(bin_),byteLength=len(b),target=target)); bin_+=b
        d=dict(bufferView=len(bv)-1,componentType=ct,count=len(a),type=typ)
        if mm: d['min']=[float(x) for x in a.min(0)]; d['max']=[float(x) for x in a.max(0)]
        if ct==5121: d['normalized']=True
        acc.append(d); return len(acc)-1
    for s in surfs:
        at=dict(POSITION=add(s['v'].astype('<f4'),'VEC3',5126,34962,True),NORMAL=add(s['n'].astype('<f4'),'VEC3',5126,34962),TEXCOORD_0=add(s['uv'].astype('<f4'),'VEC2',5126,34962),TEXCOORD_1=add(s['uv2'].astype('<f4'),'VEC2',5126,34962),COLOR_0=add(np.clip(s['c']*255+.5,0,255).astype('u1'),'VEC4',5121,34962))
        prims.append(dict(attributes=at,indices=add(s['i'].astype('<u4').reshape(-1),'SCALAR',5125,34963),material=len(mats))); mats.append(dict(name=s['name']))
    while len(bin_)%4: bin_+=b'\0'
    j=dict(asset=dict(version='2.0',generator='dzair-moto'),scene=0,scenes=[dict(nodes=[0])],nodes=[dict(mesh=0,name=name)],meshes=[dict(name=name,primitives=prims)],materials=mats,accessors=acc,bufferViews=bv,buffers=[dict(byteLength=len(bin_))])
    js=json.dumps(j).encode(); js+=b' '*((4-len(js)%4)%4)
    open(path,'wb').write(struct.pack('<III',0x46546C67,2,12+8+len(js)+8+len(bin_))+struct.pack('<II',len(js),0x4E4F534A)+js+struct.pack('<II',len(bin_),0x004E4942)+bin_)
def weld(p,tol):
    q=np.round(p/tol).astype(np.int64); q-=q.min(0); m=q.max(0)+1; h=(q[:,0]*m[1]+q[:,1])*m[2]+q[:,2]
    _,f,inv=np.unique(h,return_index=True,return_inverse=True); return f,inv.reshape(-1)
def turned(V,av,ar):      # tole montee a l'envers : vote par piece d'un seul tenant (aretes parcourues en sens opposes), pas triangle par triangle
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    f,inv=weld(V,3e-4); w=inv.reshape(-1,3); m=len(w); n=len(f); a=np.r_[w[:,0],w[:,1],w[:,2]].astype(np.int64); b=np.r_[w[:,1],w[:,2],w[:,0]].astype(np.int64); t=np.tile(np.arange(m),3)
    k=a*n+b; r=b*n+a; o=np.argsort(k,kind='stable'); i=np.searchsorted(k[o],r); i=np.clip(i,0,len(o)-1); ok=(k[o][i]==r)&(a!=b); _,l=connected_components(coo_matrix((np.ones(ok.sum()),(t[ok],t[o][i][ok])),(m,m)),False)
    A=np.bincount(l,av); B=np.bincount(l,ar); return (B>A*1.5)[l]
def visible(V,gl):
    T=V.reshape(-1,3,3); lo=V.min(0); hi=V.max(0); c=(lo+hi)/2; R=np.linalg.norm(hi-lo)/2; keep=np.zeros(len(T),bool); rng=np.random.default_rng(1); fn=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); av=np.zeros(len(T),np.int32); ar=np.zeros(len(T),np.int32)
    for ps in range(2):
        ids=np.arange(len(T)) if ps==0 else np.where(~gl)[0]
        I=RayMeshIntersector(trimesh.Trimesh(T[ids].reshape(-1,3),np.arange(len(ids)*3).reshape(-1,3),process=False))
        for el in (-4,4,14,28,48,75):
            for az in np.arange(0,360,15 if el<40 else 45)+el:
                a,e=np.radians([az,el]); d=np.array([math.cos(a)*math.cos(e),math.sin(e),math.sin(a)*math.cos(e)]); r=np.cross(d,[0,1,0]); r/=np.linalg.norm(r); u=np.cross(r,d)
                n=170000; o=c+d*R*2+r[None]*rng.uniform(-R,R,(n,1))+u[None]*rng.uniform(-R*.6,R*.6,(n,1))
                h=I.intersects_first(o,np.repeat(-d[None],n,0)); hh=ids[h[h>=0]]; keep[hh]=True; fr=fn[hh]@d>0; np.add.at(av,hh[fr],1); np.add.at(ar,hh[~fr],1)
        if ps==0: outer=keep.copy()
    # voisinage : meme cellule de 2 cm
    cen=T.mean(1); q=np.floor((cen-lo)/.02).astype(np.int64); m=q.max(0)+3; key=(q[:,0]*m[1]+q[:,1])*m[2]+q[:,2]; ks=np.unique(key[keep]); ko=np.unique(key[outer]); return keep|np.isin(key,ks), outer|np.isin(key,ko), turned(V,av,ar)
def pre(V,N,U,M,O,sc,err=.0006):
    q=M.astype(np.int64)*10000+O; o=np.argsort(q,kind='stable'); V=V.reshape(-1,3,3)[o];N=N.reshape(-1,3,3)[o];U=U.reshape(-1,3,2)[o];M=M[o];O=O[o]; q=q[o]; cut=np.r_[0,np.where(np.diff(q))[0]+1,len(q)]; R=[]
    for a,b in zip(cut[:-1],cut[1:]):
        if b-a<800: R.append((V[a:b],N[a:b],U[a:b],M[a:b],O[a:b])); continue
        P=V[a:b].reshape(-1,3); n=N[a:b].reshape(-1,3); u=U[a:b].reshape(-1,2); key=np.c_[np.round(P*sc/1e-4),np.round(n*40),np.round(u*2048)].astype(np.int64); _,f,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); inv=inv.reshape(-1)
        d=np.zeros(len(inv),np.uint32); at=np.c_[n[f],u[f]].astype('f4'); m=mo.simplify_with_attributes(d,inv.astype(np.uint32),(P[f]*sc).astype('f4'),at,np.array([.0008]*3+[.02]*2,'f4'),target_index_count=3,target_error=err,options=mo.SIMPLIFY_ERROR_ABSOLUTE|mo.SIMPLIFY_PRUNE); i=d[:m]; c=m//3
        R.append((P[f][i].reshape(-1,3,3),n[f][i].reshape(-1,3,3),u[f][i].reshape(-1,3,2),np.full(c,M[a]),np.full(c,O[a])))
    return np.concatenate([r[0] for r in R]).reshape(-1,3),np.concatenate([r[1] for r in R]).reshape(-1,3),np.concatenate([r[2] for r in R]).reshape(-1,2),np.concatenate([r[3] for r in R]),np.concatenate([r[4] for r in R])
def run(k):
    cf=C[k]; z=np.load(W+k+'/raw.npz'); inf=json.load(open(W+k+'/info.json')); mats=inf['mats']; I=inf['info']
    V=z['V'].astype(float);N=z['N'].astype(float);U=z['U'].astype(float);M=z['M'];O=z['O']
    f=cf['front']; R={'+Y':np.eye(3),'-Y':np.diag([-1.,-1,1]),'+X':np.array([[0,-1,0],[1,0,0],[0,0,1.]]),'-X':np.array([[0,1,0],[-1,0,0],[0,0,1.]])}[f]
    # R amene l'avant sur +Y ; puis Blender -> Godot (x, z, -y)
    G=np.array([[1,0,0],[0,0,1],[0,-1,0.]])@R; V=V@G.T; N=N@G.T; T=V.reshape(-1,3,3)
    if cf.get('flip'): V=V*[-1,-1,1]; N=N*[-1,-1,1]; T=V.reshape(-1,3,3)
    if len(M)>420000:      # modeles tres lourds : pre-reduction par objet (0,5 mm)
        V,N,U,M,O=pre(V,N,U,M,O,cf['L']/np.ptp(V[:,2])); T=V.reshape(-1,3,3); print('   pre-reduit',len(M))
    def sub(s):
        nonlocal V,N,U,M,O,T
        s3=np.repeat(s,3); V=V[s3];N=N[s3];U=U[s3];M=M[s];O=O[s];T=V.reshape(-1,3,3)
    if cf.get('drop'): sub(~np.isin(M,[mats.index(n) for n in cf['drop']]))
    if cf.get('dropo'):
        import re as _re; sub(~np.isin(O,[i for i,n in enumerate(inf['objs']) if _re.search(cf['dropo'],n)]))
    if cf.get('trim'):      # sigles : on ne garde que ce qui est pose sur la carrosserie (copies flottantes retirees)
        import re as _re; e=np.isin(O,[i for i,n in enumerate(inf['objs']) if _re.search(cf['trim'],n)]); c=T.mean(1); lo=c[~e].min(0)-.02; hi=c[~e].max(0)+.02; sub(~e|((c>lo)&(c<hi)).all(1))
    if cf.get('cour'):      # chassis raccourci : les pieces longues sont resserrees, le pont arriere avance d'un bloc
        a,b,c=cf['cour']; zz=z['V'].astype(float)@G.T; lo=zz.min(0); hi=zz.max(0); e=(hi[2]-lo[2])/9.5; h=(V[:,2]-lo[2])/e; o3=np.repeat(O,3); wr=np.array([bool(re_.search(r'^Object_58',n)) for n in inf['objs']])[o3]; k_=(c-a)/(b-a)
        ax=6.41; h=np.where(wr,h-(ax-(a+(ax-a)*k_)),np.where(h>a,a+(h-a)*k_,h)); V[:,2]=h*e+lo[2]; T=V.reshape(-1,3,3)
    z0=z['V'].reshape(-1,3,3)      # cube par defaut de Blender oublie dans la scene
    for o in range(len(inf['objs'])):
        q=z0[z['O']==o].reshape(-1,3)
        if len(q) and (inf['objs'][o].startswith('Icosphere') or np.abs(q.min(0)+1).max()<1e-3 and np.abs(q.max(0)-1).max()<1e-3): print('   cube retire',inf['objs'][o]); sub(O!=o)
    if cf.get('pick')=='near':      # deux voitures dans le fichier : garde celle dont l'avant va vers -Z
        ox=np.array([T[O==o][:,:,0].mean() if (O==o).any() else 0 for o in range(len(inf['objs']))]); srt=np.sort(ox); gap=np.argmax(np.diff(srt)); cut=(srt[gap]+srt[gap+1])/2; sub(ox[O]>cut if cf.get('side',1)>0 else ox[O]<cut)
    lo=V.min(0);hi=V.max(0)
    # sol parasite / plan : objets tres plats plus larges que le vehicule
    s=cf['L']/(hi[2]-lo[2]); V=(V-[(lo[0]+hi[0])/2,0,(lo[2]+hi[2])/2])*s*[cf.get('sx',1),1,1]; T=V.reshape(-1,3,3); y=np.sort(V[:,1]); V[:,1]-=y[0]; T=V.reshape(-1,3,3)
    print('##',k,'tri',len(M),'taille',np.round(V.max(0)-V.min(0),2))
    isg=np.array([(n in cf.get('glass',[])) or float(I[n]['a'])<.75 and float(I[n]['a'])>.0 and n not in cf.get('tex',{}) and float(I[n]['a'])!=.25 or (float(I[n]['t'])>.5 and not cf.get('pal')) for n in mats])
    if cf.get('pal') or cf.get('opq'): isg=np.array([n in cf['glass'] for n in mats])
    if cf.get('glass') and k in('logan','golf4'): isg=np.array([n in cf['glass'] for n in mats])
    wh=np.zeros(len(M),np.int8); axles=[]
    if cf.get('wo'):
        import re
        if cf['wo'][0]=='@':
            mi=[i for i,n in enumerate(mats) if n==cf['wo'][1:]]; os_=[o for o in range(len(inf['objs'])) if (np.isin(M,mi)&(O==o)).any()]
        else: os_=[o for o,n in enumerate(inf['objs']) if re.search(cf['wo'],n)]
        ws=np.where(np.isin(O,os_))[0]; cen=T[ws].mean(1); mz=(cen[:,2].min()+cen[:,2].max())/2; q=(cen[:,0]>0)*1+(cen[:,2]>mz)*2
        if cf.get('nax'):      # plusieurs essieux
            n_=cf['nax']; ct=np.quantile(cen[:,2],(np.arange(n_)+.5)/n_)
            for _ in range(60): l_=np.abs(cen[:,2][:,None]-ct).argmin(1); ct=np.array([(cen[l_==i,2].min()+cen[l_==i,2].max())/2 if (l_==i).any() else ct[i] for i in range(n_)])
            for i in range(n_):
                for sd in (0,1):
                    w=ws[(l_==i)&((cen[:,0]>0)==bool(sd))]; a=T[w].reshape(-1,3); m=(a.min(0)+a.max(0))/2; wh[w]=1; axles.append(((a[:,1].max()-a[:,1].min())/2,m[2],m[0],0.))
            q=np.full(len(ws),9)
        if cf.get('level'):
            g=[T[ws[q==c]].reshape(-1,3) for c in range(4)]; P=np.array([a[a[:,1].argmin()] for a in g]); A=np.c_[P[:,0],P[:,2],np.ones(4)]; a,b,c0=np.linalg.lstsq(A,P[:,1],rcond=None)[0]; n=np.array([-a,1,-b]); n/=np.linalg.norm(n)
            v=np.cross(n,[0,1,0]); c1=n[1]; K=np.array([[0,-v[2],v[1]],[v[2],0,-v[0]],[-v[1],v[0],0]]); Q=np.eye(3)+K+K@K/(1+c1); V=V@Q.T; N=N@Q.T; V[:,1]-=min(x@Q.T[:,1] for x in P); T=V.reshape(-1,3,3); print('   mis a plat',np.round([a,b],3))
        grp_=[]
        for c in range(4):
            w=ws[q==c]
            if len(w)==0: continue
            a=T[w].reshape(-1,3); m=(a.min(0)+a.max(0))/2; d=a-m; r=np.linalg.norm(d,axis=1); d2=d[r>np.quantile(r,.6)]; ew,ev=np.linalg.eigh(np.cov(d2.T)); ax=ev[:,0]*np.sign(ev[0,0] or 1); an=math.atan2(ax[2],ax[0]); Q=np.array([[math.cos(an),0,math.sin(an)],[0,1,0],[-math.sin(an),0,math.cos(an)]])
            w3=(w[:,None]*3+np.arange(3)).reshape(-1); V[w3]=(V[w3]-m)@Q.T+m; N[w3]=N[w3]@Q.T; a=V[w3]; m=(a.min(0)+a.max(0))/2; R=(a[:,1].max()-a[:,1].min())/2; wh[w]=1; axles.append((R,m[2],m[0],np.degrees(an))); grp_.append(w3)
        for a,b in ((0,1),(2,3)) if len(axles)==4 and not cf.get('nax') else ():      # roues d'un meme essieu alignees
            z_=(axles[a][1]+axles[b][1])/2; x_=(abs(axles[a][2])+abs(axles[b][2]))/2
            for j in (a,b): V[grp_[j],2]+=z_-axles[j][1]; V[grp_[j],0]+=math.copysign(x_,axles[j][2])-axles[j][2]; axles[j]=(axles[j][0],z_,math.copysign(x_,axles[j][2]),axles[j][3])
        T=V.reshape(-1,3,3)
    else:
        from scipy.sparse import coo_matrix
        from scipy.sparse.csgraph import connected_components
        wid=[]; f,inv=weld(V,1e-3); t=inv.reshape(-1,3); n=len(f); _,l=connected_components(coo_matrix((np.ones(len(t)*2),(np.r_[t[:,0],t[:,1]],np.r_[t[:,1],t[:,2]])),(n,n)),False); lv=l[inv]; y=V[:,1]; a0=np.full(l.max()+1,9.); a1=-a0; np.minimum.at(a0,lv,y); np.maximum.at(a1,lv,y)
        for c in np.where((a0<.06)&(a1-a0>.5)&(a1-a0<1.12))[0]:
            P=V[lv==c]
            if np.ptp(P[:,0])>.95 or np.ptp(P[:,2])>1.2 or np.ptp(P[:,2])<.45: continue
            m=(P.min(0)+P.max(0))/2; R=np.ptp(P[:,1])/2; d=P-m; ew,ev=np.linalg.eigh(np.cov(d[np.linalg.norm(d,axis=1)>R*.8].T)); av=ev[:,0]; an=0.
            if abs(av[1])<.12 and abs(av[0])>.6: av=av*np.sign(av[0]); an=math.atan2(av[2],av[0])
            if abs(an)<math.radians(1.5): an=0.
            Q=np.array([[math.cos(an),0,math.sin(an)],[0,1,0],[-math.sin(an),0,math.cos(an)]]); L_=(P-m)@Q.T; w0,w1=L_[:,0].min(),L_[:,0].max()
            if w1-w0>.62 or abs(np.ptp(L_[:,2])-2*R)>.06*R*2: continue
            t3=((V-m)@Q.T).reshape(-1,3,3); r=np.hypot(t3[:,:,1],t3[:,:,2]).max(1); ins=(r<R*1.004)&(t3[:,:,0].min(1)>w0-.09)&(t3[:,:,0].max(1)<w1+.09)&(wh==0)
            if an!=0.: w3=(np.where(ins)[0][:,None]*3+np.arange(3)).reshape(-1); V[w3]=(V[w3]-m)@Q.T+m; N[w3]=N[w3]@Q.T; T=V.reshape(-1,3,3)
            wh[ins]=1; wid.append((np.where(ins)[0][:,None]*3+np.arange(3)).reshape(-1)); axles.append((R,m[2],m[0],np.degrees(an)))
    if not cf.get('wo') and axles:      # roues d'un meme essieu alignees, voiture centree sur ses roues
        for sg in (-1,1):
            I_=[i for i,a in enumerate(axles) if a[1]*sg>0]
            if len(I_)<2: continue
            z_=np.mean([axles[i][1] for i in I_])
            for i in I_:
                q=wid[i]; V[q,2]+=z_-axles[i][1]; axles[i]=(axles[i][0],z_,axles[i][2],axles[i][3])
        xm=(max(a[2] for a in axles)+min(a[2] for a in axles))/2
        if abs(xm)>.004: V[:,0]-=xm; axles=[(a[0],a[1],a[2]-xm,a[3]) for a in axles]; print('   recentre',round(xm,3))
        T=V.reshape(-1,3,3)
    axles=sorted(axles,key=lambda a:a[1]); print('   roues (rayon, z, x, angle retire)',[tuple(round(float(v),2) for v in a) for a in axles],wh.sum())
    keep,outer,inv_=visible(V,isg[M]); print('   visibles',keep.sum(),'/',len(keep),'faces retournees',inv_.sum())
    if inv_.any(): q=np.where(inv_)[0]; i3=(q[:,None]*3+np.array([0,2,1])).reshape(-1); j3=(q[:,None]*3+np.arange(3)).reshape(-1); V[j3]=V[i3]; U[j3]=U[i3]; n_=N[i3]; g_=np.repeat(np.cross(V[j3][1::3]-V[j3][0::3],V[j3][2::3]-V[j3][0::3]),3,0); N[j3]=np.where(((n_*g_).sum(1)<0)[:,None],-n_,n_); T=V.reshape(-1,3,3)
    wh=wh[keep]; outer=outer[keep]; sub(keep)
    np.savez(W+k+'/step.npz',V=V.astype('f4'),N=N.astype('f4'),U=U.astype('f4'),M=M,O=O,isg=isg,wh=wh,outer=outer,ax=np.array([a[:3] for a in axles]))
if __name__=='__main__':
    for k in sys.argv[1:]: run(k)
