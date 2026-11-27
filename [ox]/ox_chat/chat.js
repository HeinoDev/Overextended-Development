(() => {
  window.oxChatCleanup?.();
const motion = window.matchMedia('(prefers-reduced-motion: reduce)');
const states = new WeakMap();
const observers = [];
const closingNodes = new Set();

function watchInput(input) {
  if (states.has(input)) return;
  let visible = getComputedStyle(input).display !== 'none';
  states.set(input, true);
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

function findInput() {
  document.querySelectorAll('#app .chat-input').forEach(watchInput);
  document.querySelectorAll('#app .msg:not([data-time])').forEach((message) => {
    message.dataset.time = new Date().toLocaleTimeString('da-DK', { hour: '2-digit', minute: '2-digit' });
  });
}
const rootObserver = new MutationObserver(findInput);
rootObserver.observe(document.body, { childList: true, subtree: true });
observers.push(rootObserver);
window.oxChatCleanup = () => { observers.forEach((observer) => observer.disconnect()); closingNodes.forEach((node) => node.remove()); };
findInput();

})();
