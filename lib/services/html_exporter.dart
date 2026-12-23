import 'dart:convert';
import 'package:pocket_forge/models/game_project.dart';

/// Compiles a GameProject into a self-contained single-file HTML5 game
/// with ordered Layers (Parallax BG, Multi-Tile, Entities, Foreground, UI/HUD),
/// GB Studio Global & Local Variables, embedded custom TTF/OTF @font-face fonts,
/// Web Audio retro synth, and responsive Portrait/Landscape touch gamepad + keyboard controls.
class HtmlExporter {
  static String generateStandaloneHtml(GameProject project) {
    final safeTitle = _escapeHtml(project.name);
    final projectJson = jsonEncode(project.toJson()).replaceAll('</', r'<\/');

    // Generate @font-face rules for any imported custom TTF/OTF fonts
    final fontCss = StringBuffer();
    for (final f in project.fonts) {
      if (!f.isBuiltin && f.fileBase64 != null && f.fileBase64!.isNotEmpty) {
        final fmt = f.format.toLowerCase() == 'otf' ? 'opentype' : 'truetype';
        final mime = f.format.toLowerCase() == 'otf' ? 'font/otf' : 'font/ttf';
        fontCss.writeln(
          "@font-face{font-family:'${f.familyName}';src:url('data:$mime;base64,${f.fileBase64}') format('$fmt');}",
        );
      }
    }
    final activeFont = project.resolveDefaultFont();
    final cssFontFamily = activeFont.isBuiltin
        ? "monospace, 'Noto Sans', sans-serif"
        : "'${activeFont.familyName}', monospace, sans-serif";

    return '''<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width,initial-scale=1.0,maximum-scale=1.0,user-scalable=no">
<title>$safeTitle — PocketForge</title>
<style>
$fontCss
*{box-sizing:border-box;user-select:none;-webkit-user-select:none;touch-action:manipulation;}
html,body{margin:0;padding:0;width:100%;height:100%;background:#0e101a;color:#eef2ff;font-family:$cssFontFamily;overflow:hidden;}
#app{display:flex;flex-direction:column;width:100%;height:100%;align-items:center;justify-content:space-between;padding:8px;gap:8px;}
#screen-wrap{position:relative;flex:1;width:100%;display:flex;align-items:center;justify-content:center;min-height:0;}
canvas{background:#000;image-rendering:pixelated;image-rendering:crisp-edges;border:2px solid #3a4466;border-radius:8px;max-width:100%;max-height:100%;}
#dlg-box{position:absolute;left:50%;bottom:10px;transform:translateX(-50%);width:min(94%,480px);background:rgba(16,19,34,0.94);border:2px solid #c0cbdc;border-radius:8px;padding:10px 12px;display:none;z-index:10;}
#dlg-speaker{color:#fee761;font-weight:bold;font-size:13px;margin-bottom:4px;}
#dlg-text{font-size:14px;line-height:1.35;white-space:pre-wrap;}
#dlg-hint{font-size:11px;color:#8b9bb4;text-align:right;margin-top:6px;}
#choice-box{position:absolute;left:50%;top:50%;transform:translate(-50%,-50%);width:min(90%,380px);background:rgba(16,19,34,0.96);border:2px solid #2ce8f5;border-radius:10px;padding:12px;display:none;z-index:15;}
#choice-prompt{color:#fee761;font-weight:bold;margin-bottom:10px;font-size:14px;}
.choice-btn{display:block;width:100%;margin:6px 0;padding:10px;background:#262b44;color:#fff;border:1px solid #5a6988;border-radius:6px;text-align:left;font-family:inherit;font-size:14px;cursor:pointer;}
.choice-btn:active,.choice-btn.sel{background:#0099db;border-color:#fff;}
#controls{display:flex;width:100%;max-width:540px;justify-content:space-between;align-items:center;padding:4px 8px 10px;}
.dpad{display:grid;grid-template-columns:52px 52px 52px;grid-template-rows:52px 52px 52px;gap:4px;}
.pad-btn{background:#262b44;color:#eef2ff;border:2px solid #5a6988;border-radius:10px;font-size:18px;font-weight:bold;display:flex;align-items:center;justify-content:center;}
.pad-btn:active,.pad-btn.active{background:#0099db;border-color:#fff;}
.ab-wrap{display:flex;gap:14px;align-items:center;}
.ab-btn{width:62px;height:62px;border-radius:50%;border:2px solid #fff;font-size:20px;font-weight:bold;color:#fff;display:flex;align-items:center;justify-content:center;}
#btn-a{background:#e43b44;}
#btn-b{background:#feae34;color:#181425;}
#btn-restart{position:absolute;top:10px;right:12px;background:#262b44;color:#fff;border:1px solid #5a6988;border-radius:6px;padding:5px 10px;font-size:12px;z-index:20;}
@media (orientation: landscape) and (max-height: 540px) {
  #app{flex-direction:row;padding:4px 10px;}
  #controls{position:fixed;inset:0;max-width:none;pointer-events:none;padding:12px;}
  .dpad,.ab-wrap{pointer-events:auto;opacity:0.86;}
}
</style>
</head>
<body>
<div id="app">
  <button id="btn-restart" onclick="resetGame()">↻ Restart</button>
  <div id="screen-wrap">
    <canvas id="game"></canvas>
    <div id="dlg-box" onclick="pressA()">
      <div id="dlg-speaker"></div>
      <div id="dlg-text"></div>
      <div id="dlg-hint">▼ A / Tap</div>
    </div>
    <div id="choice-box">
      <div id="choice-prompt"></div>
      <div id="choice-list"></div>
    </div>
  </div>
  <div id="controls">
    <div class="dpad">
      <div></div><div class="pad-btn" data-dir="up">▲</div><div></div>
      <div class="pad-btn" data-dir="left">◀</div><div></div><div class="pad-btn" data-dir="right">▶</div>
      <div></div><div class="pad-btn" data-dir="down">▼</div><div></div>
    </div>
    <div class="ab-wrap">
      <div id="btn-b" class="ab-btn">B</div>
      <div id="btn-a" class="ab-btn">A</div>
    </div>
  </div>
</div>
<script>
const PROJECT = $projectJson;
const ACTIVE_FONT = "$cssFontFamily";
const canvas = document.getElementById('game');
const ctx = canvas.getContext('2d');
canvas.width = PROJECT.resolutionWidth || 256;
canvas.height = PROJECT.resolutionHeight || 144;
ctx.imageSmoothingEnabled = false;

const spriteCanvases = {};
const tilesetCanvases = {};
const bgImages = {};
const layerImages = {};
let audioCtx = null;

function argbToCss(argb){
  const a = ((argb >>> 24) & 255) / 255;
  const r = (argb >>> 16) & 255;
  const g = (argb >>> 8) & 255;
  const b = argb & 255;
  return 'rgba(' + r + ',' + g + ',' + b + ',' + a + ')';
}

function buildAssets(){
  const pal = PROJECT.palette || [];
  (PROJECT.sprites || []).forEach(s => {
    if (s.pngBase64) {
      const img = new Image(); img.src = 'data:image/png;base64,' + s.pngBase64; spriteCanvases[s.id] = img;
    } else if (s.pixelFrames && s.pixelFrames.length) {
      const fw = s.frameWidth || 16, fh = s.frameHeight || 16;
      const c = document.createElement('canvas'); c.width = fw * s.pixelFrames.length; c.height = fh;
      const x = c.getContext('2d');
      s.pixelFrames.forEach((frame, f) => {
        for (let py = 0; py < fh; py++) for (let px = 0; px < fw; px++) {
          const ci = frame[py * fw + px];
          if (ci >= 0 && pal[ci] != null) { x.fillStyle = argbToCss(pal[ci]); x.fillRect(f * fw + px, py, 1, 1); }
        }
      });
      spriteCanvases[s.id] = c;
    }
  });
  (PROJECT.tilesets || []).forEach(ts => {
    if (ts.pngBase64) {
      const img = new Image(); img.src = 'data:image/png;base64,' + ts.pngBase64; tilesetCanvases[ts.id] = img;
    } else if (ts.pixelTiles && ts.pixelTiles.length) {
      const sz = ts.tileSize || 16;
      const c = document.createElement('canvas'); c.width = sz * ts.pixelTiles.length; c.height = sz;
      const x = c.getContext('2d');
      ts.pixelTiles.forEach((tile, t) => {
        for (let py = 0; py < sz; py++) for (let px = 0; px < sz; px++) {
          const ci = tile[py * sz + px];
          if (ci >= 0 && pal[ci] != null) { x.fillStyle = argbToCss(pal[ci]); x.fillRect(t * sz + px, py, 1, 1); }
        }
      });
      tilesetCanvases[ts.id] = c;
    }
  });
  (PROJECT.scenes || []).forEach(sc => {
    if (sc.backgroundPngBase64) { const img = new Image(); img.src = 'data:image/png;base64,' + sc.backgroundPngBase64; bgImages[sc.id] = img; }
    (sc.layers || []).forEach(l => {
      if (l.pngBase64) { const img = new Image(); img.src = 'data:image/png;base64,' + l.pngBase64; layerImages[sc.id + ':' + l.id] = img; }
    });
  });
}

function playAudioId(id){
  const asset = (PROJECT.audioAssets || []).find(a => a.id === id);
  if (!asset) return;
  if (asset.fileBase64) { new Audio('data:' + (asset.mimeType || 'audio/wav') + ';base64,' + asset.fileBase64).play().catch(()=>{}); return; }
  try {
    if (!audioCtx) audioCtx = new (window.AudioContext || window.webkitAudioContext)();
    const now = audioCtx.currentTime, osc = audioCtx.createOscillator(), gain = audioCtx.createGain();
    osc.type = 'square'; const p = asset.builtinPreset || 'select'; let dur = 0.16;
    if (p === 'coin') { osc.frequency.setValueAtTime(988, now); osc.frequency.setValueAtTime(1318, now+0.07); dur = 0.2; }
    else if (p === 'jump') { osc.frequency.setValueAtTime(220, now); osc.frequency.linearRampToValueAtTime(680, now+0.16); }
    else if (p === 'shoot') { osc.frequency.setValueAtTime(860, now); osc.frequency.linearRampToValueAtTime(220, now+0.13); dur = 0.14; }
    else if (p === 'hit') { osc.type='sawtooth'; osc.frequency.setValueAtTime(160, now); osc.frequency.linearRampToValueAtTime(60, now+0.16); }
    else if (p === 'win') { osc.frequency.setValueAtTime(523, now); osc.frequency.setValueAtTime(659, now+0.09); osc.frequency.setValueAtTime(784, now+0.18); osc.frequency.setValueAtTime(1046, now+0.27); dur = 0.38; }
    else if (p === 'door') { osc.type='triangle'; osc.frequency.setValueAtTime(330, now); osc.frequency.setValueAtTime(550, now+0.12); dur = 0.24; }
    else { osc.frequency.setValueAtTime(580, now); dur = 0.08; }
    gain.gain.setValueAtTime(0.18, now); gain.gain.exponentialRampToValueAtTime(0.001, now + dur);
    osc.connect(gain); gain.connect(audioCtx.destination); osc.start(now); osc.stop(now + dur);
  } catch(e){}
}

const TS = PROJECT.tileSize || 16;
const input = { left:false, right:false, up:false, down:false };
let scene = null, vars = {}, sceneLocalVars = {}, actorLocalVars = {}, triggerLocalVars = {}, actors = [], projectiles = [];
let player = { x:0, y:0, vx:0, vy:0, facing:'down', onGround:false, onLadder:false, hp:5, maxHp:5, invuln:0, atk:0, animTime:0, animOverride:null };
let hud = { showHp:true, showScore:true, scoreVar:'coins' };
let cam = { mode:'followPlayer', x:0, y:0, fixedX:0, fixedY:0, actorId:'', zoom:1, targetZoom:1, clamp:true, shakeT:0, shakeI:0, sx:0, sy:0 };
let scriptStack = [], activeDlg = null, activeChoices = null, waitTimer = 0, moveWait = null, lastTrig = null, gameOver = false;

function resetGame(){
  vars = {};
  (PROJECT.variables || []).forEach(v => vars[v.name] = v.initialValue || 0);
  player.maxHp = PROJECT.playerMaxHp || 5; player.hp = player.maxHp;
  player.invuln = 0; player.atk = 0; player.animOverride = null; gameOver = false;
  hud = { showHp: PROJECT.hud?.showHp ?? true, showScore: PROJECT.hud?.showScore ?? true, scoreVar: PROJECT.hud?.scoreVariable || 'coins' };
  loadScene(PROJECT.startSceneId, PROJECT.playerStartX || 2, PROJECT.playerStartY || 2, 'down');
}

function loadScene(id, sx, sy, facing){
  scene = (PROJECT.scenes || []).find(s => s.id === id) || PROJECT.scenes[0];
  if (!scene) return;
  scriptStack = []; activeDlg = null; activeChoices = null; waitTimer = 0; moveWait = null; projectiles = []; lastTrig = null;
  hideOverlays();
  // Reset all Local Variables on scene enter/leave (GB Studio behavior)
  sceneLocalVars = {}; (scene.localVariables || []).forEach(v => sceneLocalVars[v.name] = v.initialValue || 0);
  actorLocalVars = {}; triggerLocalVars = {};
  (scene.triggers || []).forEach(t => { const m = {}; (t.localVariables||[]).forEach(v => m[v.name] = v.initialValue||0); triggerLocalVars[t.id] = m; });
  player.x = sx * TS; player.y = sy * TS; player.vx = 0; player.vy = 0; player.facing = facing || 'down';
  player.onGround = false; player.onLadder = false; player.animOverride = null;
  actors = (scene.actors || []).map(a => {
    const lm = {}; (a.localVariables||[]).forEach(v => lm[v.name] = v.initialValue||0); actorLocalVars[a.id] = lm;
    return { def: a, x: a.x * TS, y: a.y * TS, ox: a.x * TS, oy: a.y * TS, facing: a.facing || 'down', visible: a.visible !== false, hp: a.maxHp || 3, animTime: 0, animOverride: null, dir: 1, wT: 0, wVx: 0, wVy: 0, touchCd: 0, flash: 0 };
  });
  const sc = scene.camera || {};
  cam.mode = sc.mode || 'followPlayer'; cam.fixedX = (sc.fixedX || 8) * TS; cam.fixedY = (sc.fixedY || 5) * TS;
  cam.actorId = sc.targetActorId || ''; cam.zoom = sc.zoom || 1; cam.targetZoom = cam.zoom; cam.clamp = sc.clampToBounds !== false;
  const target = desiredCam(); cam.x = target[0]; cam.y = target[1];
  actors.forEach(a => { if (a.def.onInitEvents?.length) pushScript(a.def.onInitEvents, a.def.id, null); });
  if (scene.onInitEvents?.length) pushScript(scene.onInitEvents, null, null);
  advanceScripts();
}

function getLocalMap(ownerId, trigId){
  if (ownerId) return actorLocalVars[ownerId] || (actorLocalVars[ownerId] = {});
  if (trigId) return triggerLocalVars[trigId] || (triggerLocalVars[trigId] = {});
  return sceneLocalVars;
}
function pushScript(events, ownerId, trigId){ if (events && events.length) scriptStack.push({ events, ownerId, trigId, idx: 0 }); }
function interp(str, ownerId, trigId){
  const lm = getLocalMap(ownerId, trigId);
  return String(str||'').replace(/\\{(L:)?(\\w+)\\}/g, (_, isLoc, k) => String(isLoc ? (lm[k] ?? 0) : (lm[k] ?? vars[k] ?? 0)));
}
function hideOverlays(){ document.getElementById('dlg-box').style.display = 'none'; document.getElementById('choice-box').style.display = 'none'; }

function showChoiceUi(){
  const box = document.getElementById('choice-box');
  document.getElementById('choice-prompt').textContent = activeChoices.prompt;
  const list = document.getElementById('choice-list'); list.innerHTML = '';
  activeChoices.choices.forEach((c, idx) => {
    const b = document.createElement('button'); b.className = 'choice-btn';
    b.textContent = (idx + 1) + '. ' + c.label; b.onclick = () => chooseOption(idx); list.appendChild(b);
  });
  box.style.display = 'block';
}
function chooseOption(idx){
  if (!activeChoices) return;
  const c = activeChoices.choices[idx];
  const top = scriptStack.length ? scriptStack[scriptStack.length - 1] : null;
  activeChoices = null; document.getElementById('choice-box').style.display = 'none'; playAudioId('sfx_select');
  if (c && c.events?.length) pushScript(c.events, top?.ownerId || null, top?.trigId || null);
  advanceScripts();
}
function advanceScripts(){
  let guard = 0;
  while (scriptStack.length && !activeDlg && !activeChoices && waitTimer <= 0 && !moveWait && guard++ < 200) {
    const f = scriptStack[scriptStack.length - 1];
    if (f.idx >= f.events.length) { scriptStack.pop(); continue; }
    const ev = f.events[f.idx++];
    if (execEvent(ev, f.ownerId, f.trigId)) return;
  }
}
function findActor(target, ownerId){ const id = target === 'self' ? ownerId : target; return actors.find(a => a.def.id === id); }

function execEvent(ev, ownerId, trigId){
  const p = ev.params || {};
  switch(ev.type){
    case 'showDialogue':
      activeDlg = { speaker: p.speaker || '', full: interp(p.text || '', ownerId, trigId), elapsed: 0 };
      document.getElementById('dlg-speaker').textContent = activeDlg.speaker;
      document.getElementById('dlg-text').textContent = '';
      document.getElementById('dlg-box').style.display = 'block';
      return false;
    case 'showChoices':
      if (ev.choices?.length) { activeChoices = { prompt: interp(p.prompt || '', ownerId, trigId), choices: ev.choices }; showChoiceUi(); }
      return false;
    case 'setVariable': {
      const store = p.varScope === 'local' ? getLocalMap(ownerId, trigId) : vars;
      const k = p.varName || 'var', cur = store[k] || 0, val = Number(p.value || 0);
      store[k] = p.op === 'add' ? cur + val : (p.op === 'sub' ? cur - val : val);
      return false;
    }
    case 'ifCondition': {
      const store = p.varScope === 'local' ? getLocalMap(ownerId, trigId) : vars;
      const cur = store[p.varName] || 0, val = Number(p.value || 0);
      const ok = p.op === '==' ? cur === val : p.op === '!=' ? cur !== val : p.op === '>' ? cur > val : p.op === '<' ? cur < val : p.op === '>=' ? cur >= val : cur <= val;
      const br = ok ? ev.thenEvents : ev.elseEvents;
      if (br?.length) pushScript(br, ownerId, trigId);
      return false;
    }
    case 'wait': waitTimer = (Number(p.durationMs || 500)) / 1000; return false;
    case 'moveActor': {
      const dx = Number(p.dx || 0) * TS, dy = Number(p.dy || 0) * TS, spd = Number(p.speed || 48);
      if (p.target === 'player') moveWait = { target: player, tx: player.x + dx, ty: player.y + dy, spd };
      else { const a = findActor(p.target, ownerId); if (a) moveWait = { target: a, tx: a.x + dx, ty: a.y + dy, spd }; }
      return false;
    }
    case 'setActorVisible': { const a = findActor(p.target, ownerId); if (a) a.visible = !!p.visible; return false; }
    case 'setActorAnimation': {
      if (p.target === 'player') player.animOverride = p.animation || null;
      else { const a = findActor(p.target, ownerId); if (a) a.animOverride = p.animation || null; }
      return false;
    }
    case 'setActorPosition': {
      const tx = Number(p.x || 0) * TS, ty = Number(p.y || 0) * TS;
      if (p.target === 'player') { player.x = tx; player.y = ty; }
      else { const a = findActor(p.target, ownerId); if (a) { a.x = tx; a.y = ty; } }
      return false;
    }
    case 'cameraControl':
      cam.mode = p.mode || 'followPlayer'; cam.fixedX = Number(p.x || 8) * TS; cam.fixedY = Number(p.y || 5) * TS;
      cam.actorId = p.actorId || ''; cam.targetZoom = Math.max(0.5, Math.min(3.0, Number(p.zoom || 1)));
      if (p.smooth === false) { cam.zoom = cam.targetZoom; const t = desiredCam(); cam.x = t[0]; cam.y = t[1]; }
      return false;
    case 'cameraShake': cam.shakeI = Number(p.intensity || 4); cam.shakeT = Number(p.durationMs || 250) / 1000; return false;
    case 'shootProjectile':
      spawnProjectile(p.shooter === 'player' ? player : findActor(p.shooter, ownerId), p.shooter === 'player', p.direction || 'facing', Number(p.speed || 130), Number(p.damage || 1), p.spriteId || scene.mechanics?.projectileSpriteId || 'spr_fireball');
      return false;
    case 'modifyHp':
      if (p.target === 'player') { const d = Number(p.delta || -1); if (d < 0) damagePlayer(-d); else player.hp = Math.min(player.maxHp, player.hp + d); }
      else { const a = findActor(p.target, ownerId); if (a) { a.hp = Math.max(0, a.hp + Number(p.delta || -1)); if (a.hp <= 0) a.visible = false; } }
      return false;
    case 'setHud': hud.showHp = !!p.showHp; hud.showScore = !!p.showScore; if (p.scoreVar) hud.scoreVar = p.scoreVar; return false;
    case 'changeScene': if (p.sceneId) { loadScene(p.sceneId, Number(p.spawnX||2), Number(p.spawnY||2), p.facing||'down'); return true; } return false;
    case 'playSound': playAudioId(p.audioId); return false;
    default: return false;
  }
}

function spawnProjectile(src, fromPlayer, dir, spd, dmg, sprId){
  if (!src) return;
  let vx = 0, vy = 0; const f = dir === 'facing' ? (src.facing || 'right') : dir;
  if (f === 'up') vy = -spd; else if (f === 'down') vy = spd; else if (f === 'left') vx = -spd; else vx = spd;
  projectiles.push({ x: src.x, y: src.y, vx, vy, fromPlayer, dmg, sprId, life: 2.0 });
}

function pressA(){
  if (gameOver) { resetGame(); return; }
  if (activeDlg) {
    const shown = Math.floor(activeDlg.elapsed * 38);
    if (shown < activeDlg.full.length) { activeDlg.elapsed = activeDlg.full.length; document.getElementById('dlg-text').textContent = activeDlg.full; }
    else { activeDlg = null; document.getElementById('dlg-box').style.display = 'none'; advanceScripts(); }
    return;
  }
  if (activeChoices || scriptStack.length || waitTimer > 0 || moveWait) return;
  if (scene.mechanics?.movementMode === 'sideScroll' && (player.onGround || player.onLadder)) {
    player.vy = -(scene.mechanics.jumpForce || 190); player.onGround = false; player.onLadder = false; playAudioId('sfx_jump'); return;
  }
  let cx = player.x + TS/2, cy = player.y + TS/2, reach = TS * 0.95;
  if (player.facing === 'up') cy -= reach; else if (player.facing === 'down') cy += reach;
  else if (player.facing === 'left') cx -= reach; else cx += reach;
  for (const a of actors) {
    if (!a.visible || !a.def.onInteractEvents?.length) continue;
    if (cx >= a.x - 4 && cx <= a.x + TS + 4 && cy >= a.y - 4 && cy <= a.y + TS + 4) {
      pushScript(a.def.onInteractEvents, a.def.id, null); advanceScripts(); return;
    }
  }
}
function pressB(){
  if (gameOver || activeDlg || activeChoices || scriptStack.length) return;
  if (scene.mechanics?.allowAttack) {
    player.atk = 0.22;
    spawnProjectile(player, true, 'facing', scene.mechanics.projectileSpeed || 140, 1, scene.mechanics.projectileSpriteId || 'spr_fireball');
    playAudioId('sfx_shoot');
  }
  if (scene.onButtonEvents?.length) { pushScript(scene.onButtonEvents, null, null); advanceScripts(); }
}
canvas.addEventListener('pointerdown', e => {
  if (activeDlg) { pressA(); return; }
  if (!scene || !scene.mechanics?.allowTapInteract || activeChoices || scriptStack.length) return;
  const r = canvas.getBoundingClientRect();
  const vx = (e.clientX - r.left) * (canvas.width / r.width), vy = (e.clientY - r.top) * (canvas.height / r.height);
  const wx = (vx - canvas.width / 2) / cam.zoom + cam.x, wy = (vy - canvas.height / 2) / cam.zoom + cam.y;
  for (let i = actors.length - 1; i >= 0; i--) {
    const a = actors[i];
    if (!a.visible || !a.def.onInteractEvents?.length) continue;
    if (wx >= a.x - 4 && wx <= a.x + TS + 4 && wy >= a.y - 4 && wy <= a.y + TS + 4) {
      pushScript(a.def.onInteractEvents, a.def.id, null); advanceScripts(); return;
    }
  }
});

function colAt(tx, ty){ if (tx < 0 || ty < 0 || tx >= scene.widthTiles || ty >= scene.heightTiles) return 1; return scene.collisions[ty * scene.widthTiles + tx] || 0; }
function overlap(ax,ay,aw,ah,bx,by,bw,bh){ return ax < bx+bw && ax+aw > bx && ay < by+bh && ay+ah > by; }
function rectHitsShape(rx,ry,rw,rh,shape,sx,sy,sw,sh){
  if (!overlap(rx,ry,rw,rh,sx,sy,sw,sh)) return false;
  if (!shape || shape === 'rect') return true;
  if (shape === 'circle') {
    const cx = sx + sw * 0.5, cy = sy + sh * 0.5, r = Math.min(sw, sh) * 0.5;
    const kx = Math.max(rx, Math.min(rx + rw, cx)), ky = Math.max(ry, Math.min(ry + rh, cy));
    return (cx - kx)*(cx - kx) + (cy - ky)*(cy - ky) < r * r;
  }
  if (shape === 'slopeLeft') {
    const t = Math.max(0, Math.min(1, (rx + rw - sx) / sw));
    return (ry + rh) > sy + sh * (1 - t) + 0.5;
  }
  if (shape === 'slopeRight') {
    const t = Math.max(0, Math.min(1, (rx - sx) / sw));
    return (ry + rh) > sy + sh * t + 0.5;
  }
  if (shape === 'triangleUp') {
    const mid = sx + sw * 0.5, px = Math.max(sx, Math.min(sx + sw, rx + rw * 0.5));
    return (ry + rh) > sy + sh * (Math.abs(px - mid) / (sw * 0.5)) + 0.5;
  }
  return true;
}
function hitsSolid(x,y,w,h){
  for (let ty = Math.floor(y/TS); ty <= Math.floor((y+h-0.1)/TS); ty++)
    for (let tx = Math.floor(x/TS); tx <= Math.floor((x+w-0.1)/TS); tx++)
      if (colAt(tx,ty) === 1) return true;
  for (const z of (scene.collisionShapes || [])) {
    if (rectHitsShape(x,y,w,h,z.shape,z.x,z.y,z.width,z.height)) return true;
  }
  for (const a of actors) {
    if (!a.visible || !a.def.solid) continue;
    const c = a.def.collider || { enabled: true, shape: 'rect', width: TS-4, height: TS-4, offsetX: 0, offsetY: 0 };
    if (c.enabled === false) continue;
    const ax = a.x + (TS - c.width) * 0.5 + (c.offsetX || 0);
    const ay = a.y + (TS - c.height) * 0.5 + (c.offsetY || 0);
    if (rectHitsShape(x,y,w,h,c.shape,ax,ay,c.width,c.height)) return true;
  }
  return false;
}
function damagePlayer(amt){
  if (player.invuln > 0 || gameOver) return;
  player.hp = Math.max(0, player.hp - amt); player.invuln = 0.9; cam.shakeI = 3.5; cam.shakeT = 0.2; playAudioId('sfx_hit');
  if (player.hp <= 0) gameOver = true;
}
function desiredCam(){
  let tx = player.x + TS/2, ty = player.y + TS/2;
  if (cam.mode === 'fixedPoint') { tx = cam.fixedX; ty = cam.fixedY; }
  else if (cam.mode === 'followActor') { const a = findActor(cam.actorId, null); if (a) { tx = a.x + TS/2; ty = a.y + TS/2; } }
  if (cam.clamp) {
    const vw = canvas.width / cam.zoom, vh = canvas.height / cam.zoom, mw = scene.widthTiles * TS, mh = scene.heightTiles * TS;
    tx = mw <= vw ? mw/2 : Math.max(vw/2, Math.min(mw - vw/2, tx));
    ty = mh <= vh ? mh/2 : Math.max(vh/2, Math.min(mh - vh/2, ty));
  }
  return [tx, ty];
}

function update(dt){
  if (!scene) return;
  if (cam.shakeT > 0) { cam.shakeT = Math.max(0, cam.shakeT - dt); cam.sx = (Math.random()*2-1)*cam.shakeI; cam.sy = (Math.random()*2-1)*cam.shakeI; } else { cam.sx = 0; cam.sy = 0; }
  cam.zoom += (cam.targetZoom - cam.zoom) * Math.min(1, dt * 6);
  const dc = desiredCam(); cam.x += (dc[0] - cam.x) * Math.min(1, dt * 8); cam.y += (dc[1] - cam.y) * Math.min(1, dt * 8);
  if (activeDlg) { activeDlg.elapsed += dt; document.getElementById('dlg-text').textContent = activeDlg.full.slice(0, Math.floor(activeDlg.elapsed * 38)); return; }
  if (activeChoices) return;
  if (waitTimer > 0) { waitTimer = Math.max(0, waitTimer - dt); if (waitTimer === 0) advanceScripts(); return; }
  if (moveWait) {
    const dx = moveWait.tx - moveWait.target.x, dy = moveWait.ty - moveWait.target.y, d = Math.hypot(dx, dy);
    if (d <= moveWait.spd * dt || d < 0.5) { moveWait.target.x = moveWait.tx; moveWait.target.y = moveWait.ty; moveWait = null; advanceScripts(); }
    else { moveWait.target.x += (dx/d)*moveWait.spd*dt; moveWait.target.y += (dy/d)*moveWait.spd*dt; }
    return;
  }
  if (gameOver) return;
  if (player.invuln > 0) player.invuln = Math.max(0, player.invuln - dt);
  if (player.atk > 0) player.atk = Math.max(0, player.atk - dt);
  player.animTime += dt;

  const mech = scene.mechanics || {};
  const pc = PROJECT.playerCollider || { enabled: true, width: TS - 4, height: TS - 4, offsetX: 0, offsetY: 0 };
  const pColOn = pc.enabled !== false;
  const pW = Math.max(4, Math.min(TS * 2, pc.width || (TS - 4)));
  const pH = Math.max(4, Math.min(TS * 2, pc.height || (TS - 4)));
  const pOx = (TS - pW) * 0.5 + (pc.offsetX || 0);
  const pOy = (TS - pH) * 0.5 + (pc.offsetY || 0);
  let mx = (input.right?1:0) - (input.left?1:0), my = (input.down?1:0) - (input.up?1:0);
  if (mech.movementMode === 'fourDir') {
    if (mx && my) { mx *= 0.707; my *= 0.707; }
    if (Math.abs(mx) > Math.abs(my)) player.facing = mx > 0 ? 'right' : 'left'; else if (my) player.facing = my > 0 ? 'down' : 'up';
    player.vx = mx * (mech.moveSpeed || 72); player.vy = my * (mech.moveSpeed || 72);
    if (!pColOn || !hitsSolid(player.x + player.vx*dt + pOx, player.y + pOy, pW, pH)) player.x += player.vx*dt;
    if (!pColOn || !hitsSolid(player.x + pOx, player.y + player.vy*dt + pOy, pW, pH)) player.y += player.vy*dt;
  } else if (mech.movementMode === 'sideScroll') {
    if (mx) player.facing = mx > 0 ? 'right' : 'left';
    player.vx = mx * (mech.moveSpeed || 76);
    const onLad = colAt(Math.floor((player.x+TS/2)/TS), Math.floor((player.y+TS/2)/TS)) === 2;
    if (onLad && (input.up || input.down)) player.onLadder = true; else if (!onLad) player.onLadder = false;
    player.vy = player.onLadder ? my * 64 : Math.min(320, player.vy + (mech.gravity || 480) * dt);
    if (!pColOn || !hitsSolid(player.x + player.vx*dt + pOx, player.y + pOy, pW, pH)) {
      player.x += player.vx*dt;
    } else if (player.vx !== 0) {
      for (let st = 1; st <= 6; st++) {
        if (!hitsSolid(player.x + player.vx*dt + pOx, player.y - st + pOy, pW, pH)) {
          player.x += player.vx*dt; player.y -= st; player.onGround = true; break;
        }
      }
    }
    player.onGround = false; const ny = player.y + player.vy * dt; let landedOneWay = false;
    if (pColOn && player.vy >= 0 && !input.down) {
      const oldB = player.y + pOy + pH, newB = ny + pOy + pH, ft = Math.floor(newB / TS), top = ft * TS;
      if (oldB <= top + 2.5 && newB >= top) {
        for (let tx = Math.floor((player.x+pOx)/TS); tx <= Math.floor((player.x+pOx+pW-0.1)/TS); tx++) {
          if (colAt(tx, ft) === 4) { player.y = top - (pOy + pH); player.vy = 0; player.onGround = true; landedOneWay = true; break; }
        }
      }
    }
    if (!landedOneWay) {
      if (!pColOn || !hitsSolid(player.x + pOx, ny + pOy, pW, pH)) player.y = ny; else { if (player.vy > 0) player.onGround = true; player.vy = 0; }
    }
  }
  if (colAt(Math.floor((player.x+TS/2)/TS), Math.floor((player.y+TS*0.7)/TS)) === 3) damagePlayer(1);

  for (const a of actors) {
    if (!a.visible) continue;
    a.animTime += dt; if (a.touchCd > 0) a.touchCd = Math.max(0, a.touchCd - dt); if (a.flash > 0) a.flash = Math.max(0, a.flash - dt);
    const range = (a.def.behaviorRange || 4) * TS, spd = a.def.behaviorSpeed || 32;
    if (a.def.behavior === 'patrolHorizontal') {
      const nx = a.x + a.dir * spd * dt;
      if (Math.abs(nx - a.ox) > range || colAt(Math.floor((nx+(a.dir>0?TS-2:2))/TS), Math.floor((a.y+TS/2)/TS)) === 1) a.dir = -a.dir; else a.x = nx;
      a.facing = a.dir >= 0 ? 'right' : 'left';
    } else if (a.def.behavior === 'patrolVertical') {
      const ny = a.y + a.dir * spd * dt;
      if (Math.abs(ny - a.oy) > range || colAt(Math.floor((a.x+TS/2)/TS), Math.floor((ny+(a.dir>0?TS-2:2))/TS)) === 1) a.dir = -a.dir; else a.y = ny;
      a.facing = a.dir >= 0 ? 'down' : 'up';
    } else if (a.def.behavior === 'chasePlayer') {
      const dx = player.x - a.x, dy = player.y - a.y, d = Math.hypot(dx, dy);
      if (d > 4 && d <= range) { a.x += (dx/d)*spd*dt; a.y += (dy/d)*spd*dt; a.facing = Math.abs(dx)>Math.abs(dy)?(dx>0?'right':'left'):(dy>0?'down':'up'); }
    }
    if (overlap(player.x+2, player.y+2, TS-4, TS-4, a.x+2, a.y+2, TS-4, TS-4)) {
      if (a.def.contactDamage > 0) damagePlayer(a.def.contactDamage);
      if (a.def.onTouchEvents?.length && a.touchCd <= 0) { a.touchCd = 0.7; pushScript(a.def.onTouchEvents, a.def.id, null); advanceScripts(); return; }
    }
  }
  for (let i = projectiles.length - 1; i >= 0; i--) {
    const pr = projectiles[i]; pr.x += pr.vx * dt; pr.y += pr.vy * dt; pr.life -= dt;
    if (pr.life <= 0 || colAt(Math.floor((pr.x+TS/2)/TS), Math.floor((pr.y+TS/2)/TS)) === 1) { projectiles.splice(i, 1); continue; }
    if (pr.fromPlayer) {
      for (const a of actors) {
        if (!a.visible || !a.def.isEnemy) continue;
        if (overlap(pr.x+3, pr.y+3, TS-6, TS-6, a.x+2, a.y+2, TS-4, TS-4)) {
          a.hp -= pr.dmg; a.flash = 0.2; projectiles.splice(i, 1);
          if (a.hp <= 0) { a.visible = false; if (a.def.onDefeatEvents?.length) { pushScript(a.def.onDefeatEvents, a.def.id, null); advanceScripts(); } }
          else if (a.def.onHitEvents?.length) { pushScript(a.def.onHitEvents, a.def.id, null); advanceScripts(); }
          break;
        }
      }
    }
  }
  let inTrig = null;
  for (const tr of (scene.triggers || [])) {
    if (player.x+TS/2 >= tr.x*TS && player.x+TS/2 <= (tr.x+tr.width)*TS && player.y+TS/2 >= tr.y*TS && player.y+TS/2 <= (tr.y+tr.height)*TS) {
      inTrig = tr.id;
      if (lastTrig !== tr.id && tr.onEnterEvents?.length) { lastTrig = tr.id; pushScript(tr.onEnterEvents, null, tr.id); advanceScripts(); return; }
    }
  }
  if (!inTrig) lastTrig = null;
}

function drawSprite(sprId, animKey, time, x, y){
  const s = (PROJECT.sprites || []).find(o => o.id === sprId), img = spriteCanvases[sprId];
  if (!s || !img) return;
  const anims = s.animations || {}, anim = anims[animKey] || anims['idle_down'] || Object.values(anims)[0] || { frames:[0], fps:4, loop:true, flipX:false };
  const frames = anim.frames && anim.frames.length ? anim.frames : [0];
  const step = Math.floor(time * (anim.fps || 4));
  const fi = frames[anim.loop !== false ? (step % frames.length) : Math.min(step, frames.length - 1)] || 0;
  const fw = s.frameWidth || 16, fh = s.frameHeight || 16, cols = Math.max(1, Math.floor((img.width || fw) / fw));
  const sx = (fi % cols) * fw, sy = Math.floor(fi / cols) * fh;
  if (anim.flipX) { ctx.save(); ctx.translate(x + fw/2, y + fh/2); ctx.scale(-1, 1); ctx.drawImage(img, sx, sy, fw, fh, -fw/2, -fh/2, fw, fh); ctx.restore(); }
  else { ctx.drawImage(img, sx, sy, fw, fh, x, y, fw, fh); }
}

function applyCam(px, py){
  ctx.translate(canvas.width/2 + cam.sx, canvas.height/2 + cam.sy);
  ctx.scale(cam.zoom, cam.zoom);
  ctx.translate(-cam.x * (px ?? 1), -cam.y * (py ?? 1));
}

function render(){
  if (!scene) return;
  const pal = PROJECT.palette || [];
  ctx.fillStyle = argbToCss(pal[scene.backgroundColorIndex || 0] || 0xFF181425);
  ctx.fillRect(0, 0, canvas.width, canvas.height);

  const tsImg = tilesetCanvases[scene.tilesetId], tsObj = (PROJECT.tilesets || []).find(t => t.id === scene.tilesetId);
  const layers = (scene.layers && scene.layers.length) ? scene.layers : [{ id:'g', type:'tile', visible:true, opacity:1, parallaxX:1, parallaxY:1, tiles:scene.tiles }, { id:'e', type:'entities', visible:true, opacity:1 }];
  let drewUi = false;

  for (const l of layers) {
    if (l.visible === false || (l.opacity ?? 1) <= 0.01) continue;
    ctx.save(); ctx.globalAlpha = l.opacity ?? 1;
    if (l.type === 'parallaxBg') {
      const img = layerImages[scene.id + ':' + l.id] || bgImages[scene.id];
      if (img && img.complete) {
        if (l.repeatX) {
          const dh = canvas.height, dw = Math.max(16, img.width * (dh / (img.height || dh)));
          const sx = -((cam.x * (l.parallaxX ?? 0.4)) % dw);
          for (let x = sx - dw; x < canvas.width + dw; x += dw) ctx.drawImage(img, x, 0, dw, dh);
        } else { applyCam(l.parallaxX ?? 0.4, l.parallaxY ?? 0.4); ctx.drawImage(img, 0, 0, scene.widthTiles*TS, scene.heightTiles*TS); }
      }
    } else if ((l.type === 'tile' || l.type === 'foreground') && tsImg && tsObj) {
      applyCam(l.parallaxX ?? 1, l.parallaxY ?? 1);
      const tsz = tsObj.tileSize || TS, cols = Math.max(1, Math.floor((tsImg.width || tsz) / tsz)), arr = l.tiles || [];
      for (let y = 0; y < scene.heightTiles; y++) for (let x = 0; x < scene.widthTiles; x++) {
        const ti = arr[y * scene.widthTiles + x];
        if (ti >= 0) ctx.drawImage(tsImg, (ti%cols)*tsz, Math.floor(ti/cols)*tsz, tsz, tsz, x*TS, y*TS, TS, TS);
      }
    } else if (l.type === 'entities') {
      applyCam(1, 1);
      actors.forEach(a => { if (a.visible) drawSprite(a.def.spriteId, a.animOverride || (a.def.behavior !== 'none' ? 'walk_'+a.facing : 'idle_'+a.facing), a.animTime, a.x, a.y); });
      if (scene.mechanics?.movementMode !== 'none') {
        const pAnim = player.animOverride || (player.atk > 0 ? 'attack' : (Math.abs(player.vx)+Math.abs(player.vy)>1 ? 'walk_'+player.facing : 'idle_'+player.facing));
        drawSprite(PROJECT.playerSpriteId, pAnim, player.animTime, player.x, player.y);
      }
      projectiles.forEach(pr => drawSprite(pr.sprId, 'idle_down', 0, pr.x, pr.y));
    } else if (l.type === 'ui') {
      drewUi = true;
      ctx.fillStyle = 'rgba(16,19,34,0.72)'; ctx.fillRect(0, 0, canvas.width, 14);
      (l.uiWidgets || []).forEach(w => {
        if (w.kind === 'hpBar' && hud.showHp) {
          for (let i = 0; i < player.maxHp; i++) { ctx.fillStyle = i < player.hp ? argbToCss(pal[w.colorIndex||7] || 0xFFFF0044) : '#3a4466'; ctx.fillRect((w.x||4) + i*9, w.y||3, 7, 7); }
        } else if (w.kind === 'variableText') {
          const val = w.varScope === 'local' ? (sceneLocalVars[w.varName]||0) : (vars[w.varName]||0);
          ctx.fillStyle = argbToCss(pal[w.colorIndex||11] || 0xFFFEE761);
          ctx.font = 'bold ' + (w.fontSize||8) + 'px ' + ACTIVE_FONT;
          ctx.textAlign = (w.anchor === 'topRight' || w.anchor === 'bottomRight') ? 'right' : 'left';
          const rx = (w.anchor === 'topRight' || w.anchor === 'bottomRight') ? canvas.width - (w.x||5) : (w.x||5);
          const ry = (w.anchor === 'bottomLeft' || w.anchor === 'bottomRight') ? canvas.height - (w.y||4) : (w.y||3) + (w.fontSize||8);
          ctx.fillText((w.label ? w.label + ' ' : '') + val, rx, ry);
        } else if (w.kind === 'label') {
          ctx.fillStyle = argbToCss(pal[w.colorIndex||6] || 0xFFFFFFFF);
          ctx.font = 'bold ' + (w.fontSize||8) + 'px ' + ACTIVE_FONT; ctx.textAlign = 'left';
          ctx.fillText(w.label || '', w.x||5, (w.y||3) + (w.fontSize||8));
        }
      });
    }
    ctx.restore();
  }

  if (!drewUi && (hud.showHp || hud.showScore)) {
    ctx.fillStyle = 'rgba(16,19,34,0.75)'; ctx.fillRect(0, 0, canvas.width, 14);
    if (hud.showHp) for (let i = 0; i < player.maxHp; i++) { ctx.fillStyle = i < player.hp ? '#ff0044' : '#3a4466'; ctx.fillRect(4 + i*9, 3, 7, 7); }
    if (hud.showScore) { ctx.fillStyle = '#fee761'; ctx.font = 'bold 9px ' + ACTIVE_FONT; ctx.textAlign = 'right'; ctx.fillText((hud.scoreVar||'SCORE').toUpperCase()+': '+(vars[hud.scoreVar]||0), canvas.width - 5, 10); }
  }
  if (gameOver) {
    ctx.fillStyle = 'rgba(0,0,0,0.65)'; ctx.fillRect(0, 0, canvas.width, canvas.height);
    ctx.fillStyle = '#ff0044'; ctx.font = 'bold 14px ' + ACTIVE_FONT; ctx.textAlign = 'center';
    ctx.fillText('GAME OVER - PRESS A', canvas.width/2, canvas.height/2);
  }
}

document.querySelectorAll('.pad-btn').forEach(btn => {
  const dir = btn.dataset.dir, set = v => { input[dir] = v; btn.classList.toggle('active', v); };
  btn.addEventListener('pointerdown', e => { e.preventDefault(); set(true); });
  btn.addEventListener('pointerup', () => set(false)); btn.addEventListener('pointerleave', () => set(false)); btn.addEventListener('pointercancel', () => set(false));
});
document.getElementById('btn-a').addEventListener('pointerdown', e => { e.preventDefault(); pressA(); });
document.getElementById('btn-b').addEventListener('pointerdown', e => { e.preventDefault(); pressB(); });
window.addEventListener('keydown', e => {
  if (e.key==='ArrowLeft'||e.key==='a') input.left = true; if (e.key==='ArrowRight'||e.key==='d') input.right = true;
  if (e.key==='ArrowUp'||e.key==='w') input.up = true; if (e.key==='ArrowDown'||e.key==='s') input.down = true;
  if (e.key==='z'||e.key==='Enter'||e.key===' ') pressA(); if (e.key==='x'||e.key==='k') pressB();
});
window.addEventListener('keyup', e => {
  if (e.key==='ArrowLeft'||e.key==='a') input.left = false; if (e.key==='ArrowRight'||e.key==='d') input.right = false;
  if (e.key==='ArrowUp'||e.key==='w') input.up = false; if (e.key==='ArrowDown'||e.key==='s') input.down = false;
});

buildAssets(); resetGame();
let lastT = performance.now();
function loop(now){ const dt = Math.min(0.05, (now - lastT) / 1000); lastT = now; update(dt); render(); requestAnimationFrame(loop); }
requestAnimationFrame(loop);
</script>
</body>
</html>''';
  }

  static String _escapeHtml(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');
}
