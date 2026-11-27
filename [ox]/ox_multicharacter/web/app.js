const selector = document.querySelector('#selector');
const cards = document.querySelector('#characters');
const play = document.querySelector('#play');
const name = document.querySelector('#selected-name');
const error = document.querySelector('#error');
let characters = [];
let selected = null;
let pending = false;

async function request(action, data = {}) {
  const response = await fetch(`https://${GetParentResourceName()}/${action}`, {
    method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data),
  });
  if (!response.ok) throw new Error('NUI request failed');
  return response.json();
}

function renderSelection() {
  const current = characters.find((character) => character.slot === selected);
  for (const card of cards.children) {
    card.setAttribute('aria-pressed', String(Number(card.dataset.slot) === selected));
    card.disabled = pending;
  }
  name.textContent = current?.empty ? 'En ny begyndelse' : current?.name ?? '';
  play.textContent = current?.empty ? 'Opret karakter' : 'Spil';
  play.disabled = pending || !current;
}

async function focus(slot) {
  if (pending || slot === selected) return;
  pending = true;
  error.hidden = true;
  renderSelection();
  try {
    const result = await request('focus', { slot });
    if (!result.success) throw new Error('Selection rejected');
    selected = slot;
  } catch {
    error.hidden = false;
  } finally {
    pending = false;
    renderSelection();
  }
}

window.addEventListener('message', ({ data }) => {
  if (data?.action === 'characters:hide') {
    selector.hidden = true;
    return;
  }
  if (data?.action !== 'characters:show') return;
  characters = data.characters;
  selected = data.selected;
  pending = false;
  cards.replaceChildren();
  for (const character of characters) {
    const card = document.createElement('button');
    card.type = 'button';
    card.className = character.empty ? 'card empty' : 'card';
    card.dataset.slot = character.slot;
    const caption = document.createElement('span');
    caption.className = 'caption';
    caption.textContent = character.empty ? '+' : 'Karakter';
    const title = document.createElement('strong');
    title.textContent = character.name;
    card.append(caption, title);
    card.addEventListener('click', () => focus(character.slot));
    cards.append(card);
  }
  selector.hidden = false;
  error.hidden = true;
  renderSelection();
});

play.addEventListener('click', async () => {
  if (pending || selected === null) return;
  pending = true;
  error.hidden = true;
  renderSelection();
  try {
    const result = await request('play', { slot: selected });
    if (!result.success) throw new Error('Selection rejected');
  } catch {
    error.hidden = false;
  } finally {
    pending = false;
    renderSelection();
  }
});

if (typeof GetParentResourceName === 'function') request('ready').catch(() => { error.hidden = false; });
