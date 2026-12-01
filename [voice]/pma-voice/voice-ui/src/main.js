import { mount } from 'svelte';
import App from './App.svelte';

mount(App, { target: document.getElementById('app') });
if (typeof GetParentResourceName === 'function') {
	fetch('https://' + GetParentResourceName() + '/uiReady', { method: 'POST' });
}
