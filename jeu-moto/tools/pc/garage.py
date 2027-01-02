# Garage du jeu : salle modelisee, depliee, puis eclairee par Cycles (lumiere directe et rebonds) dans une seule texture.
# Repere du jeu : x a droite, y en haut, z vers le mur du fond ; la porte est a -z. Sorties : models/garage.glb, assets/garage_lum.exr
# usage : python3 garage.py [echantillons] [taille] [apercu]
import bpy,bmesh,sys,os,math,struct
import numpy as np
from mathutils import Vector,Matrix
ICI=os.path.dirname(os.path.abspath(__file__)); R=os.path.join(ICI,'..','..')
ECH=int(sys.argv[1]) if len(sys.argv)>1 else 96; TAILLE=int(sys.argv[2]) if len(sys.argv)>2 else 2048; APERCU='apercu' in sys.argv
X,Z,H=9.0,7.5,4.7; TAU=2*math.pi
bpy.ops.wm.read_factory_settings(use_empty=True); S=bpy.context.scene; S.render.engine='CYCLES'; S.cycles.device='CPU'
G=lambda x,y,z:(x,-z,y)      # jeu -> Blender
#        couleur (lineaire), rugosite, metal, emission (couleur, force)
M={'sol':((.105,.108,.115),.16,0,None),'beton':((.30,.30,.305),.80,0,None),'noir':((.018,.019,.022),.55,0,None),'panneau':((.040,.042,.048),.42,.0,None),'bois':((.34,.185,.085),.48,0,None),'plan':((.42,.25,.12),.38,0,None),'alu':((.56,.57,.59),.28,1,None),'acier':((.20,.205,.215),.35,1,None),'laque':((.022,.023,.026),.14,0,None),'rouge':((.46,.016,.014),.20,0,None),
 'gomme':((.016,.016,.017),.82,0,None),'plafond':((.020,.021,.024),.85,0,None),'verre':((.02,.025,.03),.05,0,None),'trait':((.62,.78,.16),.45,0,None),'bleu':((.015,.06,.26),.28,0,None),'blanc':((.70,.70,.69),.30,0,None),'bronze':((.33,.17,.06),.25,1,None),'or':((.72,.46,.14),.22,1,None),'cuir':((.10,.045,.022),.50,0,None),
 'led':((0,0,0),.5,0,((.93,.97,1.),26.)),'chaud':((0,0,0),.5,0,((1.,.60,.26),15.)),'citron':((0,0,0),.5,0,((.76,1.,.20),7.)),'neon':((0,0,0),.5,0,((1.,.90,.78),16.)),'neon2':((0,0,0),.5,0,((1.,.42,.07),20.)),'vue':((0,0,0),.5,0,((.50,.56,.78),.55))}
MB={}
for n,(c,ro,me,em) in M.items():
    m=bpy.data.materials.new(n); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(*c,1); b.inputs['Roughness'].default_value=ro; b.inputs['Metallic'].default_value=me
    if em: b.inputs['Emission Color'].default_value=(*em[0],1); b.inputs['Emission Strength'].default_value=em[1]
    MB[n]=m
OB=[]
DENSE=[0]
class dense:      # tout ce qui est modele dans ce bloc est eclaire par sommet
    def __enter__(s): DENSE[0]+=1
    def __exit__(s,*a): DENSE[0]-=1
def pose(me,mat,nom='p'):
    o=bpy.data.objects.new(nom,me); S.collection.objects.link(o); me.materials.append(MB[mat]); OB.append(o); o['f']='e' if M[mat][3] else 'v' if DENSE[0] else 'l'; return o
def boite(mat,c,d,bi=.008,ry=0.,rx=0.,seg=2):      # centre et dimensions dans le repere du jeu ; aretes chanfreinees
    b=bmesh.new(); bmesh.ops.create_cube(b,size=1.); bmesh.ops.scale(b,vec=(d[0],d[2],d[1]),verts=b.verts)
    k=min(bi,min(d)*.45)
    if k>.0008: bmesh.ops.bevel(b,geom=list(b.edges),offset=k,segments=seg,profile=.5,affect='EDGES')
    for f in b.faces: f.smooth=False
    bmesh.ops.transform(b,matrix=Matrix.Translation(G(*c))@Matrix.Rotation(-ry,4,'Z')@Matrix.Rotation(rx,4,'X'),verts=b.verts); me=bpy.data.meshes.new('b'); b.to_mesh(me); b.free(); return pose(me,mat)
def quad(mat,pts):      # face vue du cote ou les points tournent dans le sens direct
    me=bpy.data.meshes.new('q'); me.from_pydata([G(*p) for p in pts],[],[tuple(range(len(pts)))]); return pose(me,mat)
def grille(mat,o,u,v,nu,nv):      # grand plan decoupe : meilleur depliage et normales planes
    o,u,v=map(np.array,(o,u,v)); P=[];F=[]
    for j in range(nv+1):
        for i in range(nu+1): P.append(G(*(o+u*i/nu+v*j/nv)))
    for j in range(nv):
        for i in range(nu): a=j*(nu+1)+i; F.append((a,a+1,a+nu+2,a+nu+1))
    me=bpy.data.meshes.new('g'); me.from_pydata(P,[],F); return pose(me,mat)
