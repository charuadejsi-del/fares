// Preserve decimal text while editing. Parse currency only on validation/commit.
export function decimalText(value) {
  return String(value ?? '').trim().replace(/[٠-٩]/g,c=>String(c.charCodeAt(0)-0x660))
    .replace(/[۰-۹]/g,c=>String(c.charCodeAt(0)-0x6f0)).replace(/[٫,]/g,'.');
}
export function moneyCents(value) {
  const s=decimalText(value);
  if(!/^\d+(?:\.\d{0,2})?$/.test(s))return NaN;
  const [whole,fraction='']=s.split('.');
  const cents=Number(whole)*100+Number(fraction.padEnd(2,'0'));
  return Number.isSafeInteger(cents)&&cents<=100000000000000?cents:NaN;
}
export function isEditing(target) {
  return !!target?.closest?.('input, textarea, select, [contenteditable]:not([contenteditable="false"])');
}
// Native Electron window.confirm can leave the renderer without keyboard focus.
// Use a real HTML modal: no native blocking message box, no accidental confirmation.
let active=false;
export function confirmAction(message) {
  if(active)return Promise.resolve(false);
  active=true;
  return new Promise(resolve=>{
    const prev=document.activeElement;
    const dlg=document.createElement('dialog');dlg.className='mydtf-confirm';dlg.dir='rtl';
    const heading=document.createElement('h2');heading.textContent='تأكيد العملية';
    const body=document.createElement('p');body.textContent=String(message);
    const actions=document.createElement('div');actions.className='row wrap';
    const cancel=document.createElement('button');cancel.className='btn quiet';cancel.textContent='إلغاء';cancel.type='button';
    const ok=document.createElement('button');ok.className='btn';ok.textContent='تأكيد';ok.type='button';
    actions.append(cancel,ok);dlg.append(heading,body,actions);document.body.append(dlg);
    let done=false;
    const finish=value=>{if(done)return;done=true;active=false;dlg.remove();if(prev?.isConnected)prev.focus({preventScroll:true});resolve(value);};
    cancel.onclick=()=>finish(false);ok.onclick=()=>finish(true);
    dlg.addEventListener('cancel',e=>{e.preventDefault();finish(false);});
    dlg.addEventListener('close',()=>finish(false));
    try{dlg.showModal();cancel.focus();}catch(_){finish(false);}
  });
}
