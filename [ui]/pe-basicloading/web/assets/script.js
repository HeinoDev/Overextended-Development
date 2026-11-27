import { BACKGROUND_IMAGES, BACKGROUND_CHANGE_INTERVAL } from '../config.js';

const background = document.querySelector('#background');
const nextBackground = background.cloneNode();
nextBackground.removeAttribute('id');
nextBackground.className = 'background';
background.className = 'background';
background.after(nextBackground);
let activeBackground = nextBackground;
let image = 0;

function changeBackground() {
  if (!BACKGROUND_IMAGES.length) return;
  const url = 'backgrounds/' + BACKGROUND_IMAGES[image++ % BACKGROUND_IMAGES.length];
  const preload = new Image();
  preload.onload = () => {
    const target = activeBackground === background ? nextBackground : background;
    target.style.backgroundImage = `url("${url}")`;
    target.classList.add('active');
    activeBackground.classList.remove('active');
    activeBackground = target;
  };
  preload.src = url;
}
window.addEventListener('message', ({ data }) => {
  if (data.eventName === 'loadProgress') {
    const progress = Math.max(0, Math.min(1, Number(data.loadFraction) || 0));
    document.querySelector('#progress').value = progress;
    document.querySelector('#percentage').textContent = Math.round(progress * 100) + '%';
    document.querySelector('#status').textContent = progress >= 1 ? 'Starter udviklingsserver' : 'Indlæser ressourcer';
  }
  if (data.fullyLoaded) { document.body.classList.add('finished'); }
});
changeBackground();
setInterval(changeBackground, BACKGROUND_CHANGE_INTERVAL);
