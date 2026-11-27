import React, { useEffect, useState, useRef, createContext, useContext } from 'react';
import { ColorInput, Checkbox, Select, Divider, DEFAULT_THEME, MantineProvider, Text, ThemeIcon, Paper, Switch, Button, Stack, Transition, useMantineTheme } from '@mantine/core';
import { FontAwesomeIcon } from '@fortawesome/react-fontawesome';
import { faDroplet, faGasPump, faHeartPulse, faMicrophone, faShieldHalved, faUtensils, faWalkieTalkie } from '@fortawesome/free-solid-svg-icons';

function Reveal({ visible, children }) {
  const content = useRef(children);
  if (visible) content.current = children;
  return <Transition mounted={visible} transition="fade" duration={180}>{(style) => <div style={style}>{content.current}</div>}</Transition>;
}

const LayoutContext = createContext(null);

function Movable({ id, children }) {
  const { editing, positions, save } = useContext(LayoutContext);
  const drag = useRef(null);
  const position = positions[id];
  const move = (event) => {
    if (!drag.current) return;
    const rect = event.currentTarget.getBoundingClientRect();
    save(id, {
      x: Math.max(0, Math.min(window.innerWidth - rect.width, event.clientX - drag.current.x)) / window.innerWidth * 100,
      y: Math.max(0, Math.min(window.innerHeight - rect.height, event.clientY - drag.current.y)) / window.innerHeight * 100,
    });
  };
  const end = () => { drag.current = null; };
  return <div className={`hud-element${editing ? ' hud-element-editing' : ''}`} data-element={id}
    style={position ? { position: 'fixed', left: `${position.x}vw`, top: `${position.y}vh`, zIndex: 2 } : undefined}
    onPointerDown={(event) => {
      if (!editing || event.button !== 0) return;
      event.preventDefault();
      const rect = event.currentTarget.getBoundingClientRect();
      drag.current = { x: event.clientX - rect.left, y: event.clientY - rect.top };
      event.currentTarget.setPointerCapture(event.pointerId);
    }} onPointerMove={move} onPointerUp={end} onPointerCancel={end} onLostPointerCapture={end}>
    {children}
  </div>;
}

function Meter({ label, icon, value, color }) {
  const theme = useMantineTheme();
  const low = label !== 'Armour' && value <= 20;

  return (
    <Movable id={label.toLowerCase()}><div className="meter" role="meter" aria-label={label} aria-valuemin={0} aria-valuemax={100} aria-valuenow={value}>
      <svg className="status-ring" viewBox="0 0 48 48" aria-hidden="true">
        <circle className="status-track" cx="24" cy="24" r="20" pathLength="100" strokeDasharray="75 100" />
        <circle cx="24" cy="24" r="20" pathLength="100" stroke={low ? theme.colors.red[4] : color} strokeDasharray={`${Math.max(0, Math.min(100, value)) * .75} 100`} opacity={value > 0 ? 1 : 0} />
      </svg>
      <span className="meter-icon"><FontAwesomeIcon icon={icon} /></span>
      <span className="meter-value">{value}%</span>
    </div></Movable>
  );
}

