'use strict';
const fs = require('node:fs');
const path = require('node:path');
const { spawn } = require('node:child_process');
const { pathToFileURL } = require('node:url');
const LIMIT = 14 * 1024 * 1024;
function decodeLabel(payload) {
  if (!payload || typeof payload.pdf !== 'string' || payload.pdf.length > LIMIT || payload.pdf.length % 4 !== 0 || !/^[A-Za-z0-9+/]+={0,2}$/.test(payload.pdf)) throw new Error('ملف PDF غير صالح');
  const buffer = Buffer.from(payload.pdf, 'base64');
  if (buffer.length < 8 || buffer.subarray(0,5).toString('ascii') !== '%PDF-') throw new Error('ملف PDF غير صالح');
  const name = String(payload.name || 'label').replace(/[^A-Za-z0-9_-]/g,'_').slice(0,100) || 'label';
  return { buffer, name };
}
function chromeCandidates(env = process.env) {
  return [...new Set([env.PROGRAMFILES, env['PROGRAMFILES(X86)'], env.LOCALAPPDATA, env.ProgramW6432].filter(Boolean).map(root => path.join(root,'Google','Chrome','Application','chrome.exe')))];
}
async function openLabel(payload, userData, deps = {}) {
  const { buffer,name } = decodeLabel(payload);
  const io = deps.fs || fs.promises, launch = deps.spawn || spawn;
  let chrome;
  for (const candidate of chromeCandidates(deps.env || process.env)) {
    try { if ((await io.stat(candidate)).isFile()) { chrome = candidate; break; } } catch (_) {}
  }
  if (!chrome) throw new Error('Google Chrome غير مثبت في المسار المعتاد — ثبّته ثم أعد طباعة البوردرو، دون إنشاء طرد جديد');
  const root = path.join(userData,'carrier-labels');
  await io.mkdir(root,{ recursive:true, mode:0o700 });
  // Remove only our own older temporary directories. No arbitrary renderer paths.
  for (const item of await io.readdir(root,{ withFileTypes:true })) {
    if (!item.isDirectory() || !/^label-[a-zA-Z0-9]+$/.test(item.name)) continue;
    const dir = path.join(root,item.name);
    try { if (Date.now() - (await io.stat(dir)).mtimeMs > 7*86400000) await io.rm(dir,{recursive:true,force:true}); } catch (_) {}
  }
  const dir = await io.mkdtemp(path.join(root,'label-'));
  const file = path.join(dir,name+'.pdf');
  await io.writeFile(file,buffer,{flag:'wx',mode:0o600});
  try {
    await new Promise((resolve,reject) => {
      const child = launch(chrome,['--new-tab',pathToFileURL(file).href],{detached:true,stdio:'ignore',windowsHide:true,shell:false});
      child.once('error',reject);
      child.once('spawn',()=>{child.unref();resolve();});
    });
  } catch (_) { throw new Error('تعذر فتح Google Chrome — أعد محاولة طباعة البوردرو'); }
  return { ok:true };
}
module.exports = {decodeLabel,chromeCandidates,openLabel};
