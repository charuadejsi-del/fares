const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs/promises');
const path = require('node:path');
const os = require('node:os');
const { EventEmitter } = require('node:events');
const { fileURLToPath } = require('node:url');
const { decodeLabel,openLabel } = require('../carrier-label');
const pdf = Buffer.from('%PDF-1.4\nfixture\n%%EOF').toString('base64');
test('validates PDF payload and sanitizes filenames',()=>{
  assert.equal(decodeLabel({pdf,name:'../CMD1'}).name,'___CMD1');
  assert.throws(()=>decodeLabel({pdf:Buffer.from('not PDF').toString('base64')}));
  assert.throws(()=>decodeLabel({pdf:'x'.repeat(14*1024*1024+1)}));
});
test('writes PDF to private temp path and launches Chrome without shell',async()=>{
  const root=await fs.mkdtemp(path.join(os.tmpdir(),'mydtf-label-test-'));
  try {
    const chrome=path.join(root,'Google','Chrome','Application','chrome.exe');
    await fs.mkdir(path.dirname(chrome),{recursive:true});await fs.writeFile(chrome,'');
    let opened;
    const spawn=(exe,args,options)=>{
      assert.equal(exe,chrome); assert.equal(options.shell,false); assert.equal(args[0],'--new-tab');
      opened=fileURLToPath(args[1]); const child=new EventEmitter();child.unref=()=>{};queueMicrotask(()=>child.emit('spawn'));return child;
    };
    assert.deepEqual(await openLabel({pdf,name:'CMD1'},root,{env:{PROGRAMFILES:root},spawn}),{ok:true});
    assert.equal(path.basename(opened),'CMD1.pdf');
    assert.equal((await fs.readFile(opened)).toString('base64'),pdf);
    await assert.rejects(openLabel({pdf,name:'CMD1'},root,{env:{}}),/Google Chrome/);
  } finally {await fs.rm(root,{recursive:true,force:true});}
});