function Hud({ data, unit, map, size, colors }) {
  const theme = useMantineTheme();
  const accent = theme.fn.primaryColor();
  const { health, armour, food, water, voice, voiceRange, speed, fuel, inset, gear, navigation } = data;
  const voiceLabel = voice === 'radio' ? 'Transmitting on radio' : voice === 'talking' ? 'Talking' : 'Voice idle';

  const nav = navigation ? JSON.parse(navigation) : null;
  const distance = Number.isFinite(nav?.distance) && nav.distance >= 0 ? Math.round(nav.distance) : null;
  const distanceText = distance === null ? '' : `${distance >= 1000 ? (distance / 1000).toFixed(1) + ' km' : distance + ' m'} ${nav.distanceType === 'direct' ? 'direct to waypoint' : 'to destination'}`;
  const arrows = { 3: '↰', 4: '↱', 5: '↑', 6: '↰', 7: '↱' };

  return (
    <main className="hud" style={{ '--hud-scale': { small: 0.8, normal: 1, huge: 1.35 }[size], '--inset': `${inset}%`, '--accent': accent, '--surface': theme.colors.dark[8], '--text': '#ffffff', '--shadow': theme.shadows.sm, '--muted': '#ffffff', '--line': theme.colors.dark[4] }}>
      <Reveal visible={!!nav}>{nav && <section className="navigation" style={map ? { left: `${map.x * 100}%`, bottom: `calc(${(1 - map.y) * 100}% + 10px)`, width: `${map.w * 100}%` } : undefined} aria-label="Navigation"><span className="nav-arrow">{arrows[nav.direction] ?? '↑'}</span><div><strong>{nav.instruction}</strong><span>{distanceText}</span></div></section>}</Reveal>
      <section className="vitals" aria-label="Player status">
        <Meter label="Health" icon={faHeartPulse} value={health} color={/^#[0-9a-f]{6}$/i.test(colors.health) ? colors.health : theme.colors.teal[4]} />
        {armour > 0 && <Meter label="Armour" icon={faShieldHalved} value={armour} color={/^#[0-9a-f]{6}$/i.test(colors.armour) ? colors.armour : theme.colors.indigo[3]} />}
        {typeof food === 'number' && <Meter label="Food" icon={faUtensils} value={food} color={/^#[0-9a-f]{6}$/i.test(colors.food) ? colors.food : theme.colors.yellow[4]} />}
        {typeof water === 'number' && <Meter label="Water" icon={faDroplet} value={water} color={/^#[0-9a-f]{6}$/i.test(colors.water) ? colors.water : theme.colors.cyan[4]} />}
        <Movable id="voice"><span className="voice" data-active={voice !== 'idle'} role="img" aria-label={voiceRange ? `${voiceLabel}, ${voiceRange}` : voiceLabel}>
          <ThemeIcon size={24} radius="xl" variant="transparent" color={voice === 'idle' ? 'dark.0' : theme.primaryColor}>
            <FontAwesomeIcon icon={voice === 'radio' ? faWalkieTalkie : faMicrophone} />
          </ThemeIcon>
        </span></Movable>
      </section>
      <Reveal visible={typeof speed === 'number'}>{typeof speed === 'number' && (
        <section className="vehicle" aria-label="Vehicle status"><Movable id="speedometer">
          <div className="speed" role="img" aria-label={`Speed ${speed} ${unit}, gear ${gear}`}>
            <svg className="speed-dial" viewBox="0 0 100 100" aria-hidden="true">
              <circle className="speed-track" cx="50" cy="50" r="42" />
              {Array.from({ length: 13 }, (_, index) => (
                <line key={index} className="speed-tick" x1="85" y1="50" x2={index % 3 === 0 ? 82 : 83.5} y2="50" transform={`rotate(${index * 22.5} 50 50)`} />
              ))}
              <circle className="speed-progress" cx="50" cy="50" r="42" style={{ strokeDasharray: `${Math.max(0, Math.min((unit === 'mph' ? speed * 1.609344 : speed) / 240, 1)) * 198} 264` }} />
              <circle className="speed-limit" cx="50" cy="50" r="42" />
            </svg>
            <span className="speed-value">{speed}</span>
            <span className="speed-unit">{unit}</span>
            <span className="gear">{gear}</span>
            {typeof fuel === 'number' && <div className="speed-fuel" role="meter" aria-label="Fuel" aria-valuemin={0} aria-valuemax={100} aria-valuenow={fuel} data-low={fuel <= 20}>
              <FontAwesomeIcon icon={faGasPump} />
              <span className="fuel-track"><span style={{ width: `${Math.max(0, Math.min(100, fuel))}%` }} /></span>
              <span>{fuel}%</span>
            </div>}

          </div>
        </Movable></section>
      )}</Reveal>
    </main>
  );
}

async function nui(action, data = {}) {
  const response = await fetch(`https://${GetParentResourceName()}/${action}`, {
    method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data),
  });
  return response.json();
}

export function App({ request = nui, Preview = null }) {
  const [colors, setColors] = useState(() => {
    try { const saved = JSON.parse(localStorage.getItem('ox_hud:colors') || '{}'); return Object.fromEntries(Object.entries(saved).filter(([key, value]) => ['health', 'armour', 'food', 'water'].includes(key) && /^#[0-9a-f]{6}$/i.test(value))); } catch { return {}; }
  });
  useEffect(() => {
    const timer = setTimeout(() => {
      try { localStorage.setItem('ox_hud:colors', JSON.stringify(Object.fromEntries(Object.entries(colors).filter(([, value]) => /^#[0-9a-f]{6}$/i.test(value))))); } catch {}
    }, 150);
    return () => clearTimeout(timer);
  }, [colors]);
  const [hudSize, setHudSize] = useState(() => {
    try { const saved = localStorage.getItem('ox_hud:size'); return ['small', 'normal', 'huge'].includes(saved) ? saved : 'normal'; } catch { return 'normal'; }
  });
  useEffect(() => { try { localStorage.setItem('ox_hud:size', hudSize); } catch {} }, [hudSize]);
  const [editing, setEditing] = useState(false);
  const [positions, setPositions] = useState(() => {
    try {
      const saved = JSON.parse(localStorage.getItem('ox_hud:layout') || '{}');
      return Object.fromEntries(Object.entries(saved).filter(([, value]) => value && Number.isFinite(value.x) && Number.isFinite(value.y) && value.x >= 0 && value.x <= 100 && value.y >= 0 && value.y <= 100));
    } catch { return {}; }
  });
  useEffect(() => { try { localStorage.setItem('ox_hud:layout', JSON.stringify(positions)); } catch {} }, [positions]);
  const save = (id, value) => setPositions((current) => ({ ...current, [id]: value }));
  const [map, setMap] = useState(null);
  const [menu, setMenu] = useState(false);
  const [settings, setSettings] = useState({});
  const [data, setData] = useState(null);
  const [config, setConfig] = useState({});

  useEffect(() => {
    function update({ data: message }) {
      if (message?.action === 'ox_hud:update') setData((current) => ({ ...current, ...message.data }));
      if (message?.action === 'ox_hud:map') setMap(message.data);
      if (message?.action === 'ox_hud:menu') { setMenu(message.data); if (!message.data) setEditing(false); setSettings(message.settings ?? {}); }
    }

    window.addEventListener('message', update);
    request('map').then(setMap).catch(console.error);
    request('ready').then(setConfig).catch((error) => console.error('ox_hud NUI initialization failed', error));

    return () => window.removeEventListener('message', update);
  }, [request]);

  async function close() { setEditing(false); await request('close'); setMenu(false); }
  async function change(key, value) {
    const next = { ...settings, [key]: value };
    setSettings(next);
    const result = await request('settings', next);
    setConfig((current) => ({ ...current, ...result }));
  }
  useEffect(() => {
    const escape = (event) => { if (event.key === 'Escape' && menu) close(); };
    window.addEventListener('keydown', escape);
    return () => window.removeEventListener('keydown', escape);
  }, [menu]);

  const primaryColor = Object.hasOwn(DEFAULT_THEME.colors, config.primaryColor) ? config.primaryColor : 'blue';
  const primaryShade = Number.isInteger(config.primaryShade) ? Math.max(0, Math.min(9, config.primaryShade)) : 8;

  return (
    <MantineProvider theme={{ colorScheme: 'dark', fontFamily: 'Roboto, sans-serif', colors: { dark: ['#ffffff', '#ffffff', '#ffffff', '#5c5f66', '#373a40', '#2c2e33', '#25262b', '#1a1b1e', '#141517', '#101113'] }, shadows: { sm: '1px 1px 3px rgba(0, 0, 0, 0.5)' }, primaryColor, primaryShade }}>
      {Preview && <Preview />}
      <Transition mounted={!!data?.visible} transition="fade" duration={180}>{(style) => <div style={style}><LayoutContext.Provider value={{ editing, positions, save }}><Hud colors={colors} size={hudSize} data={data} map={map} unit={config.speedUnit ?? 'km/h'} /></LayoutContext.Provider></div>}</Transition>
      <Transition mounted={menu} transition={{ in: { opacity: 1, transform: 'translateX(0)' }, out: { opacity: 0, transform: 'translateX(4px)' }, common: {}, transitionProperty: 'opacity, transform' }} duration={180} timingFunction="ease">{(style) => <Paper style={{ ...style, pointerEvents: menu ? 'auto' : 'none' }} className="hud-menu" p="md" radius={6} shadow="sm"><Stack spacing="xs"><Text weight={700} size="lg">HUD settings</Text>
        {[['hidden', 'Hide HUD'], ['mph', 'Use miles per hour']].map(([key, label]) => <Switch key={key} label={label} checked={!!settings[key]} onChange={(event) => change(key, event.currentTarget.checked)} />)}
        <Select label="HUD size" value={hudSize} onChange={setHudSize} transition="pop-top-left" transitionDuration={180} data={[
          { value: 'small', label: 'Small' }, { value: 'normal', label: 'Normal' }, { value: 'huge', label: 'Huge' },
        ]} />
        <Divider label="Status colors" />
        <div className="hud-color-grid">{Object.entries({ health: '#38d9a9', armour: '#91a7ff', food: '#ffd43b', water: '#3bc9db' }).map(([key, fallback]) =>
          <ColorInput size="md" withinPortal dropdownZIndex={2000} withEyeDropper={false} swatchesPerRow={6} styles={{ dropdown: { pointerEvents: 'auto' }, saturation: { height: 180 }, thumb: { width: 20, height: 20 } }} key={key} label={key.charAt(0).toUpperCase() + key.slice(1)} format="hex" value={colors[key] ?? fallback} onChange={(value) => setColors((current) => ({ ...current, [key]: value }))} swatches={['#38d9a9', '#91a7ff', '#ffd43b', '#3bc9db', '#ff8787', '#ffffff']} />
        )}</div>
        <Divider />
        <Checkbox label="Move HUD elements" checked={editing} onChange={(event) => setEditing(event.currentTarget.checked)} />
        {editing && <Text size="sm" color="dimmed">Drag each status icon or the speedometer. Positions save automatically.</Text>}
        <div className="hud-reset-row">
          <Button compact variant="light" onClick={() => setColors({})}>Reset colors</Button>
          <Button compact variant="light" onClick={() => setPositions({})}>Reset positions</Button>
        </div>
        <Button onClick={close}>Done</Button></Stack></Paper>}</Transition>
    </MantineProvider>
  );
}

