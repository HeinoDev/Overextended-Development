import './prompt.css';

const prompt = document.createElement('div');
prompt.id = 'door-prompt';
prompt.hidden = true;
prompt.dataset.visible = 'false';
prompt.innerHTML = `<div class="door-prompt-card"><kbd>E</kbd><svg width="15" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path class="door-prompt-shackle"/><rect x="5" y="10" width="14" height="11" rx="2"/><path d="M12 14v3"/></svg><span class="door-prompt-label"></span></div>`;
document.body.append(prompt);
const label = prompt.querySelector('.door-prompt-label');
const shackle = prompt.querySelector('.door-prompt-shackle');
const reducedMotion = matchMedia('(prefers-reduced-motion: reduce)');
let closeTimer;
let staleTimer;
let openFrame;

function hide() {
  clearTimeout(staleTimer);
  cancelAnimationFrame(openFrame);
  prompt.dataset.visible = 'false';
  clearTimeout(closeTimer);
  closeTimer = setTimeout(() => { prompt.hidden = true; }, reducedMotion.matches ? 0 : 170);
}

window.addEventListener('message', ({ data: message }) => {
  if (message?.action !== 'doorPrompt') return;
  const data = message.data;
  if (!data || !Number.isFinite(data.x) || !Number.isFinite(data.y)) return hide();
  clearTimeout(closeTimer);
  clearTimeout(staleTimer);
  if (label.textContent !== data.label) label.textContent = data.label;
  const shape = data.locked ? 'M8 10V6a4 4 0 0 1 8 0v4' : 'M8 10V6a4 4 0 0 1 7.5-2';
  if (shackle.getAttribute('d') !== shape) shackle.setAttribute('d', shape);
  prompt.style.left = `clamp(min(142px, 44vw), ${data.x * 100}%, calc(100% - min(142px, 44vw)))`;
  prompt.style.top = `clamp(80px, ${data.y * 100}%, calc(100% - 12px))`;
  if (prompt.hidden || prompt.dataset.visible !== 'true') {
    prompt.hidden = false;
    cancelAnimationFrame(openFrame);
    openFrame = requestAnimationFrame(() => { prompt.dataset.visible = 'true'; });
  }
  staleTimer = setTimeout(hide, 500);
});
