// Normalize numeric controls without touching passwords or ordinary text.
export function normalizeNumericText(value){return String(value??'').replace(/[٠-٩]/g,c=>String(c.charCodeAt(0)-0x660)).replace(/[۰-۹]/g,c=>String(c.charCodeAt(0)-0x6f0)).replace(/[٫,]/g,'.');}
const frenchRow=['à','&','é','"',"'",'(','-','è','_','ç'];
export function azertyDigit(key,code){const m=/^Digit([0-9])$/.exec(code||'');return m&&frenchRow[Number(m[1])]===key?m[1]:null;}
// Electron can reject execCommand in some focused controls. Use a deterministic
// text edit as fallback, with the same input event used by Svelte bindings.
function insertNumeric(t,text){
 if(t.disabled||t.readOnly)return false;
 if(t.type==='number')return document.execCommand('insertText',false,text);
 try{
  const start=t.selectionStart??t.value.length,end=t.selectionEnd??start;
  t.setRangeText(text,start,end,'end');
  t.dispatchEvent(new Event('input',{bubbles:true}));
  return true;
 }catch(_){return document.execCommand('insertText',false,text);}
}
export function installNumericInput(root=document){
 const numeric=t=>t instanceof HTMLInputElement&&(t.type==='number'||['numeric','decimal','tel'].includes(t.inputMode)||t.type==='tel')&&t.type!=='password';
 root.addEventListener('keydown',e=>{
  const t=e.target;if(!numeric(t)||e.isComposing||e.ctrlKey||e.metaKey||e.altKey||e.shiftKey)return;
  const digit=azertyDigit(e.key,e.code);
  if(digit!==null&&insertNumeric(t,digit))e.preventDefault();
 },true);
 root.addEventListener('beforeinput',e=>{
  const t=e.target;if(!numeric(t)||e.isComposing||typeof e.data!=='string'||!e.inputType?.startsWith('insert'))return;
  const v=normalizeNumericText(e.data);if(v===e.data)return;
  if(insertNumeric(t,v))e.preventDefault();
 },true);
 root.addEventListener('input',e=>{
  const t=e.target;if(!numeric(t)||t.type==='number'||e.isComposing)return;
  const v=normalizeNumericText(t.value);if(v===t.value)return;
  const pos=t.selectionStart;t.value=v;try{t.setSelectionRange(pos,pos)}catch(_){}
 },true);
}
