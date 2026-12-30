globalThis.document={createElementNS:()=>({addEventListener(){},removeEventListener(){},set src(v){}}),createElement:()=>({getContext:()=>null,addEventListener(){}})}; globalThis.self=globalThis; globalThis.window=globalThis;
import fs from 'fs';
const log=console.log; const m=await import('./package/build/ez-tree.es.js');
const cfg=JSON.parse(fs.readFileSync(process.argv[2])); 
if(cfg.show){ for(const n of cfg.show) log(n,JSON.stringify(m.TreePreset[n])); }
for (const c of cfg.trees||[]) {
  const t=new m.Tree(); t.loadPreset(c.preset); const set=(o,p,v)=>{const k=p.split('.'); while(k.length>1) o=o[k.shift()]; o[k[0]]=v}; for(const [p,v] of Object.entries(c.set||{})) set(t.options,p,v); t.generate(); const out={};
  const parts=[]; let info='';
  for (const [k,me] of [['b',t.branchesMesh],['l',t.leavesMesh]]) { const g=me.geometry; const p=g.attributes.position,n=g.attributes.normal,u=g.attributes.uv,ix=g.index; const h=Int32Array.from([p.count,ix.count]); parts.push(Buffer.from(h.buffer)); const f=new Float32Array(p.count*8); for(let i=0;i<p.count;i++) f.set([p.getX(i),p.getY(i),p.getZ(i),n.getX(i),n.getY(i),n.getZ(i),u.getX(i),u.getY(i)],i*8); parts.push(Buffer.from(f.buffer)); const q=new Int32Array(ix.count); for(let i=0;i<ix.count;i++) q[i]=ix.getX(i); parts.push(Buffer.from(q.buffer)); g.computeBoundingBox(); const b=g.boundingBox; info+=` ${k}:${ix.count/3} [${b.min.x.toFixed(1)},${b.min.y.toFixed(1)}..${b.max.x.toFixed(1)},${b.max.y.toFixed(1)}]`; }
  fs.writeFileSync('/home/claude/work/trees/'+c.name+'.bin',Buffer.concat(parts)); log(c.name,info);
}
