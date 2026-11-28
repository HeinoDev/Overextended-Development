export const order = [0, 2, 4, 1, 3];

export class Wheel {
  constructor(random = Math.random) {
    this.step = 0;
    this.misses = 0;
    this.selected = false;
    this.targets = order.map(() => 0.45 + random() * 0.23);
  }
  select(index) {
    if (this.done) return false;
    if (index !== order[this.step]) { this.misses++; return false; }
    this.selected = true;
    return true;
  }
  release(pressure) {
    if (!this.selected || this.done) return false;
    this.selected = false;
    const good = Number.isFinite(pressure) && Math.abs(pressure - this.targets[this.step]) <= 0.09;
    if (good) this.step++;
    else this.misses++;
    return good;
  }
  get won() { return this.step === order.length; }
  get done() { return this.won || this.misses >= 3; }
}

if (typeof document !== 'undefined') {
  const $ = (selector) => document.querySelector(selector);
  const root = $('#game');
  const hold = $('#hold');
  let game, started, holding = null, duration, frame;
  const pressure = (now) => holding === null ? 0 : Math.min(1, (now - holding) / duration);
  const update = (message) => {
    $('#count').textContent = `TRIN ${Math.min(5, game.step + 1)} / 5`;
    $('#status').textContent = `${game.step} / 5 bolte fjernet`;
    $('#lives').textContent = '● '.repeat(Math.max(0, 3 - game.misses));
    $('#lives').setAttribute('aria-label', `${3 - game.misses} forsøg tilbage`);
    $('#message').textContent = message;
    const target = game.targets[Math.min(4, game.step)];
    $('#safe').style.left = `${(target - 0.09) * 100}%`;
    $('#safe').style.width = '18%';
    for (const bolt of $('#bolts').children) {
      const index = Number(bolt.dataset.index);
      const removed = order.slice(0, game.step).includes(index);
      bolt.className = `bolt${index === order[game.step] ? ' current' : ''}${removed ? ' removed' : ''}${game.selected && index === order[game.step] ? ' selected' : ''}`;
      bolt.disabled = removed || game.done;
      bolt.textContent = removed ? '✓' : String(index + 1);
      bolt.setAttribute('aria-pressed', String(game.selected && index === order[game.step]));
    }
    hold.disabled = !game.selected || game.done;
  };
  async function finish(success) {
    if (!game) return;
    game = null;
    holding = null;
    cancelAnimationFrame(frame);
    root.hidden = true;
    if (typeof GetParentResourceName === 'function') {
      try {
        await fetch(`https://${GetParentResourceName()}/result`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ success }) });
      } catch {}
    }
  }
  function release(now = performance.now()) {
    if (!game || holding === null) return;
    const good = game.release(pressure(now));
    holding = null;
    update(good ? 'Bolten er fri. Vælg den næste markerede bolt.' : 'Forkert moment. Vælg bolten og prøv igen.');
    if (game.done) finish(game.won);
  }
  function tick(now) {
    if (!game) return;
    const value = pressure(now);
    $('#needle').style.left = `${value * 99}%`;
    $('#pressure').textContent = `${Math.round(value * 100)}%`;
    $('#timer').textContent = `${Math.max(0, Math.ceil(90 - (now - started) / 1000))} s`;
    if (now - started >= 90000) { finish(false); return; }
    if (value >= 1) release(now);
    if (game) frame = requestAnimationFrame(tick);
  }
  function begin() {
    if (!game?.selected || game.done || holding !== null) return;
    holding = performance.now();
    duration = 1550 + Math.random() * 400;
    $('#message').textContent = 'Slip, når markøren rammer det blå felt.';
  }
  hold.addEventListener('pointerdown', (event) => { event.preventDefault(); hold.setPointerCapture(event.pointerId); begin(); });
  document.addEventListener('pointerup', () => release());
  document.addEventListener('pointercancel', () => { if (game) finish(false); });
  document.addEventListener('keydown', (event) => {
    if (!game) return;
    if (event.code === 'Escape') finish(false);
    if (event.code === 'Space') { event.preventDefault(); if (!event.repeat) begin(); }
  });
  document.addEventListener('keyup', (event) => { if (event.code === 'Space') release(); });
  $('#cancel').addEventListener('click', () => finish(false));
  window.addEventListener('blur', () => { if (game) finish(false); });
  window.addEventListener('message', ({ data }) => {
    if (data?.action === 'wheel:hide') { game = null; root.hidden = true; holding = null; cancelAnimationFrame(frame); return; }
    if (data?.action !== 'wheel:show') return;
    cancelAnimationFrame(frame);
    game = new Wheel();
    holding = null;
    started = performance.now();
    $('#title').textContent = data.label || 'Afmonter hjul';
    $('#bolts').replaceChildren();
    order.forEach((_, index) => {
      const angle = (index * 72 - 90) * Math.PI / 180;
      const bolt = document.createElement('button');
      bolt.dataset.index = index;
      bolt.style.left = `${50 + Math.cos(angle) * 16}%`;
      bolt.style.top = `${50 + Math.sin(angle) * 16}%`;
      bolt.setAttribute('aria-label', `Vælg bolt ${index + 1}`);
      bolt.addEventListener('click', () => {
        if (!game || holding !== null) return;
        const correct = game.select(index);
        update(correct ? 'Hold mellemrum eller knappen. Slip i det blå felt.' : 'Følg den markerede bolt i stjernemønsteret.');
        if (game.done) finish(false);
      });
      $('#bolts').append(bolt);
    });
    root.hidden = false;
    update('Vælg den markerede bolt.');
    $('#bolts button').focus();
    frame = requestAnimationFrame(tick);
  });
  if (typeof GetParentResourceName === 'function') {
    fetch(`https://${GetParentResourceName()}/ready`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: '{}' }).catch(() => {});
  }
}
