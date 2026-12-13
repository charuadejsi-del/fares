<script>
  // Envoi d'une commande à DHD : les champs sont pré-remplis depuis la commande, communes et tarifs viennent de DHD.
  import { sb, q, invokeDhd, errMsg } from '../lib/sb.js';
  let carriers = [], carrier = '', defKey = '';
  import { closeModal, liveTick, toast } from '../lib/store.js';
  import { da } from '../lib/fmt.js';
  import Icon from '../components/Icon.svelte';
  import { reserveLabelWindow, closeLabelWindow, openCarrierLabel, labelMessage } from '../lib/carrierLabel.js';
  export let o;

  const fold = s => (s || '').toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, '').replace(/[^a-z0-9؀-ۿ]+/g, ' ').trim();
  let wilayas = [], rates = [], communes = [], err = '', busy = false, ready = false;
  let name = o.ship_name || o.client?.full_name || '', phone = o.ship_phone || o.client?.phone || '', address = o.ship_address || o.client?.address || '';
  const initialWilaya = o.ship_wilaya || o.client?.wilaya || '';
  const initialCommune = o.ship_commune || o.client?.commune || '';
  let parcelCreated = !!o.tracking_number, loadingCommunes = false, communeSeq = 0;
  let desk = o.delivery_mode === 'stopdesk', wc = o.ship_wilaya_code || null, commune = '', note = '', weight = '';
  let amount = String(Math.max(0, Math.round(+o.print_amount + +o.delivery_fee - (+o.amount_paid || 0))));

  (async () => {
    try {
      let st;
      [wilayas, rates, st] = await Promise.all([q(sb.from('dtf_wilayas').select('*').order('code')), q(sb.from('dtf_ship_rates').select('*')), invokeDhd({ action: 'status' })]);
      carriers = st.carriers.filter(c => c.configured); defKey = st.default_carrier; carrier = carriers.some(c => c.key === defKey) ? defKey : carriers[0]?.key || '';
      if (!wc && initialWilaya) wc = wilayas.find(w => fold(w.fr) === fold(initialWilaya) || w.ar === initialWilaya || String(w.code) === String(initialWilaya))?.code || null;
      ready = true;
    } catch (e) { err = errMsg(e); }
  })();
  let lastKey = '';
  $: if (ready && `${wc}|${carrier}` !== lastKey) { lastKey = `${wc}|${carrier}`; loadCommunes(); }
  async function loadCommunes() {
    const seq = ++communeSeq, selectedWilaya = wc, selectedCarrier = carrier;
    communes = []; commune = ''; loadingCommunes = !!wc;
    if (!wc || !carrier) { loadingCommunes = false; return; }
    try {
      let found = selectedCarrier === defKey ? await q(sb.from('dtf_ship_communes').select('*').eq('wilaya_code', selectedWilaya).order('name')) : [];
      if (!found.length) found = ((await invokeDhd({ action: 'communes', carrier: selectedCarrier, wilaya_code: +selectedWilaya })).communes || []).sort((a,b) => a.name.localeCompare(b.name));
      if (seq !== communeSeq) return;
      communes = found;
      const want = fold(initialCommune);
      const hit = communes.find(c => fold(c.name) === want && (!desk || c.has_desk));
      commune = hit?.name || (!communes.length ? initialCommune : '');
    } catch (e) { if (seq === communeSeq) err = errMsg(e); }
    finally { if (seq === communeSeq) loadingCommunes = false; }
  }
  $: list = desk ? communes.filter(c => c.has_desk) : communes;
  $: if (desk && commune && !list.some(c => c.name === commune)) commune = '';
  $: rate = carrier === defKey ? rates.find(r => r.wilaya_code === +wc) : null;
  $: fee = rate ? +(desk ? rate.desk : rate.home) || 0 : null;
  $: noData = ready && !rates.length;

  $: validAmount = /^\d+$/.test(String(amount).trim()) && Number.isSafeInteger(Number(amount)) && Number(amount) >= 0;
  $: validPhone = String(phone).replace(/\D/g,'').replace(/^213/,'0').length === 10;
  $: canSend = ready && !loadingCommunes && !!carrier && !!name.trim() && validPhone && !!wc && !!commune.trim() && (desk ? list.some(c => c.name === commune) : !!address.trim()) && validAmount;
  async function send() {
    if (busy || (!parcelCreated && !canSend)) return;
    const popup = reserveLabelWindow();
    busy = true; err = '';
    try {
      // Reload persisted tracking first: a retry of the PDF must never create a second parcel.
      const latest = await q(sb.from('dtf_orders').select('status,tracking_number,carrier').eq('id',o.id).single());
      if (latest.tracking_number) {
        if (!['DHD','Expedia'].includes(latest.carrier)) throw new Error('هذه الطلبية مرتبطة بشركة توصيل أخرى');
        parcelCreated = true;
      } else if (parcelCreated) {
        throw new Error('لم يعد رقم التتبع موجوداً — أغلق النافذة وأعد تحميل الطلبية');
      } else {
        if (latest.status !== 'printed' || o.delivery_mode === 'pickup') throw new Error('هذه الطلبية غير جاهزة للإرسال');
        const c = communes.find(x => x.name === commune);
        const r = await invokeDhd({ action: 'create', carrier, order_id: o.id, name: name.trim(), phone, address: address.trim(), wilaya_code: +wc, commune: commune.trim(),
          stop_desk: desk, code_postal: c?.code_postal || null, amount: Number(amount), note, weight: +weight || null });
        if (!r.tracking) throw new Error('لم ترجع الشركة رقم التتبع — تحقق من حالة الطلبية قبل إعادة المحاولة');
        parcelCreated = true;
        toast('أُنشئ الطرد — رقم التتبع ' + r.tracking);
        liveTick.update(n => n + 1);
        if (r.warning) { err = r.warning + ' — تحقق من تأكيد الطرد قبل طباعة الملصق'; closeLabelWindow(popup); return; }
      }
      const label = await invokeDhd({ action: 'label', order_id: o.id });
      toast(labelMessage(await openCarrierLabel(label, o.code, popup)));
      closeModal();
    } catch (e) {
      closeLabelWindow(popup);
      err = (parcelCreated ? 'الطرد مسجل — أعد طباعة الملصق فقط. ' : '') + errMsg(e);
    } finally { busy = false; }
  }