def tour(mat,prof,c,axe='y',n=28,lisse=True):      # solide de revolution : [(hauteur, rayon)]
    P=[];F=[]
    for h,r in prof:
        for i in range(n): a=TAU*i/n; P.append((r*math.cos(a),h,r*math.sin(a)))
    for j in range(len(prof)-1):
        for i in range(n): a=j*n+i; b_=j*n+(i+1)%n; F.append((a,b_,b_+n,a+n))
    for j in (0,len(prof)-1):
        if prof[j][1]>1e-4: F.append(tuple(range(j*n,j*n+n)) if j==0 else tuple(reversed(range(j*n,j*n+n))))
    Q=[]
    for p in P:
        p={'y':p,'x':(p[1],p[0],p[2]),'z':(p[0],p[2],p[1])}[axe]; Q.append(G(p[0]+c[0],p[1]+c[1],p[2]+c[2]))
    me=bpy.data.meshes.new('t'); me.from_pydata(Q,[],F); me.validate(); b=bmesh.new(); b.from_mesh(me); bmesh.ops.remove_doubles(b,verts=b.verts,dist=1e-5); bmesh.ops.recalc_face_normals(b,faces=b.faces); b.to_mesh(me); b.free()
    for f in me.polygons: f.use_smooth=lisse and len(f.vertices)==4
    o=pose(me,mat); 
    if lisse: me.set_sharp_from_angle(angle=math.radians(38))
    return o
def barre(mat,a,b,r,n=12): # cylindre entre deux points
    a=np.array(a,'f8'); b=np.array(b,'f8'); d=b-a; L=np.linalg.norm(d); q=Vector((d[0],-d[2],d[1])).normalized(); m=bmesh.new(); bmesh.ops.create_cone(m,cap_ends=True,segments=n,radius1=r,radius2=r,depth=L); bmesh.ops.transform(m,matrix=Matrix.Translation(G(*((a+b)/2)))@q.to_track_quat('Z','Y').to_matrix().to_4x4(),verts=m.verts); me=bpy.data.meshes.new('c'); m.to_mesh(me); m.free()
    for f in me.polygons: f.use_smooth=len(f.vertices)==4
    me.set_sharp_from_angle(angle=math.radians(40)); return pose(me,mat)
def texte(mat,t,c,taille,prof=.03,demi=True):
    cu=bpy.data.curves.new('t','FONT'); cu.body=t; cu.font=bpy.data.fonts.load(os.path.join(R,'assets','Tajawal-Bold.ttf')); cu.size=taille; cu.extrude=prof; cu.bevel_depth=.006; cu.bevel_resolution=1; cu.align_x='CENTER'; cu.align_y='CENTER'; cu.resolution_u=5
    o=bpy.data.objects.new('t',cu); S.collection.objects.link(o); dg=bpy.context.evaluated_depsgraph_get(); me=bpy.data.meshes.new_from_object(o.evaluated_get(dg)); bpy.data.objects.remove(o); me.materials.clear()
    me.transform(Matrix.Translation(G(*c))@Matrix.Rotation(math.radians(90),4,'X') if demi else Matrix.Translation(G(*c))@Matrix.Rotation(math.pi,4,'Z')@Matrix.Rotation(math.radians(90),4,'X')); return pose(me,mat)
# ---------------------------------------------------------------- salle
def salle():
    grille('sol',(-X,0,Z),(2*X,0,0),(0,0,-2*Z),12,10)
    grille('plafond',(-X,H,-Z),(2*X,0,0),(0,0,2*Z),6,5)
    # murs : beton clair en haut, soubassement laque, joints creux verticaux tous les 1,5 m
    grille('beton',(-X,0,Z),(0,0,-2*Z),(0,H,0),10,4)      # gauche
    # droite : mur avec baie vitree z de -6.2 a 3.0, y de 0.62 a 3.55
    z0,z1,y0,y1=-6.2,3.0,.62,3.55
    for o,u,v in [((X,0,-Z),(0,0,2*Z),(0,y0,0)),((X,y1,-Z),(0,0,2*Z),(0,H-y1,0)),((X,y0,-Z),(0,0,z0+Z),(0,y1-y0,0)),((X,y0,z1),(0,0,Z-z1),(0,y1-y0,0))]: grille('beton',o,u,v,8,2)
    for a,b in [(y0,1),(y1,-1)]: grille('noir',(X,a,z0) if b>0 else (X+.35,a,z0),(.35*b,0,0),(0,0,z1-z0),1,6)
    for a in (z0,z1): grille('noir',(X,y0,a),(.35,0,0),(0,y1-y0,0),1,2)
    n=6
    for i in range(n+1): boite('noir',(X+.16,(y0+y1)/2,z0+(z1-z0)*i/n),(.10,y1-y0,.055),.006)
    for y in (y0+.03,y1-.03): boite('noir',(X+.16,y,(z0+z1)/2),(.10,.06,z1-z0),.006)
    boite('plan',(X-.24,y0-.03,(z0+z1)/2),(.52,.06,z1-z0+.30),.012)      # banquette de bois sous la baie
    boite('chaud',(X-.10,y0-.085,(z0+z1)/2),(.03,.018,z1-z0),.002)
    # fond
    grille('beton',(-X,0,Z),(0,H,0),(2*X,0,0),4,12)
    # facade de la porte, ouverture 4,6 x 3,4
    for o,u,v in [((-X,0,-Z),(X-2.3,0,0),(0,H,0)),((2.3,0,-Z),(X-2.3,0,0),(0,H,0)),((-2.3,3.4,-Z),(4.6,0,0),(0,H-3.4,0))]: grille('beton',o,u,v,5,4)
    for s in (-1,1): boite('noir',(2.40*s,1.72,-Z+.09),(.20,3.44,.18),.01); boite('citron',(2.525*s,1.72,-Z+.13),(.018,3.30,.03),.002)
    boite('noir',(0,3.62,-Z+.26),(5.0,.44,.52),.02)
    # soubassement laque
    for c,d in [((-X+.03,.50,0),(.06,1.0,2*Z)),((X-.03,.27,0),(.06,.54,2*Z)),((-5.75,.50,-Z+.03),(6.5,1.0,.06)),((5.75,.50,-Z+.03),(6.5,1.0,.06))]: boite('laque',c,d,.01)
    for c,d in [((-X+.045,1.02,0),(.05,.022,2*Z)),((-5.75,1.02,-Z+.045),(6.5,.022,.05)),((5.75,1.02,-Z+.045),(6.5,.022,.05))]: boite('alu',c,d,.003)
    for s in (-1,1):      # panneaux de part et d'autre de la porte
        for i in range(4): boite('panneau',(s*(3.25+i*1.5),2.72,-Z+.035),(1.44,3.0,.05),.012)
