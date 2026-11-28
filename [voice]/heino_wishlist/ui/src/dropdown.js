export function dropdown(select) {
  const controller = new AbortController();
  const listen = (node, event, fn) => node.addEventListener(event, fn, { signal: controller.signal });
  const wrapper = document.createElement('div');
  wrapper.className = 'dropdown';
  const trigger = document.createElement('button');
  trigger.type = 'button';
  trigger.className = 'dropdown-trigger';
  trigger.setAttribute('aria-haspopup', 'listbox');
  trigger.setAttribute('aria-label', select.getAttribute('aria-label') || select.parentElement.firstChild.textContent.trim());
  const menu = document.createElement('div');
  menu.className = 'dropdown-menu';
  menu.setAttribute('role', 'listbox');
  menu.hidden = true;
  select.before(wrapper);
  wrapper.append(select, trigger, menu);
  select.hidden = true;
  let open = false;
  let animation;
  function toggle(value) {
    open = value;
    animation?.cancel();
    trigger.setAttribute('aria-expanded', String(open));
    menu.hidden = false;
    const frames = [{ opacity: 0, transform: 'translateY(-5px) scale(.98)' }, { opacity: 1, transform: 'translateY(0) scale(1)' }];
    animation = menu.animate(open ? frames : frames.toReversed(), { duration: matchMedia('(prefers-reduced-motion: reduce)').matches ? 0 : 160, easing: 'ease-out' });
    animation.finished.then(() => { menu.hidden = !open; }).catch(() => {});
    if (open) menu.querySelector('[aria-selected="true"]')?.focus();
  }
  function sync() {
    trigger.textContent = select.selectedOptions[0]?.textContent || '';
    for (const button of menu.children) button.setAttribute('aria-selected', String(button.dataset.value === select.value));
  }
  for (const option of select.options) {
    const button = document.createElement('button');
    button.type = 'button';
    button.setAttribute('role', 'option');
    button.dataset.value = option.value;
    button.textContent = option.textContent;
    button.disabled = option.disabled;
    listen(button, 'click', () => {
      select.value = option.value;
      select.dispatchEvent(new Event('change', { bubbles: true }));
      sync();
      toggle(false);
      trigger.focus();
    });
    menu.append(button);
  }
  listen(trigger, 'click', () => toggle(!open));
  listen(wrapper, 'keydown', event => {
    if (event.key === 'Escape' && open) { event.preventDefault(); event.stopPropagation(); toggle(false); trigger.focus(); }
    if (['ArrowDown', 'ArrowUp', 'Home', 'End'].includes(event.key)) {
      event.preventDefault();
      if (!open) toggle(true);
      const buttons = [...menu.children].filter(button => !button.disabled);
      const index = buttons.indexOf(document.activeElement);
      const next = event.key === 'Home' ? 0 : event.key === 'End' ? buttons.length - 1 : (index + (event.key === 'ArrowUp' ? -1 : 1) + buttons.length) % buttons.length;
      buttons[next]?.focus();
    }
  });
  listen(document, 'pointerdown', event => { if (open && !wrapper.contains(event.target)) toggle(false); });
  listen(wrapper, 'focusout', event => { if (open && !wrapper.contains(event.relatedTarget)) toggle(false); });
  listen(select, 'change', sync);
  sync();
  trigger.setAttribute('aria-expanded', 'false');
  return { destroy() { controller.abort(); animation?.cancel(); wrapper.before(select); wrapper.remove(); select.hidden = false; } };
}
