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
const progressBar = document.querySelector('#progress');
const percentage = document.querySelector('#percentage');
const status = document.querySelector('#status');
let startingGame = false;

window.addEventListener('message', ({ data }) => {
  if (!data) return;
  if (data.eventName === 'loadProgress' && !startingGame) {
    const progress = Math.max(0, Math.min(1, Number(data.loadFraction) || 0));
    progressBar.value = progress;
    percentage.textContent = Math.round(progress * 100) + '%';
    status.textContent = 'Indlæser ressourcer';
  }
  if (data.eventName === 'startInitFunction' || (data.eventName === 'loadProgress' && data.loadFraction >= 1)) {
    startingGame = true;
    progressBar.removeAttribute('value');
    percentage.hidden = true;
    status.textContent = 'Starter spillet';
  }
  if (data.fullyLoaded) document.body.classList.add('finished');
});

changeBackground();
setInterval(changeBackground, BACKGROUND_CHANGE_INTERVAL);
