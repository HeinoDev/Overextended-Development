const player = {
  visible: true, health: 89, armour: 50, food: 76, water: 65,
  voice: 'idle', voiceRange: 'Normal', speed: false, fuel: false, gear: false,
  inset: 2, navigation: false,
};
let settings = { hidden: false, mph: false };
let current = { ...player, visible: false };

function send(action, data, extra = {}) {
  window.dispatchEvent(new MessageEvent('message', { data: { action, data, ...extra } }));
}

export function debug(scene) {
  if (typeof GetParentResourceName === 'function') return;
  if (scene === 'menu') {
    send('ox_hud:menu', true, { settings });
    return;
  }
  current = { ...player, visible: scene !== 'hide' && !settings.hidden };
  if (scene === 'vehicle' || scene === 'navigation') {
    Object.assign(current, { speed: settings.mph ? 55 : 89, fuel: 68, gear: '2' });
  }
  if (scene === 'low') Object.assign(current, { health: 15, armour: 0, food: 10, water: 8 });
  if (scene === 'talking' || scene === 'radio') current.voice = scene;
  if (scene === 'navigation') current.navigation = JSON.stringify({ direction: 2, instruction: 'Waypoint', distance: 250, distanceType: 'destination' });
  send('ox_hud:update', current);
}

export async function previewRequest(action, data = {}) {
  if (typeof GetParentResourceName === 'function') return {};
  if (action === 'map') return { x: 0.02, y: 0.78, w: 0.14, h: 0.19 };
  if (action === 'settings') {
    const previousUnit = settings.mph;
    settings = { ...data };
    if (typeof current.speed === 'number' && previousUnit !== settings.mph) {
      current.speed = Math.round(current.speed * (settings.mph ? 1 / 1.609344 : 1.609344));
    }
    current.visible = !settings.hidden;
    send('ox_hud:update', { ...current });
  }
  return { speedUnit: settings.mph ? 'mph' : 'km/h' };
}
