<script>
import { onMount, tick } from "svelte";

import { dropdown } from "./dropdown.js";
let modal;
let toastNode;
  const dev = typeof window.invokeNative === 'undefined';
  const state = $state({ account: null, lists: [], profileImage: '', name: '', tab: 'own', selected: null, search: '', busy: false });
  let theme = $state('classic');
  const themes = { classic: 'Classic', warm: 'Warm', midnight: 'Midnight' };
  function setTheme(value) {
    theme = value === 'dark' ? 'midnight' : Object.hasOwn(themes, value) ? value : 'classic';
    document.documentElement.dataset.theme = theme;
    window.parent.postMessage({ type: 'wishlistStatusBar', light: theme === 'midnight' }, '*');
    try { localStorage.setItem('heino_wishlist:theme', theme); } catch {}
  }
  const icons = { 'Fødselsdag': '🎂', 'Jul': '🎄', 'Bryllup': '💍', 'Andet': '☁' };
  const escape = value => String(value ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  const money = value => Number(value).toLocaleString('da-DK', { style: 'currency', currency: 'DKK' });
  const safeUrl = value => /^https?:\/\/[^\s]+$/i.test(value || '') ? escape(value) : '';
  const safeImage = value => /^data:image\/(png|jpeg|webp);base64,[A-Za-z0-9+/=]+$/.test(value || '') ? value : safeUrl(value);
  const image = wish => safeImage(wish.image) ? `<img src="${safeImage(wish.image)}" alt="${escape(wish.title)}" loading="lazy" referrerpolicy="no-referrer">` : '🎁';
  let toastTimer;
  function toast(message) {
    const node = toastNode;
    node.textContent = message;
    node.style.display = 'block';
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => { node.style.display = 'none'; }, 4500);
  }
  async function request(action, fields = {}) {
    if (state.busy) return false;
    state.busy = true;
    document.querySelectorAll('button[type="submit"]').forEach(button => { button.disabled = true; });
    try {
      if (dev) throw new Error('Åbn appen i sd-phone for at gemme og dele ønsker.');
      const result = await window.fetchNui('wishlist', { action, ...fields });
      if (!result || result.error) throw new Error(result?.error || 'Serveren svarede ikke.');
      if (result.accountRequired) { state.account = false; state.name = result.name; return true; }
      if (action === 'nearby') return Array.isArray(result.targets) ? result.targets : [];
      if (action === 'share') return result.sent === true;
      state.lists = Array.isArray(result.lists) ? result.lists : [];
      state.lists.forEach(list => { list.wishes = Array.isArray(list.wishes) ? list.wishes : []; });
      state.account = true;
      state.name = result.name;
      state.profileImage = typeof result.profileImage === 'string' ? result.profileImage : '';
      return true;
    } catch (error) {
      toast(error.message || 'Der opstod en fejl. Prøv igen.');
      return false;
    } finally {
      state.busy = false;
      document.querySelectorAll('button[type="submit"]').forEach(button => { button.disabled = false; });
    }
  }
  let page = $state();
  let pageAnimation;
  let pageRevision = 0;
  async function changePage(update) {
    const revision = ++pageRevision;
    pageAnimation?.cancel();
    if (page) {
      pageAnimation = page.animate([{ opacity: 1, transform: 'translateX(0)' }, { opacity: .92, transform: 'translateX(-4px)' }], { duration: motionDuration(90), easing: 'ease-in', fill: 'forwards' });
      await pageAnimation.finished.catch(() => {});
    }
    if (revision !== pageRevision) return;
    update();
    await tick();
    if (revision !== pageRevision || !page) return;
    page.closest('main').scrollTop = 0;
    pageAnimation?.cancel();
    pageAnimation = page.animate([{ opacity: .92, transform: 'translateX(4px)' }, { opacity: 1, transform: 'translateX(0)' }], { duration: motionDuration(180), easing: 'cubic-bezier(.22,1,.36,1)' });
  }
  async function copyText(value, message) {
    try {
      if (!dev) {
        const result = await window.fetchNui('clipboard', { value });
        if (!result?.ok) throw new Error('Clipboard unavailable');
      } else {
        await navigator.clipboard.writeText(value);
      }
      toast(message);
    } catch { toast('Kunne ikke kopiere. Prøv igen.'); }
  }
  const motionDuration = duration => matchMedia('(prefers-reduced-motion: reduce)').matches ? 0 : duration;
  let dropdowns = [];
  let closing;
  let modalAnimation;
  function closeModal() {
    if (closing) return closing;
    if (!modal.open) return Promise.resolve();
    const duration = motionDuration(180);
    const appearance = getComputedStyle(modal);
    const start = { opacity: appearance.opacity, transform: appearance.transform };
    modalAnimation?.cancel();
    closing = modal.animate([start, { opacity: 0, transform: 'translateY(10px)' }], { duration, easing: 'ease-in' }).finished.catch(() => {}).then(() => {
      modal.close();
      dropdowns.forEach(item => item.destroy());
      dropdowns = [];
      closing = null;
    });
    return closing;
  }
  function openModal() {
    dropdowns.forEach(item => item.destroy());
    dropdowns = [...modal.querySelectorAll('select')].map(dropdown);
    modal.showModal();
    modalAnimation = modal.animate([{ opacity: 0, transform: 'translateY(10px) scale(.99)' }, { opacity: 1, transform: 'translateY(0) scale(1)' }], { duration: motionDuration(220), easing: 'cubic-bezier(.22,1,.36,1)' });
  }
  async function uploadImage(input) {
    const file = input.files?.[0];
    if (!file) return null;
    if (!['image/png', 'image/jpeg', 'image/webp'].includes(file.type) || file.size > 10 * 1024 * 1024) throw new Error('Vælg PNG, JPG eller WebP under 10 MB.');
    const bitmap = await createImageBitmap(file);
    try {
      const scale = Math.min(1, 768 / Math.max(bitmap.width, bitmap.height));
      const canvas = document.createElement('canvas');
      canvas.width = Math.max(1, Math.round(bitmap.width * scale));
      canvas.height = Math.max(1, Math.round(bitmap.height * scale));
      canvas.getContext('2d').drawImage(bitmap, 0, 0, canvas.width, canvas.height);
      const value = canvas.toDataURL('image/webp', .8);
      if (value.length > 524288) throw new Error('Billedet er for stort. Vælg et mindre billede.');
      return value;
    } finally { bitmap.close(); }
  }
  function imageField(value = '') {
    return `<div class="image-editor"><img class="image-preview" src="${safeImage(value)}" alt="Valgt billede" ${safeImage(value) ? '' : 'hidden'}><input name="image" type="hidden" value="${escape(value)}"><label>Billedlink<input name="imageLink" type="url" value="${safeUrl(value)}" maxlength="1000" placeholder="https://…"></label><label>Upload billede<input name="upload" type="file" accept="image/png,image/jpeg,image/webp"></label><span class="muted">PNG, JPG eller WebP · højst 10 MB</span><button type="button" class="pill" data-remove-image>Fjern billede</button></div>`;
  }
  function pictureForm(title, value, action, fields = {}) {
    form(title, imageField(value), data => request(action, { ...fields, image: data.image }));
  }
  function form(title, fields, submit, label = 'Gem') {
    modal.innerHTML = `<h2>${title}</h2><form>${fields}<div class="formbuttons"><button type="button" class="cancel" data-close>Annuller</button><button class="primary" type="submit">${label}</button></div></form>`;
    modal.querySelector('[data-close]').onclick = closeModal;
    const editor = modal.querySelector('.image-editor');
    if (editor) {
      const stored = editor.querySelector('[name="image"]');
      const link = editor.querySelector('[name="imageLink"]');
      const upload = editor.querySelector('[type="file"]');
      const preview = editor.querySelector('img');
      const show = value => { preview.hidden = !value; if (value) preview.src = value; else preview.removeAttribute('src'); };
      link.oninput = () => { stored.value = link.value; upload.value = ''; show(safeUrl(link.value)); };
      upload.onchange = () => {
        const file = upload.files[0];
        if (!file) { show(safeImage(stored.value)); return; }
        if (!['image/png', 'image/jpeg', 'image/webp'].includes(file.type) || file.size > 10 * 1024 * 1024) {
          upload.value = ''; toast('Vælg PNG, JPG eller WebP under 10 MB.'); return;
        }
        const reader = new FileReader();
        reader.onload = () => { if (upload.files[0] === file) show(reader.result); };
        reader.readAsDataURL(file);
      };
      editor.querySelector('[data-remove-image]').onclick = () => { stored.value = ''; link.value = ''; upload.value = ''; show(''); };
    }
    modal.querySelector('form').onsubmit = async event => {
      event.preventDefault();
      if (state.busy) return;
      const button = event.submitter;
      if (button) button.disabled = true;
      try {
        const data = Object.fromEntries(new FormData(event.target));
        const upload = event.target.querySelector('input[type="file"]');
        if (upload?.files.length) data.image = await uploadImage(upload);
        delete data.upload;
        delete data.imageLink;
        if (await submit(data)) await closeModal();
      } catch (error) { toast(error.message || 'Billedet kunne ikke indlæses.'); }
      finally { if (button) button.disabled = false; }
    };
    openModal();
  }
  const field = (name, label, value = '', type = 'text', max = 120, required = false) => `<label>${label}<input name="${name}" type="${type}" value="${escape(value)}" maxlength="${max}" ${required ? 'required' : ''} ${type === 'number' ? 'min="0" max="9999999999" step="0.01"' : ''}></label>`;
  function newList() {
    form('En ny ønskeliste', field('name', 'Hvad skal listen hedde?', '', 'text', 80, true) + '<label>Anledning<select name="occasion">' + Object.keys(icons).map(key => `<option>${key}</option>`).join('') + '</select></label>', data => request('createList', data), 'Opret liste');
  }
  function join() {
    form('Find en ønskeliste', '<p>Har du fået en listekode? Indsæt den her, og find en gave, der gør en anden glad.</p>' + field('code', 'Listekode', '', 'text', 32, true), async data => {
      const ok = await request('join', data);
      if (ok) { state.tab = 'friends'; state.selected = null; }
      return ok;
    }, 'Find liste');
  }
  function wishForm(list, wish = {}) {
    form(wish.id ? 'Rediger ønske' : 'Tilføj et ønske',
      field('title', 'Hvad ønsker du dig?', wish.title, 'text', 120, true) +
      field('price', 'Pris i kr.', wish.price || 0, 'number', 12, true) +
      field('url', 'Link til ønsket', wish.url, 'url', 1000) +
      imageField(wish.image) +
      `<label>En lille bemærkning<textarea name="note" maxlength="500">${escape(wish.note)}</textarea></label>`,
      data => request('saveWish', { ...data, listId: list.id, wishId: wish.id }), 'Gem ønske');
  }
  function confirmAction(title, message, action, data) {
    form(title, `<p>${escape(message)}</p>`, () => request(action, data), 'Bekræft');
  }
  function share(list) {
    modal.innerHTML = `<h2>Del lidt ønskeglæde</h2><p>Send koden til en ven. Vennen kan åbne “Venner” og vælge “Find liste”. Alle med koden kan se listen.</p><div class="code">${escape(list.code)}</div><div class="formbuttons"><button class="cancel" data-close>Luk</button><button class="pill" data-nearby>AirShare</button><button class="primary" data-copy>Kopiér kode</button></div>`;
    modal.querySelector('[data-close]').onclick = closeModal;
    modal.querySelector('[data-nearby]').onclick = async () => {
      await closeModal();
      window.parent.postMessage({ type: 'wishlistOpenShare', listId: list.id }, '*');
    };
    modal.querySelector('[data-copy]').onclick = async () => {
      await copyText(list.code, 'Listekoden er kopieret');
    };
    openModal();
  }
  function detail(list, wish) {
    const reserved = Boolean(Number(wish.reserved));
    const mine = Boolean(Number(wish.mine));
    modal.innerHTML = `<div class="detailimage cover">${image(wish)}</div><h2 style="margin-top:18px">${escape(wish.title)}</h2><div class="price">${money(wish.price)}</div><p class="detailnote">${escape(wish.note)}</p>${safeUrl(wish.url) ? `<label>Link til ønsket<input readonly value="${safeUrl(wish.url)}"></label><button class="pill" data-link>Kopiér produktlink</button>` : ''}<div class="formbuttons"><button class="cancel" data-close>Luk</button>${list.own ? '<button class="primary" data-edit>Rediger</button>' : `<button class="primary" data-reserve ${reserved && !mine ? 'disabled' : ''}>${mine ? 'Ophæv reservation' : reserved ? 'Reserveret' : 'Reservér ønske'}</button>`}</div>${list.own ? '<button class="danger" data-delete>Slet ønske</button>' : ''}`;
    modal.querySelector('[data-close]').onclick = closeModal;
    const link = modal.querySelector('[data-link]');
    if (link) link.onclick = async () => {
      await copyText(wish.url, 'Link kopieret');
    };
    if (list.own) {
      modal.querySelector('[data-edit]').onclick = async () => { await closeModal(); wishForm(list, wish); };
      modal.querySelector('[data-delete]').onclick = async () => { await closeModal(); confirmAction('Slet ønske?', wish.title, 'deleteWish', { listId: list.id, wishId: wish.id }); };
    } else {
      modal.querySelector('[data-reserve]').onclick = async () => {
        if (await request(mine ? 'unreserve' : 'reserve', { listId: list.id, wishId: wish.id })) await closeModal();
      };
    }
    openModal();
  }

