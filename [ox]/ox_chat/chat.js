(() => {
  window.oxChatCleanup?.();
const motion = window.matchMedia('(prefers-reduced-motion: reduce)');
const states = new WeakSet();
const observers = [];
const closingNodes = new Set();

function watchInput(input) {
  if (states.has(input)) return;
  let visible = getComputedStyle(input).display !== 'none';
  states.add(input);
  const observer = new MutationObserver(() => {
    const next = getComputedStyle(input).display !== 'none';
    if (next === visible) return;
    visible = next;
    if (motion.matches) return;
    if (next) {
      input.animate([{ opacity: 0, transform: 'translateY(-4px)' }, { opacity: 1, transform: 'translateY(0)' }], { duration: 180, easing: 'ease-out' });
    } else {
      const closing = input.cloneNode(true);
      closing.removeAttribute('id');
      closing.setAttribute('aria-hidden', 'true');
      closing.inert = true;
      closing.style.display = 'block';
      closing.style.pointerEvents = 'none';
      document.body.append(closing);
      closingNodes.add(closing);
      const animation = closing.animate([{ opacity: 1, transform: 'translateY(0)' }, { opacity: 0, transform: 'translateY(-4px)' }], { duration: 160, easing: 'ease-in', fill: 'forwards' });
      animation.onfinish = () => { closing.remove(); closingNodes.delete(closing); };
    }
  });
  observer.observe(input, { attributes: true, attributeFilter: ['style'] });
  observers.push(observer);
}

const timestamp = new Intl.DateTimeFormat('da-DK', { hour: '2-digit', minute: '2-digit' });
function enhanceElement(node) {
  if (node.matches('.chat-input')) watchInput(node);
  if (node.matches('.msg') && !node.hasAttribute('data-time')) node.dataset.time = timestamp.format(new Date());
}
function enhance(node) {
  enhanceElement(node);
  node.querySelectorAll('.chat-input, .msg:not([data-time])').forEach(enhanceElement);
}
const rootObserver = new MutationObserver((records) => {
  for (const record of records) {
    for (const node of record.addedNodes) {
      if (node instanceof Element && node.closest('#app')) enhance(node);
    }
  }
});
rootObserver.observe(document.body, { childList: true, subtree: true });
observers.push(rootObserver);
window.oxChatCleanup = () => { observers.forEach((observer) => observer.disconnect()); closingNodes.forEach((node) => node.remove()); };
const app = document.getElementById('app');
if (app) enhance(app);

})();
