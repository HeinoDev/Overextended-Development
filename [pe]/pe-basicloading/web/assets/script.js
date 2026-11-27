import { BACKGROUND_IMAGES, BACKGROUND_CHANGE_INTERVAL, LOADSCREEN_TIPS, TIP_CHANGE_INTERVAL, MUSIC_ENABLED, MUSIC_FILE_NAME, MUSIC_START_VOLUME } from '../config.js';

const audio = document.querySelector('#audio');
const music = document.querySelector('#music');
const background = document.querySelector('#background');
const nextBackground = background.cloneNode();
nextBackground.removeAttribute('id');
nextBackground.className = 'background';
background.className = 'background';
background.after(nextBackground);
let activeBackground = nextBackground;
let image = 0;
let tip = 0;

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
function changeTip() {
  document.querySelector('#tip').textContent = LOADSCREEN_TIPS[tip++ % LOADSCREEN_TIPS.length] || '';
}
function updateMusic() {
  music.textContent = audio.paused ? 'Play music' : 'Pause music';
}
function toggleMusic() {
  if (audio.paused) audio.play().catch(updateMusic);
  else audio.pause();
}

music.hidden = !MUSIC_ENABLED;
if (MUSIC_ENABLED) {
  audio.src = 'music/' + MUSIC_FILE_NAME;
  audio.volume = MUSIC_START_VOLUME;
  audio.play().catch(updateMusic);
}
audio.addEventListener('play', updateMusic);
audio.addEventListener('pause', updateMusic);
music.addEventListener('click', toggleMusic);
window.addEventListener('keydown', (event) => {
  if (!MUSIC_ENABLED) return;
  if (event.code === 'KeyP') toggleMusic();
  if (event.code === 'KeyW') audio.volume = Math.min(1, audio.volume + 0.05);
  if (event.code === 'KeyS') audio.volume = Math.max(0, audio.volume - 0.05);
});
window.addEventListener('message', ({ data }) => {
  if (data.eventName === 'loadProgress') {
    const progress = Math.max(0, Math.min(1, Number(data.loadFraction) || 0));
    document.querySelector('#progress').value = progress;
    document.querySelector('#percentage').textContent = Math.round(progress * 100) + '%';
    document.querySelector('#status').textContent = progress >= 1 ? 'Starter udviklingsserver' : 'Indlæser ressourcer';
  }
  if (data.fullyLoaded) { audio.pause(); document.body.classList.add('finished'); }
});
changeBackground();
changeTip();
setInterval(changeBackground, BACKGROUND_CHANGE_INTERVAL);
setInterval(changeTip, TIP_CHANGE_INTERVAL);
