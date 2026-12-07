'use strict';

const WIDTH = 1200;
const HEIGHT = 820;
const COLORS = { underground: '#b293ff', surface: '#65e8af', elevated: '#ffbc67', unknown: '#8c9cae' };
const NAMES = { underground: '지하', surface: '지상', elevated: '고가', mixed: '혼합', unknown: '미확인' };
const TOWERS = ['경비 초소', '산탄 포대', '전자기 교란기', '신호 감시탑', '선로 차단기', '관통 포대', '조명탄 발사대'];
const byId = (id) => document.getElementById(id);
const board = byId('board');
const ctx = board.getContext('2d');
const stationSelect = byId('station');
const terrain = new Image();

function mercator(lon, lat) {
  return [(lon + 180) / 360, (1 - Math.asinh(Math.tan(lat * Math.PI / 180)) / Math.PI) / 2];
}

function start(data) {
  const stations = data.stations;
  const ids = Object.keys(stations).sort((a, b) => stations[a].name.localeCompare(stations[b].name, 'ko'));
  const [west, south, east, north] = data.bounds;
  const [left, top] = mercator(west, north);
  const [right, bottom] = mercator(east, south);
  const scale = Math.min(WIDTH / (right - left), HEIGHT / (bottom - top));
  const dx = (WIDTH - (right - left) * scale) / 2;
  const dy = (HEIGHT - (bottom - top) * scale) / 2;
  const points = new Map(ids.map(id => {
    const [x, y] = mercator(stations[id].lon, stations[id].lat);
    return [id, [dx + (x - left) * scale, dy + (y - top) * scale]];
  }));

  const connections = data.connections.flatMap(edge => {
    return edge.lines.map(line => ({ ...edge, line, profile: edge.track_profile[line] }));
  });
  const limit = new Set(connections.map(edge => edge.line)).size * 4;
  const placed = new Map();
  const target = ids.find(id => stations[id].name === data.target_candidate);
  let selected = target ?? ids[0];
  let filter = 'all';
  let showLandmarks = true;
  const landmarks = window.DAEGU_LANDMARKS || [];
  let view = { scale: 1, x: 0, y: 0 };
  let pointer = null;

  const counts = Object.fromEntries(Object.keys(NAMES).map(type => [type, 0]));
  for (const { profile } of connections) counts[profile.type]++;
  for (const button of document.querySelectorAll('[data-filter]')) {
    const name = button.dataset.filter;
    if (name !== 'all') button.textContent = `${NAMES[name]} ${counts[name]}`;
    button.addEventListener('click', () => {
      filter = name;
      for (const control of document.querySelectorAll('[data-filter]')) {
        control.setAttribute('aria-pressed', String(control === button));
      }
      draw();
    });
  }
  byId('landmark-toggle').addEventListener('click', event => {
    showLandmarks = !showLandmarks;
    event.currentTarget.setAttribute('aria-pressed', String(showLandmarks));
    draw();
  });
  for (const id of ids) stationSelect.add(new Option(stations[id].name, id));
  for (const tower of TOWERS) byId('tower').add(new Option(tower, tower));
  stationSelect.disabled = false;
  stationSelect.addEventListener('change', () => select(stationSelect.value));
  byId('network-count').textContent = `${ids.length}개 역 · ${connections.length}개 노선별 연결`;

  function select(id) {
    selected = id;
    const s = stations[id];
    stationSelect.value = id;
    byId('station-name').textContent = s.name;
    byId('station-info').textContent = [
      ...s.lines, id === target ? '방어 목표 후보' : s.degree === 1 ? '유입점 후보' : s.lines.length > 1 ? '환승역' : '일반역',
    ].join(' · ');
    const list = byId('adjacent');
    list.replaceChildren();
    for (const edge of connections.filter(edge => edge.stations.includes(id))) {
      const forward = edge.stations[0] === id;
      const next = edge.stations[forward ? 1 : 0];
      const profile = edge.profile;
      let type = NAMES[profile.type];
      if (profile.type === 'mixed') {
        const sections = profile.game_sections.map(part => NAMES[part.type]);
        if (!forward) sections.reverse();
        type = `${sections.join(' → ')} · 50% 전환`;
      }
      const row = document.createElement('li');
      const control = document.createElement('button');
      control.type = 'button';
      control.textContent = `${stations[next].name} · ${edge.line} · ${type}`;
      control.addEventListener('click', () => select(next));
      row.append(control);
      list.append(row);
    }
    byId('budget').textContent = `${placed.size} / ${limit}`;
    byId('place').disabled = placed.has(id) || placed.size >= limit;
    byId('place').textContent = placed.has(id) ? `${placed.get(id)} 배치됨` : '이 역에 배치';
    byId('remove').hidden = !placed.has(id);
    draw();
  }

  function stroke(a, b, type, active) {
    ctx.strokeStyle = active ? COLORS[type] : '#526476';
    ctx.lineWidth = active ? 4 : 2;
    ctx.globalAlpha = active ? 1 : .55;
    ctx.setLineDash(active ? [] : [3, 5]);
    ctx.beginPath();
    ctx.moveTo(...a);
    ctx.lineTo(...b);
    ctx.stroke();
    ctx.setLineDash([]);
    ctx.globalAlpha = 1;
  }

  function dot(x, y, radius, fill, outline) {
    ctx.beginPath();
    ctx.arc(x, y, radius, 0, Math.PI * 2);
    ctx.fillStyle = fill;
    ctx.fill();
    ctx.strokeStyle = outline;
    ctx.lineWidth = 1.5;
    ctx.stroke();
  }

  function draw() {
    const ratio = window.devicePixelRatio || 1;
    const display = board.getBoundingClientRect();
    const w = Math.round(display.width * ratio);
    const h = Math.round(display.height * ratio);
    if (!w || !h) return;
    if (board.width !== w || board.height !== h) {
      board.width = w;
      board.height = h;
    }
    ctx.setTransform(w / WIDTH, 0, 0, h / HEIGHT, 0, 0);
    ctx.fillStyle = '#202e36';
    ctx.fillRect(0, 0, WIDTH, HEIGHT);
    ctx.translate(70, 105);
    ctx.transform(1, 0, -.16, .72, 0, 0);
    ctx.translate(view.x, view.y);
    ctx.scale(view.scale, view.scale);
    if (terrain.complete && terrain.naturalWidth) ctx.drawImage(terrain, 0, 0, WIDTH, HEIGHT);
    for (const edge of connections) {
      const [a, b] = edge.stations.map(id => points.get(id));
      const { type, game_sections: parts } = edge.profile;
      if (type !== 'mixed') {
        stroke(a, b, type, filter === 'all' || filter === type);
        continue;
      }
      const half = a.map((coordinate, i) => (coordinate + b[i]) / 2);
      const visible = part => filter === 'all' || filter === 'mixed' || filter === part.type;
      stroke(a, half, parts[0].type, visible(parts[0]));
      stroke(half, b, parts[1].type, visible(parts[1]));
      if (visible(parts[0]) || visible(parts[1])) dot(...half, 2.6, '#f7f4ff', '#203039');
    }
    if (showLandmarks) {
      for (const landmark of landmarks) {
        const [mx, my] = mercator(landmark.lon, landmark.lat);
        const x = dx + (mx - left) * scale;
        const y = dy + (my - top) * scale;
        if (landmark.type === 'townhall' && view.scale < 1.6) continue;
        ctx.fillStyle = landmark.type === 'townhall' ? '#9bd6ec' : '#ffcb82';
        ctx.fillRect(x - 3, y - 3, 6, 6);
        if (view.scale >= 1.6) {
          ctx.font = '600 11px system-ui, sans-serif';
          ctx.lineWidth = 4; ctx.strokeStyle = '#101f2a';
          ctx.strokeText(landmark.name, x + 7, y - 4);
          ctx.fillText(landmark.name, x + 7, y - 4);
        }
      }
    }
    const labels = [];
    const order = [...ids].sort((a, b) => rank(b) - rank(a));
    function rank(id) {
      return (id === selected ? 100 : 0) + (id === target || placed.has(id) ? 20 : 0)
        + (stations[id].lines.length > 1 || stations[id].degree === 1 ? 10 : 0);
    }
    ctx.font = '600 12px system-ui, sans-serif';
    for (const id of order) {
      const [x, y] = points.get(id);
      const important = rank(id);
      const endpoint = stations[id].degree === 1;
      const fill = id === target ? '#ffcb82' : placed.has(id) ? '#65e8af' : endpoint ? '#ff91ab' : '#eef5fa';
      if (id === selected || id === target || placed.has(id)) {
        dot(x, y, id === selected ? 12 : 9, 'rgba(255,203,130,.16)', '#ffcb82');
      }
      dot(x, y, id === selected ? 7 : important >= 10 ? 5.8 : 4, fill, '#132537');
      if (important < 10 && view.scale < 1.55) continue;
      const text = stations[id].name;
      const box = { x: x + 9, y: y - 14, w: ctx.measureText(text).width, h: 14 };
      if (labels.some(p => box.x < p.x + p.w && box.x + box.w > p.x && box.y < p.y + p.h && box.y + box.h > p.y)) continue;
      labels.push(box);
      ctx.lineWidth = 4;
      ctx.strokeStyle = '#101f2a';
      ctx.lineJoin = 'round';
      ctx.strokeText(text, box.x, box.y + 11);
      ctx.fillStyle = fill;
      ctx.fillText(text, box.x, box.y + 11);
    }
  }

  function zoom(factor, x = WIDTH / 2, y = HEIGHT / 2) {
    const next = Math.min(4, Math.max(1, view.scale * factor));
    const r = next / view.scale;
    view = { scale: next, x: x - (x - view.x) * r, y: y - (y - view.y) * r };
    constrain();
    draw();
  }
  function constrain() {
    view.x = Math.min(0, Math.max(WIDTH * (1 - view.scale), view.x));
    view.y = Math.min(0, Math.max(HEIGHT * (1 - view.scale), view.y));
  }
  function local(event) {
    const r = board.getBoundingClientRect();
    const x = (event.clientX - r.left) * WIDTH / r.width;
    const y = ((event.clientY - r.top) * HEIGHT / r.height - 105) / .72;
    return [x - 70 + .16 * y, y];
  }
  board.addEventListener('pointerdown', event => {
    if (pointer) return;
    const [x, y] = local(event);
    pointer = { id: event.pointerId, x, y, vx: view.x, vy: view.y, dragged: false };
    board.setPointerCapture(event.pointerId);
  });
  board.addEventListener('pointermove', event => {
    if (pointer?.id !== event.pointerId) return;
    const [x, y] = local(event);
    if (Math.hypot(x - pointer.x, y - pointer.y) > 5) pointer.dragged = true;
    if (!pointer.dragged) return;
    board.classList.add('dragging');
    view.x = pointer.vx + x - pointer.x;
    view.y = pointer.vy + y - pointer.y;
    constrain();
    draw();
  });
  function release(event, allowPick) {
    if (pointer?.id !== event.pointerId) return;
    if (allowPick && !pointer.dragged) {
      const [x, y] = local(event);
      let best;
      let distance = 25;
      for (const [id, [px, py]] of points) {
        const d = Math.hypot(x - px * view.scale - view.x, y - py * view.scale - view.y);
        if (d < distance) { best = id; distance = d; }
      }
      if (best) select(best);
    }
    pointer = null;
    board.classList.remove('dragging');
  }
  board.addEventListener('pointerup', event => release(event, true));
  board.addEventListener('pointercancel', event => release(event, false));
  byId('zoom-in').addEventListener('click', () => zoom(1.35));
  byId('zoom-out').addEventListener('click', () => zoom(1 / 1.35));
  byId('reset-view').addEventListener('click', () => { view = { scale: 1, x: 0, y: 0 }; draw(); });
  byId('place').addEventListener('click', () => {
    if (placed.has(selected) || placed.size >= limit) return;
    placed.set(selected, byId('tower').value);
    byId('status').textContent = `${stations[selected].name}에 ${placed.get(selected)} 배치`;
    select(selected);
  });
  byId('remove').addEventListener('click', () => {
    placed.delete(selected);
    byId('status').textContent = `${stations[selected].name} 배치 취소`;
    select(selected);
  });
  new ResizeObserver(draw).observe(board);
  terrain.addEventListener('load', draw);
  terrain.src = window.DAEGU_TERRAIN ?? 'daegu-terrain.png';
  select(selected);
}

const dataset = window.DAEGU_NETWORK
  ? Promise.resolve(window.DAEGU_NETWORK)
  : fetch('../design/daegu-stations.json').then(response => {
      if (!response.ok) throw new Error(String(response.status));
      return response.json();
    });

dataset.then(start).catch(() => {
  byId('station-name').textContent = '지도 데이터를 불러오지 못했습니다';
  byId('status').textContent = '저장소 버전은 로컬 HTTP 서버에서 열어 주세요.';
});
