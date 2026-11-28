import { mount } from 'svelte';
import App from './App.svelte';
import './style.css';
let booted = false;
function boot() {
    if (booted) return;
    booted = true;
    document.documentElement.style.visibility = 'visible';
    document.body.style.visibility = 'visible';
    mount(App, { target: document.getElementById('app') });
}
window.addEventListener('message', event => { if (event.data === 'componentsLoaded') boot(); });
if (window.componentsLoaded || typeof window.invokeNative === 'undefined') boot();
