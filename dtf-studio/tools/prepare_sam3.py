"""Prépare SAM 3 pour DTF Studio. À relancer seulement pour ajouter une notion à intent.js ou changer de version.

    pip install onnx onnxruntime numpy "tokenizers<1"
    python tools/prepare_sam3.py <dossier contenant vision_encoder_q4.onnx, text_encoder_q4.onnx et tokenizer.json>

Fichiers à prendre sur huggingface.co/ai-babai/sam3-text-onnx, à la version indiquée dans sam.js.
"""
import json, pathlib, subprocess, sys
import numpy as np, onnx
from onnx import helper, TensorProto
def varint(b,i):
    r=s=0
    while True:
        c=b[i]; i+=1; r|=(c&127)<<s; s+=7
        if c<128: return r,i
def fields(b,i,end):
    while i<end:
        k,i=varint(b,i); t=k&7
        if t==2: n,i=varint(b,i); yield k>>3,i,i+n; i+=n
        elif t==0: _,i=varint(b,i)
        elif t==5: i+=4
        elif t==1: i+=8
        else: raise ValueError(t)
def offsets(path):
    b=memoryview(open(path,'rb').read()); out={}
    for f,s,e in fields(b,0,len(b)):
        if f!=7: continue
        for g,s1,e1 in fields(b,s,e):
            if g==1: # noeud Constant : sortie(2), attribut(5) > tenseur(5) > raw_data(9)
                name=raw=None
                for h,s2,e2 in fields(b,s1,e1):
                    if h==2: name=bytes(b[s2:e2]).decode()
                    if h==5:
                        for k,s3,e3 in fields(b,s2,e2):
                            if k==5:
                                for l,s4,e4 in fields(b,s3,e3):
                                    if l==9: raw=(s4,e4-s4)
                if raw and raw[1]>=1024: out[name]=raw
            if g!=5: continue
            name=raw=None
            for h,s2,e2 in fields(b,s1,e1):
                if h==8: name=bytes(b[s2:e2]).decode()
                if h==9: raw=(s2,e2-s2)
            out[name]=raw
    return out
def chunk_attention(g,n_global,n_window,globals_=(7,15,23,31)):
    prod={o:x for x in g.node for o in x.output}; use={}
    for x in g.node:
        for i in x.input: use.setdefault(i,[]).append(x)
    new={}; drop=set()
    for x in list(g.node):
        if x.op_type!='Softmax': continue
        mul=prod[x.input[0]]; mm=prod[mul.input[0]]; out=use[x.output[0]][0]
        n=n_global if any(f'layers.{k}/' in x.name for k in globals_) else n_window
        (q,k),scale,v,p=mm.input,mul.input[1],out.input[1],x.name
        parts=[f'{p}/q{i}' for i in range(n)]
        # l'échelle est appliquée à la requête, bien plus petite que la matrice d'attention
        ns=[helper.make_node('Mul',[q,scale],[f'{p}/qs'],name=f'{p}/scale')]
        # arbre de découpe : au plus 7 tampons par opération, car certaines cartes n'en acceptent que 8
        def tree(name,items,kind):
            if len(items)==1: return []
            size=max(1,-(-len(items)//6)); size=next(z for z in range(size,len(items)+1) if len(items)%z==0)
            groups=[items[i:i+size] for i in range(0,len(items),size)]; heads=[g_[0] if size==1 else f'{name}_{j}' for j,g_ in enumerate(groups)]
            below=[x for h_,g_ in zip(heads,groups) if size>1 for x in tree(h_,g_,kind)]
            if kind=='Split': return [helper.make_node('Split',[name],heads,name=f'{name}/split',axis=2,num_outputs=len(heads))]+below
            return below+[helper.make_node('Concat',heads,[name],name=f'{name}/concat',axis=2)]
        ns+=tree(f'{p}/qs',parts,'Split')
        for c in parts:
            ns+=[helper.make_node('MatMul',[c,k],[f'{c}m'],name=f'{c}/m'),helper.make_node('Softmax',[f'{c}m'],[f'{c}p'],name=f'{c}/p',axis=-1),helper.make_node('MatMul',[f'{c}p',v],[f'{c}o'],name=f'{c}/o')]
        ns+=tree(out.output[0],[f'{c}o' for c in parts],'Concat')
        new[out.name]=ns; drop|={x.name,mul.name,mm.name,out.name}
    nodes=[]
    for x in g.node:
        if x.name in new: nodes+=new[x.name]
        elif x.name not in drop: nodes.append(x)
    del g.node[:]; g.node.extend(nodes); return len(new)
def externalise(m,src,name,floor=1024):
    off=offsets(src); n=0
    for x in [x for x in m.graph.node if x.op_type=='Constant' and x.attribute[0].name=='value' and len(x.attribute[0].t.raw_data)>=floor]:
        t=m.graph.initializer.add(); t.CopyFrom(x.attribute[0].t); t.name=x.output[0]; m.graph.node.remove(x)
    for t in m.graph.initializer:
        if len(t.raw_data)<floor: continue
        s,l=off[t.name]; assert l==len(t.raw_data)
        t.ClearField('raw_data'); t.data_location=TensorProto.EXTERNAL
        for k,v in (('location',name),('offset',str(s)),('length',str(l))): e=t.external_data.add(); e.key=k; e.value=v
        n+=1
    return n

def vocabulary(folder, models, app):
    """Sens de chaque mot, calculé d'avance. Seuls les vrais jetons sont gardés."""
    import onnxruntime as ort
    from tokenizers import Tokenizer
    code = "import {WORDS} from './intent.js'; console.log(JSON.stringify(Object.keys(WORDS)))"
    words = json.loads(subprocess.check_output(['node', '--input-type=module', '-e', code], cwd=app))
    words = list(dict.fromkeys(words + ['clothing', 'electronic device', 'lettering', 'caption', 'cup']))
    tok, net = Tokenizer.from_file(str(folder / 'tokenizer.json')), ort.InferenceSession(str(folder / 'text_encoder_q4.onnx'))
    index, rows, at = {}, [], 0
    for w in words:
        ids = tok.encode(w).ids[:32]; n = len(ids)
        feeds = {'input_ids': np.array([ids + [49407] * (32 - n)], np.int64), 'attention_mask': np.array([[1] * n + [0] * (32 - n)], np.int64)}
        rows.append(net.run(None, feeds)[0][0, :n].astype(np.float16)); index[w] = [at, n]; at += n
    np.concatenate(rows).tofile(models / 'sam3-words.f16')
    (models / 'sam3-words.json').write_text(json.dumps(index, separators=(',', ':')))
    print(len(words), 'notions')


if __name__ == '__main__':
    folder, app = pathlib.Path(sys.argv[1]), pathlib.Path(__file__).resolve().parent.parent
    source = folder / 'vision_encoder_q4.onnx'
    model = onnx.load(str(source))
    print('attentions découpées', chunk_attention(model.graph, 72, 8))
    externalise(model, str(source), source.name)
    onnx.save(model, str(app / 'models' / 'sam3-vision-graph.onnx'))
    vocabulary(folder, app / 'models', app)