def plafond():
    for z in np.linspace(-6.2,6.2,6): boite('noir',(0,H-.14,z),(2*X,.28,.15),.012)
    for s in (-1,1):      # gaines rondes, colliers
        tour('acier',[(-7.3,.0001),(-7.3,.20),(7.3,.20),(7.3,.0001)],(s*7.1,H-.52,0),'z',32)
        for z in np.arange(-6.6,7,1.65): tour('alu',[(-.02,.204),(-.02,.216),(.02,.216),(.02,.204)],(s*7.1,H-.52,z),'z',32); barre('noir',(s*7.1,H-.32,z),(s*7.1,H-.02,z),.006,6)
    # nid d'abeilles lumineux : chaque arete une seule fois
    r=.98; E=set(); w=math.sqrt(3)*r
    for i in range(-2,3):
        for j in range(-2,3):
            cx=w*(i+.5*(j&1)); cz=1.5*r*j
            if abs(cx)>4.4 or abs(cz)>4.0: continue
            V=[(round(cx+r*math.sin(TAU*k/6),3),round(cz+r*math.cos(TAU*k/6),3)) for k in range(6)]
            for k in range(6): E.add(tuple(sorted((V[k],V[(k+1)%6]))))
    for a,b in E:
        A=np.array([a[0],0,a[1]]); B=np.array([b[0],0,b[1]]); d=(B-A)/np.linalg.norm(B-A); L=np.linalg.norm(B-A)-.05; c=(A+B)/2; ang=math.atan2(d[2],d[0])
        boite('led',(c[0],4.085,c[2]),(L,.022,.034),.004,ang,0,1); boite('noir',(c[0],4.118,c[2]),(L+.03,.042,.050),.006,ang,0,1)
    for p in {q for e in E for q in e}: tour('noir',[(4.10,.0001),(4.10,.036),(4.142,.036),(4.142,.0001)],(p[0],0,p[1]),'y',12)
    for p in [(-3.4,-2.94),(3.4,-2.94),(-3.4,2.94),(3.4,2.94),(0,0.98),(0,-.98)]: barre('noir',(p[0],4.14,p[1]),(p[0],H,p[1]),.004,6)
def jante_mur(nom,mat,c,s):
    import importlib.util; global JB
    V,N,C,I=JB[nom]; T=I.reshape(-1,3); me=bpy.data.meshes.new('j'); P=np.stack([V[:,2]*s+c[0],V[:,1]*s+c[1],c[2]-(V[:,0]+.9)*s*.82],1); me.from_pydata([G(*p) for p in P.astype(float)],[],[tuple(t) for t in T.tolist()]); me.polygons.foreach_set('use_smooth',[True]*len(T)); nn=np.stack([N[:,2],N[:,1],-N[:,0]/.82],1); nn/=np.linalg.norm(nn,axis=1,keepdims=True); o=pose(me,mat); me.materials.append(MB['alu']); me.materials.append(MB['noir']); me.polygons.foreach_set('material_index',np.where(np.isin(C[T[:,0]],(1,3)),1,np.where(np.isin(C[T[:,0]],(2,4)),2,0)).astype(np.int32)); me.normals_split_custom_set_from_vertices([G(*x) for x in nn.astype(float)]); return o