</script>

<h2 class="row"><Icon name="truck" size={22} />إنشاء وطباعة البوردرو — CMD{o.code}</h2>
{#if ready && !carriers.length}<div class="notice bad small" style="margin-top:10px">لا توجد شركة توصيل مفعّلة — أضف مفتاحها في Supabase ثم أعد المحاولة.</div>{/if}
{#if carriers.length > 1}<label>شركة التوصيل</label><div class="seg">{#each carriers as c}<button class:on={carrier === c.key} on:click={() => (carrier = c.key)}>{c.name}</button>{/each}</div>{/if}
{#if noData}<div class="notice warn small" style="margin-top:10px">لم تُجلب البلديات والأسعار بعد. اذهب إلى الإعدادات ← التوصيل واضغط «مزامنة»، أو اكتب البلدية كما هي عند الشركة.</div>{/if}
<div class="seg" style="margin-top:12px"><button class:on={!desk} on:click={() => (desk = false)}>توصيل إلى المنزل</button><button class:on={desk} on:click={() => (desk = true)}>مكتب الشركة (Stop desk)</button></div>
<div class="grid g2 stack">
  <div><label for="sn">اسم المستلم</label><input id="sn" bind:value={name} /></div>
  <div><label for="sp">الهاتف</label><input id="sp" dir="ltr" inputmode="tel" bind:value={phone} /></div>
  <div><label for="sw">الولاية</label><select id="sw" bind:value={wc}><option value={null}>—</option>{#each wilayas as w}<option value={w.code}>{String(w.code).padStart(2, '0')} — {w.ar} / {w.fr}</option>{/each}</select></div>
  <div><label for="sc">{desk ? 'المكتب (البلدية)' : 'البلدية'}</label>
    {#if list.length}<select id="sc" bind:value={commune}><option value="">— اختر —</option>{#each list as c}<option value={c.name}>{c.name}</option>{/each}</select>
    {:else}<input id="sc" dir="ltr" placeholder="كما تُكتب عند الشركة" bind:value={commune} />{/if}</div>
</div>
{#if !desk}<label for="sa">العنوان</label><input id="sa" bind:value={address} />{/if}
<div class="grid g2 stack">
  <div><label for="sm">المبلغ الذي يدفعه الزبون للموزّع (دج)</label><input id="sm" dir="ltr" inputmode="numeric" bind:value={amount} /></div>
  <div><label for="sg">الوزن (كغ) — اختياري</label><input id="sg" dir="ltr" inputmode="decimal" bind:value={weight} /></div>
</div>
<label for="sr">ملاحظة للموزّع</label><input id="sr" bind:value={note} placeholder="مثلاً: الاتصال قبل التوصيل" />
<div class="notice small" style="margin-top:12px">
  الطباعة {da(o.print_amount)} + التوصيل المسجّل {da(o.delivery_fee)}{#if +o.amount_paid} − المدفوع {da(o.amount_paid)}{/if}
  {#if fee != null}<div style="margin-top:4px">سعر الشركة لهذه الولاية: <b class="gold">{da(fee)}</b>{#if fee !== +o.delivery_fee} — <span class="amber">يختلف عن المسجّل في الطلبية، عدّل المبلغ إن لزم</span>{/if}</div>{/if}
  <div class="faint tiny" style="margin-top:4px">تُنشأ الشحنة مرة واحدة، ثم يُفتح ملف PDF الرسمي للطباعة. في برنامج Windows يُفتح مباشرةً في Google Chrome.</div>
</div>
<p class="red small" style="min-height:20px;margin-top:8px">{err}</p>
<div class="row"><button class="btn grow" disabled={busy || (!parcelCreated && !canSend)} on:click={send}>{busy ? '...' : parcelCreated ? 'إعادة طباعة البوردرو فقط' : 'إنشاء وطباعة البوردرو'}</button><button class="btn quiet" on:click={closeModal}>إلغاء</button></div>