const current = $derived(state.lists.find(list => list.id === state.selected));
const lists = $derived(state.lists.filter(list => state.tab === 'friends' ? !list.own : list.own));
const wishes = $derived((current?.wishes || []).filter(wish => wish.title.toLowerCase().includes(state.search.toLowerCase())));
function navigate(tab) { if (state.tab === tab && state.selected === null) return; if (modal?.open) closeModal(); changePage(() => { state.tab = tab; state.selected = null; state.search = ''; }); }
onMount(() => {
  try { setTheme(localStorage.getItem('heino_wishlist:theme')); } catch { setTheme('classic'); }
  if (!dev) request('load');
  const receive = event => {
    if (event.source === window.parent && event.data?.type === 'wishlistShareTarget') {
      const { target, listId, requestId } = event.data;
      request('share', { listId, target }).then(sent => {
        window.parent.postMessage({ type: 'wishlistShareResult', requestId, sent: sent === true }, '*');
      });
    }
    if (event.data?.type === 'wishlistShared') { request('load'); toast('Ny ønskeliste under Venner'); }
  };
  window.addEventListener('message', receive);
  return () => { clearTimeout(toastTimer); pageAnimation?.cancel(); dropdowns.forEach(item => item.destroy()); window.removeEventListener('message', receive); };
});
</script>
<div id="root">
<header class="top"><div class="brand"><img src="icon.svg" alt=""/>ønskeskyen</div>{#if state.account !== false && (state.account !== null || dev)}<button class="avatar" aria-label="Min profil" onclick={() => navigate('profile')}>{#if safeImage(state.profileImage)}<img src={safeImage(state.profileImage)} alt="Profilbillede"/>{:else}{(state.name || 'D').slice(0,1).toUpperCase()}{/if}</button>{/if}</header>
<main class="content">
{#if state.account === null && !dev}
<div class="empty">Indlæser…</div>
{:else if state.account === false}
<div class="banner"><div class="big">☁</div><h1>Velkommen til Ønskeskyen</h1><p>Opret en konto, og saml dine ønsker ét sted.</p></div>
<button class="primary" disabled={state.busy} onclick={() => request('createAccount')}>Opret konto</button>
{:else}
<section class="page" bind:this={page}>
{#if current}
<button class="back" onclick={() => changePage(() => { state.selected = null; state.search = ''; })}>‹ Tilbage til lister</button>
<div class="banner">{#if safeImage(current.image)}<img class="listimage" src={safeImage(current.image)} alt="Listebillede"/>{:else}<div class="big">{icons[current.occasion] || '☁'}</div>{/if}<h1>{current.name}</h1><span class="muted">{current.wishes.length} ønsker · {current.occasion}</span></div>
<div class="tools">
{#if current.own}
<button class="pill" onclick={() => pictureForm('Listebillede',current.image,'saveCover',{listId:current.id})}>Skift listebillede</button>
<button class="pill" onclick={() => share(current)}>↗ Del liste</button>
<button class="pill" onclick={() => form('Rediger listenavn', field('name','Navn',current.name,'text',80,true), data => request('renameList',{...data,listId:current.id}))}>Rediger navn</button>
{:else}<span class="muted">Reservationer er hemmelige for ejeren</span>{/if}
</div>
<div class="row"><h2>Alle ønsker</h2>{#if current.own}<button class="pill" onclick={() => wishForm(current)}>＋ Tilføj ønske</button>{/if}</div>
<input class="search" aria-label="Søg i ønsker" placeholder="Søg i ønsker…" bind:value={state.search}/>
<div class="grid">
{#each wishes as wish (wish.id)}
<button class="card" onclick={() => detail(current,wish)}><div class="cover">{@html image(wish)}{#if !current.own && Number(wish.reserved)}<span class="badge">{Number(wish.mine) ? 'Reserveret af dig' : 'Reserveret'}</span>{/if}</div><div class="cardtext"><strong>{wish.title}</strong><div class="price">{money(wish.price)}</div></div></button>
{:else}<p>Ingen ønsker endnu. Her begynder drømmene.</p>{/each}
</div>
<button class="danger" onclick={() => confirmAction(current.own ? 'Slet ønskeliste?' : 'Fjern liste?',current.own ? 'Listen og alle dens ønsker slettes permanent.' : 'Listen fjernes, og dine reservationer ophæves.',current.own ? 'deleteList' : 'leave',{listId:current.id})}>{current.own ? 'Slet ønskeliste' : 'Fjern fra mine venners lister'}</button>
{:else if state.tab === 'profile'}
<div class="banner"><div class="big">☁</div><h1>Hej, {state.name || 'dig'}!</h1><p>Der er altid noget at glæde sig til.</p></div>
<button class="pill" onclick={() => pictureForm('Profilbillede',state.profileImage,'saveProfile')}>Skift profilbillede</button>
<div class="row"><h2>Dine ønsker, samlet</h2></div><p>{state.lists.filter(list => list.own).length} ønskelister · {state.lists.filter(list => list.own).reduce((total,list) => total+list.wishes.length,0)} ønsker</p>
<label class="theme-setting">Tema<select use:dropdown value={theme} onchange={event => setTheme(event.currentTarget.value)}>{#each Object.entries(themes) as [value, label]}<option {value}>{label}</option>{/each}</select></label>
<button class="primary" onclick={newList}>Opret en ønskeliste</button><p>Del dine lister med venner, og lad dem reservere en gave. Reservationer er hemmelige for ejeren.</p>
{:else}
<div class="eyebrow">Små ønsker. Stor glæde.</div><h1>{state.tab === 'friends' ? 'Venners ønskelister' : 'Mine ønskelister'}</h1>
<div class="hero"><span class="cloud">☁</span><h2>{state.tab === 'friends' ? 'Giv en gave, der glæder' : 'Hvad drømmer du om?'}</h2><p>{state.tab === 'friends' ? 'Find ønsket, og reservér det. Så er overraskelsen sikret.' : 'Saml alle dine ønsker, og del dem med dem, du holder af.'}</p></div>
<div class="row"><h2>{state.tab === 'friends' ? 'Dine venner' : 'Dine lister'}</h2><button class="pill" onclick={state.tab === 'friends' ? join : newList}>＋ {state.tab === 'friends' ? 'Find liste' : 'Opret liste'}</button></div>
<div class="grid">
{#each lists as list (list.id)}<button class="card" onclick={() => changePage(() => {state.selected=list.id;state.search='';})}><div class="cover">{#if safeImage(list.image)}<img src={safeImage(list.image)} alt="Listebillede"/>{:else}{icons[list.occasion] || '☁'}{/if}</div><div class="cardtext"><strong>{list.name}</strong><span class="muted">{list.wishes.length} ønsker</span></div></button>{/each}
<button class="addcard" onclick={state.tab === 'friends' ? join : newList}><span>＋</span>{state.tab === 'friends' ? 'Find en ønskeliste' : 'Ny ønskeliste'}</button>
</div>
{#if !lists.length}<div class="empty"><div class="big">☁</div><p>Her er plads til lidt ønskeglæde.</p></div>{/if}
{/if}
</section>
{/if}
</main>
{#if state.account !== false && (state.account !== null || dev)}<nav class="nav" aria-label="Navigation">{#each [['own','♡','Ønskelister'],['friends','♧','Venner'],['profile','☻','Min profil']] as [tab,icon,label]}<button type="button" aria-current={state.tab === tab ? 'page' : undefined} class:active={state.tab === tab} onclick={() => navigate(tab)}><b>{icon}</b>{label}</button>{/each}</nav>{/if}
</div>
<dialog bind:this={modal} oncancel={event => { event.preventDefault(); closeModal(); }}></dialog><div id="toast" bind:this={toastNode} role="status"></div>