def pneu(c,r=.315,l=.205,axe='y'):
    p=[(-l/2+.01,.60*r),(-l/2,.68*r),(-l/2-.004,.84*r),(-l/2+.012,.95*r),(-l/2+.030,.985*r),(-.036,r),(-.034,.97*r),(-.024,.97*r),(-.022,r),(.022,r),(.024,.97*r),(.034,.97*r),(.036,r),(l/2-.030,.985*r),(l/2-.012,.95*r),(l/2+.004,.84*r),(l/2,.68*r),(l/2-.01,.60*r),(l/2-.02,.575*r),(-l/2+.02,.575*r),(-l/2+.01,.60*r)]
    return tour('gomme',p,c,axe,40)
def fond():
    zf=Z-.02
    # lames de bois verticales derriere l'enseigne
    boite('noir',(0,2.55,zf-.02),(7.0,3.3,.04),.004)
    for i in range(47): boite('bois',(-3.45+i*.15,2.55,zf-.075),(.088,3.26,.07),.006,0,0,1)
    for s in (-1,1): boite('chaud',(3.56*s,2.55,zf-.05),(.02,3.26,.03),.002)
    texte('neon','DZAIR',(1.52,2.95,zf-.20),1.22,.034,False); texte('neon2','MOTO',(-1.62,2.95,zf-.20),1.22,.034,False)
    boite('noir',(0,1.86,zf-.125),(3.5,.36,.03),.006); texte('citron','GARAGE 03  ·  ALGER',(0,1.87,zf-.150),.25,.006,False)
    # meuble bas sur toute la largeur : caissons laques, tiroirs rouges au centre, plan de bois
    boite('noir',(0,.05,zf-.33),(17.0,.10,.54),.004); boite('plan',(0,.935,zf-.36),(17.2,.05,.74),.010)
    for i in range(17):
        x=-8+i; roug=5<=i<=11; n=4 if i%3!=1 else 2
        for k in range(n):
            h=.80/n; y=.11+h*(k+.5); boite('rouge' if roug else 'laque',(x,y,zf-.655),(.985,h-.012,.035),.006); boite('alu',(x,y+h*.5-.045,zf-.685),(.62,.014,.024),.004)
        boite('panneau',(x,.51,zf-.33),(.99,.80,.60),.003)
    boite('chaud',(0,.895,zf-.69),(17.0,.012,.016),.001)
    # mur des jantes, a gauche de l'enseigne (x positif vu de la porte)
    for s,x0 in ((1,6.25),(-1,-6.25)): boite('panneau',(x0,2.55,zf-.03),(4.9,3.3,.06),.014)
    L=[('sport','blanc'),('course','bronze'),('igrek','alu'),('turbine','laque'),('fond','or'),('multi','acier'),('course','rouge'),('sport','acier')]
    for i,(n,m) in enumerate(L):
        x=8.05-(i%4)*1.20; y=3.28-(i//4)*1.14; jante_mur(n,m,(x,y,zf-.10),.44); barre('alu',(x,y,zf-.06),(x,y,zf-.20),.03)
    for y in (4.10,1.46): boite('chaud',(6.25,y,zf-.085),(4.7,.018,.028),.002); boite('noir',(6.25,y+(.022 if y>3 else -.022),zf-.10),(4.74,.026,.07),.004)
    # panneau d'outils, a droite
    x0=-6.25
    for y in (4.10,): boite('chaud',(x0,y,zf-.085),(4.7,.018,.028),.002); boite('noir',(x0,y+.022,zf-.10),(4.74,.026,.07),.004)
    boite('acier',(x0,2.06,zf-.075),(4.5,1.50,.02),.004)
    for i in range(14):      # cles plates, de la plus grande a la plus petite
        h=.50-.021*i; x=x0+2.05-i*.155; yb=2.68; boite('alu',(x,yb-h/2,zf-.10),(.026-.0007*i,h-.06,.010),.003,0,0,1); tour('alu',[(-.006,.0001),(-.006,.030-.0009*i),(.006,.030-.0009*i),(.006,.0001)],(x,yb,zf-.10),'z',14); tour('acier',[(-.0065,.0001),(-.0065,.015),(.0065,.015),(.0065,.0001)],(x,yb,zf-.1012),'z',10)
        for s in (-1,1): boite('alu',(x+s*.016,yb-h+.018,zf-.10),(.012,.040,.010),.003,0,0,1)
        boite('alu',(x,yb-h+.042,zf-.10),(.040,.024,.010),.004,0,0,1)
    for i in range(9):      # tournevis
        x=x0+2.02-i*.14; m='rouge' if i%3 else 'bleu'; tour(m,[(0,.0001),(0,.012),(.012,.017),(.09,.017),(.105,.010),(.105,.0001)],(x,1.92,zf-.115),'y',12); barre('alu',(x,1.93,zf-.115),(x,1.93-.13-.012*(i%4),zf-.115),.0045,8)
    for i in range(3): x=x0+.55-i*.34; barre('plan',(x,1.52,zf-.115),(x,1.90,zf-.115),.013,10); tour('acier',[(-.06,.0001),(-.06,.020),(-.02,.022),(.03,.016),(.06,.012),(.06,.0001)],(x,1.90,zf-.115),'x',14)
    for i in range(7): tour('alu',[(-.018,.0001),(-.018,.040-.003*i),(.018,.040-.003*i),(.018,.0001)],(x0-.75-i*.115,1.90,zf-.11),'z',16)
    boite('noir',(x0,3.00,zf-.20),(4.5,.035,.34),.006); boite('noir',(x0,3.52,zf-.20),(4.5,.035,.34),.006); boite('chaud',(x0,2.975,zf-.09),(4.4,.010,.016),.001); boite('chaud',(x0,3.495,zf-.09),(4.4,.010,.016),.001)
    # casques sur les etageres
    bpy.ops.wm.obj_import(filepath=os.path.join(R,'assets','pi_helmet.obj')); hs=bpy.context.selected_objects[0]; bpy.ops.wm.obj_import(filepath=os.path.join(R,'assets','pi_visor.obj')); vs=bpy.context.selected_objects[0]
    for o in (hs,vs): o.data.transform(o.matrix_world); o.matrix_world=Matrix.Identity(4); o.data.materials.clear()
    for i,m in enumerate(['rouge','blanc','bleu','laque','or','acier','blanc','rouge']):
        x=x0+1.72-(i%4)*1.14; y=3.19+(i//4)*.52; T=Matrix.Translation(G(x,y,zf-.22))@Matrix.Rotation(math.pi+.35*math.sin(i*2.3),4,'Z')
        for o,mm in ((hs,m),(vs,'verre')): me=o.data.copy(); me.transform(T); pose(me,mm)
    for o in (hs,vs): bpy.data.objects.remove(o)
    # sur le plan : etau, boites, bidons
    boite('bleu',(-4.3,1.03,zf-.42),(.16,.10,.26),.012); boite('acier',(-4.3,1.11,zf-.55),(.20,.10,.05),.008); boite('acier',(-4.3,1.11,zf-.42),(.20,.10,.05),.008); barre('alu',(-4.3,1.06,zf-.62),(-4.3,1.06,zf-.40),.012); barre('alu',(-4.42,1.06,zf-.66),(-4.18,1.06,zf-.66),.008)
    for i,(m,x) in enumerate([('rouge',-7.4),('bleu',-7.1),('or',-6.82),('blanc',-6.56)]): tour(m,[(0,.0001),(0,.075),(.004,.078),(.20,.078),(.215,.060),(.235,.030),(.262,.030),(.262,.0001)],(x,.96,zf-.34+.05*(i%2)),'y',20)
    for i in range(3): boite(['rouge','noir','acier'][i],(5.1+i*.62,1.05,zf-.36),(.46,.17,.24),.014); barre('alu',(4.98+i*.62,1.16,zf-.36),(5.22+i*.62,1.16,zf-.36),.010)
def gauche():
    # estrade des motos, bord lumineux ; trois cadres de lumiere au mur
    boite('panneau',(-7.15,.045,.35),(3.5,.09,9.9),.014); boite('citron',(-5.39,.040,.35),(.014,.020,9.8),.002)
    for z in (3.3,.4,-2.6):
        boite('noir',(-X+.05,2.35,z),(.08,2.6,2.3),.01)
        for s in (-1,1): boite('led',(-X+.115,2.35,z+s*1.10),(.030,2.42,.030),.004)
        boite('led',(-X+.115,3.575,z),(.030,.030,2.23),.004); boite('led',(-X+.115,1.125,z),(.030,.030,2.23),.004)
        b=texte('acier','0%d'%(1+[3.3,.4,-2.6].index(z)),(0,0,0),1.25,.012); b.data.transform(Matrix.Translation(G(-X+.105,2.72,z))@Matrix.Rotation(math.radians(90),4,'Z')); boite('citron',(-X+.10,2.06,z),(.012,.012,.9),.002)
    # pont a ciseaux : socle, bras croises, deux chemins de roulement ; la voiture est posee par le jeu a 1,02 m
    for s in (-1,1):
        x=7.0+s*.66; boite('noir',(x,.035,.4),(.56,.07,3.1),.012); boite('rouge',(x,.975,.4),(.52,.085,3.5),.012); boite('acier',(x,1.022,.4),(.46,.012,3.4),.003)
        for d in (-1,1):
            for k in (-.17,.17): boite('rouge',(x+k+d*.035,.50,.4),(.045,.11,2.34),.008,0.,d*.375)
        for z in (-.69,1.49): barre('alu',(x-.24,.085,z),(x+.24,.085,z),.028); barre('alu',(x-.24,.915,z),(x+.24,.915,z),.028)
        barre('alu',(x-.24,.50,.4),(x+.24,.50,.4),.030); barre('acier',(x,.10,-.35),(x,.62,.55),.030); barre('alu',(x,.55,.43),(x,.82,.90),.018)
        for z in (-1.30,2.10): boite('citron',(x,.975,z),(.50,.05,.012),.002)
    boite('laque',(5.75,.55,3.0),(.34,1.10,.26),.02); boite('verre',(5.75,.92,2.865),(.22,.14,.01),.004); 
    for i,m in enumerate(('citron','rouge','acier')): tour(m,[(0,.0001),(0,.022),(.012,.022),(.016,.018),(.016,.0001)],(5.67+i*.08,.74,2.852),'z',16)
    # pneus en pile dans l'angle de la porte, compresseur
    for i in range(4): pneu((-7.9,.105+i*.212,-6.5))
    for i in range(3): pneu((-7.15,.105+i*.212,-6.65))
    for i in range(4): pneu((7.9,.105+i*.212,-6.75))
    for i in range(3): pneu((7.1,.105+i*.212,-6.85))
    tour('rouge',[(-.52,.0001),(-.52,.10),(-.49,.17),(-.44,.20),(.44,.20),(.49,.17),(.52,.10),(.52,.0001)],(-5.4,.34,-6.85),'x',28); boite('acier',(-5.35,.66,-6.85),(.46,.24,.26),.02); tour('noir',[(-.03,.0001),(-.03,.15),(.03,.15),(.03,.0001)],(-5.72,.68,-6.99),'z',24)
    for s in (-1,1): tour('noir',[(-.025,.0001),(-.025,.10),(.025,.10),(.025,.0001)],(-5.05,.10,-6.85+s*.20),'z',20)
def traits():
    for s in (-1,1): boite('trait',(2.25*s,.0006,-5.1),(.06,.0012,4.4),0)
    for i in range(7):
        x=-1.8+i*.6; quad('trait',[(x-.22,.0012,-7.18),(x+.02,.0012,-7.18),(x+.22,.0012,-6.94),(x-.02,.0012,-6.94)])
def dehors():
    a=[]; n=24      # fond courbe derriere la baie : la ville au crepuscule
    for i in range(n+1): t=(i/n-.5)*1.9; a.append((X+.6+9*math.cos(t)-9*math.cos(.95)+1.5,-1.6-9*math.sin(t)))
    P=[];F=[]
    for x,z in a: P+= [G(x,-1.9,z),G(x,5.1,z)]
    for i in range(n): F.append((2*i,2*i+1,2*i+3,2*i+2))
    me=bpy.data.meshes.new('v'); me.from_pydata(P,[],F); o=pose(me,'vue','vue'); return o
def jantes_legeres():
    import importlib.util; sp=importlib.util.spec_from_file_location('jantes',os.path.join(ICI,'jantes.py')); m=importlib.util.module_from_spec(sp); sp.loader.exec_module(m); o={}
    for q in m.MOD: V,N,C,A,I=m.assemble(m.modele(*q,cible=3000)); o[q[0]]=(V,N,C,I)
    return o
JB=jantes_legeres(); salle(); plafond(); fond(); gauche(); traits(); vue=dehors()
# volumes provisoires : motos garees, voiture sur le pont, volet ferme ; ils assombrissent ce qui est dessous
PR=[]
def faux(loc,sc,rot=0.,cube=False):
    if cube: bpy.ops.mesh.primitive_cube_add(size=2,location=G(*loc))
    else: bpy.ops.mesh.primitive_uv_sphere_add(segments=16,ring_count=8,location=G(*loc))
    o=bpy.context.object; o.scale=sc; o.rotation_euler=(0,0,rot); o.data.materials.append(MB['panneau']); PR.append(o)
for i in range(6): faux((-7.15,.60,-3.75+1.65*i),(.20,.78,.40),math.radians(112))
faux((7.0,1.72,.4),(.86,2.05,.50),0.,True); faux((0,1.7,-Z+.05),(2.3,.03,1.7),0.,True)
OB.remove(vue); import collections
for o in OB:
    me=o.data; d=sorted((max(v.co[k] for v in me.vertices)-min(v.co[k] for v in me.vertices)) for k in range(3))
    if o['f']=='l' and (d[2]<.75 or len(me.vertices)/max(1e-6,sum(p.area for p in me.polygons))>700): o['f']='v'
FA={}; FL={f:[o for o in OB if o['f']==f] for f in 'lve'}
for f in 'lve':
    bpy.ops.object.select_all(action='DESELECT'); L=FL[f]; nl=len(L)
    for o in L: o.select_set(True)
    bpy.context.view_layer.objects.active=L[0]; bpy.ops.object.join(); q=bpy.context.object; q.name=f; FA[f]=q
    print(f,'objets',nl,'triangles',sum(len(p.vertices)-2 for p in q.data.polygons),flush=True)
w=bpy.data.worlds.new('w'); S.world=w; w.use_nodes=True; BG=w.node_tree.nodes['Background']; BG.inputs[0].default_value=(.10,.13,.26,1); BG.inputs[1].default_value=.6
S.cycles.use_denoising=True; S.render.use_persistent_data=True
if APERCU:
    c=bpy.data.cameras.new('c'); c.lens=19; co=bpy.data.objects.new('c',c); S.collection.objects.link(co); S.camera=co; S.cycles.samples=40; S.render.resolution_x=1280; S.render.resolution_y=640; S.view_settings.view_transform='AgX'; S.view_settings.exposure=-.6
    for n,p,l in [('a',(3.6,1.5,-6.6),(-1.2,1.5,3.)),('b',(-4.5,1.7,-6.4),(3.5,1.4,2.)),('c',(5.0,1.6,5.2),(-3.5,1.2,-4.)),('d',(1.0,1.5,-4.5),(7.,1.2,2.))]:
        if not any(x.startswith('vue=') for x in sys.argv) or 'vue='+n in sys.argv:
            co.location=G(*p); d=Vector(G(*l))-co.location; co.rotation_euler=d.to_track_quat('-Z','Y').to_euler(); S.render.filepath=f'/tmp/gq/ap_{n}.png'; bpy.ops.render.render(write_still=True); print('vue',n,flush=True)
    sys.exit()
# ---------------------------------------------------------------- calcul de la lumiere
import time; T0=time.time(); dire=lambda *a:print('%4d s'%(time.time()-T0),*a,flush=True)
Q=FA['l']; me=Q.data
while me.uv_layers: me.uv_layers.remove(me.uv_layers[0])
me.uv_layers.new(name='lum'); bpy.ops.object.select_all(action='DESELECT'); Q.select_set(True); bpy.context.view_layer.objects.active=Q
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(60),island_margin=0.0,area_weight=0.0,correct_aspect=False,scale_to_bounds=False); bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.average_islands_scale(); dire('ilots')
bpy.ops.uv.pack_islands(rotate=True,margin_method='FRACTION',margin=1.5/TAILLE,shape_method='AABB'); bpy.ops.object.mode_set(mode='OBJECT'); dire('depliage')
for n,(c,ro,mt,em) in M.items(): b=MB[n].node_tree.nodes['Principled BSDF']; b.inputs['Metallic'].default_value=0.; b.inputs['Base Color'].default_value=(*[x*(.75 if mt else 1) for x in c],1); b.inputs['Specular IOR Level'].default_value=.2      # un metal n'a pas de lumiere diffuse a garder : il est traite comme une matiere claire
V=FA['v'].data
def cible(img):
    for m in MB.values():
        nt=m.node_tree; n=nt.nodes.get('bk') or nt.nodes.new('ShaderNodeTexImage'); n.name='bk'; n.image=img; nt.nodes.active=n; n.select=True
def allume(G_):      # familles de lampes
    for n,(c,ro,mt,em) in M.items():
        if em: MB[n].node_tree.nodes['Principled BSDF'].inputs['Emission Strength'].default_value=em[1] if n in G_ else 0.
    BG.inputs[1].default_value=.6 if 'vue' in G_ else 0.
def debruite(px):
    """debruiteur d'Intel livre avec Blender, par le compositeur"""
    im=bpy.data.images.new('e',px.shape[1],px.shape[0],float_buffer=True,alpha=False); im.colorspace_settings.name='Linear Rec.709'; q=np.ones((*px.shape[:2],4),'f4'); q[...,:3]=px; im.pixels.foreach_set(q.ravel()); im.update()
    s2=bpy.data.scenes.new('c'); s2.render.resolution_x=px.shape[1]; s2.render.resolution_y=px.shape[0]; s2.render.resolution_percentage=100; g=bpy.data.node_groups.new('cg','CompositorNodeTree'); s2.compositing_node_group=g; g.interface.new_socket('Image',in_out='OUTPUT',socket_type='NodeSocketColor')
    a=g.nodes.new('CompositorNodeImage'); a.image=im; d=g.nodes.new('CompositorNodeDenoise'); o=g.nodes.new('NodeGroupOutput'); g.links.new(a.outputs[0],d.inputs[0]); g.links.new(d.outputs[0],o.inputs[0])
    s2.render.image_settings.file_format='OPEN_EXR'; s2.render.image_settings.color_depth='32'; s2.render.filepath='/tmp/gq/_db.exr'; s2.camera=None; bpy.ops.render.render(scene=s2.name,write_still=True); r=bpy.data.images.load('/tmp/gq/_db.exr',check_existing=False); z=np.zeros(px.shape[0]*px.shape[1]*r.channels,'f4'); r.pixels.foreach_get(z); z=z.reshape(px.shape[0],px.shape[1],-1)[...,:3]; bpy.data.scenes.remove(s2); return z
bk=S.render.bake; bk.use_pass_direct=True; bk.use_pass_indirect=True; bk.use_pass_color=False; S.cycles.samples=ECH; S.cycles.max_bounces=5; S.cycles.diffuse_bounces=4; S.cycles.sample_clamp_indirect=8.
TEX={}; COL={}
def lisse(c):      # les coins d'un meme sommet et d'une meme normale partagent leur lumiere : autant d'echantillons en plus
    lv=np.zeros(len(V.loops),'i4'); V.loops.foreach_get('vertex_index',lv); n=np.zeros(len(V.loops)*3,'f4'); V.corner_normals.foreach_get('vector',n); k=np.concatenate([lv[:,None],np.round(n.reshape(-1,3)*20).astype('i4')],1); _,inv=np.unique(k,axis=0,return_inverse=True); inv=inv.ravel(); q=np.bincount(inv); return np.stack([np.bincount(inv,weights=c[:,i])/q for i in range(3)],1)[inv].astype('f4')
for nom,G_ in [('froid',{'led','vue','citron'}),('chaud',{'chaud','neon','neon2'})]:
    allume(G_); img=bpy.data.images.new('L_'+nom,TAILLE,TAILLE,float_buffer=True,alpha=False); img.colorspace_settings.name='Linear Rec.709'; cible(img)
    bpy.ops.object.select_all(action='DESELECT'); Q.select_set(True); bpy.context.view_layer.objects.active=Q; bk.target='IMAGE_TEXTURES'; bpy.ops.object.bake(type='DIFFUSE',pass_filter={'DIRECT','INDIRECT'},margin=3,margin_type='EXTEND',use_clear=True); dire('texture',nom)
    z=np.zeros(TAILLE*TAILLE*4,'f4'); img.pixels.foreach_get(z); z=z.reshape(TAILLE,TAILLE,4)[...,:3]; np.save('/tmp/gq/brut_'+nom,z)
    try: z=debruite(z); dire('debruite')
    except Exception as e: dire('debruiteur absent',e)
    TEX[nom]=z
    at=V.color_attributes.new(nom,'FLOAT_COLOR','CORNER'); V.color_attributes.active_color=at; V.color_attributes.render_color_index=list(V.color_attributes).index(at) if at in list(V.color_attributes) else 0
    bpy.ops.object.select_all(action='DESELECT'); FA['v'].select_set(True); bpy.context.view_layer.objects.active=FA['v']; bk.target='VERTEX_COLORS'; S.cycles.samples=max(4,ECH//2); bpy.ops.object.bake(type='DIFFUSE',pass_filter={'DIRECT','INDIRECT'},use_clear=True); S.cycles.samples=ECH; c=np.zeros(len(V.loops)*4,'f4'); V.color_attributes[nom].data.foreach_get('color',c); COL[nom]=lisse(c.reshape(-1,4)[:,:3]); dire('sommets',nom,COL[nom].mean(0))
# ---------------------------------------------------------------- ecriture
def exr(nom,z):
    im=bpy.data.images.new('s',TAILLE,TAILLE,float_buffer=True,alpha=False); im.colorspace_settings.name='Linear Rec.709'; q=np.ones((TAILLE,TAILLE,4),'f4'); q[...,:3]=np.clip(z,0,40); im.pixels.foreach_set(q.ravel()); im.filepath_raw=os.path.join(R,'assets','garage_%s.exr'%nom); im.file_format='OPEN_EXR'; st=S.render.image_settings; st.file_format='OPEN_EXR'; st.color_depth='16'; st.exr_codec='ZIP'; st.color_mode='RGB'; im.save_render(im.filepath_raw,scene=S) if False else im.save()
for n,z in TEX.items(): exr(n,z)
np.savez('/tmp/gq/cols',**COL)
import zlib
B=bytearray(); NS=0; MATS=[]
for f in 'lve':
    me=FA[f].data; me.calc_loop_triangles(); nt=len(me.loop_triangles); tl=np.zeros(nt*3,'i4'); me.loop_triangles.foreach_get('loops',tl); tm=np.zeros(nt,'i4'); me.loop_triangles.foreach_get('material_index',tm); lv=np.zeros(len(me.loops),'i4'); me.loops.foreach_get('vertex_index',lv); co=np.zeros(len(me.vertices)*3,'f4'); me.vertices.foreach_get('co',co); co=co.reshape(-1,3); nn=np.zeros(len(me.loops)*3,'f4'); me.corner_normals.foreach_get('vector',nn); nn=nn.reshape(-1,3)
    if f=='l': ex=np.zeros(len(me.loops)*2,'f4'); me.uv_layers[0].data.foreach_get('uv',ex); ex=ex.reshape(-1,2); ex[:,1]=1-ex[:,1]
    elif f=='v': ex=np.sqrt(np.clip(np.concatenate([COL['froid'],COL['chaud']],1),0,16)/16)      # 0..1, racine : huit bits par composante
    else: ex=np.zeros((len(me.loops),0),'f4')
    for mi,mt in enumerate(me.materials):
        L=tl.reshape(-1,3)[tm==mi].ravel()
        if not len(L): continue
        K=np.concatenate([co[lv[L]],nn[L]*.5,ex[L]],1); key=np.round(K*(4096 if f!='v' else 2048)).astype('i4'); _,ix,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); inv=inv.ravel(); K=K[ix]; P=K[:,:3]; N=K[:,3:6]*2
        P=np.stack([P[:,0],P[:,2],-P[:,1]],1).astype('<f4'); N=np.stack([N[:,0],N[:,2],-N[:,1]],1).astype('<f4'); I=inv.reshape(-1,3)[:,::-1].astype('<i4')      # sens de rotation de Godot
        d=P.tobytes()+N.tobytes()
        if f=='l': d+=K[:,6:8].astype('<f4').tobytes()
        if f=='v': z=np.round(K[:,6:12]*255).astype('u1'); al=np.full((len(z),1),255,'u1'); d+=np.concatenate([z[:,:3],al],1).tobytes()+np.concatenate([z[:,3:],al],1).tobytes()
        d+=I.tobytes(); h=(f+' '+mt.name).encode().ljust(12,b' '); z_=zlib.compress(d,9); B+=h+struct.pack('<4I',len(P),I.size,len(d),len(z_))+z_; NS+=1; MATS.append(mt.name)
open(os.path.join(R,'carte','garage.bin'),'wb').write(b'DZGA'+struct.pack('<I',NS)+bytes(B)); dire('ecrit',NS,'surfaces',len(B)//1024,'Ko')
