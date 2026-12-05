// PokéStudy 전투 엔진: 포켓몬 쇼다운(@pkmn/sim, MIT)을 감싸서 Flutter(Dart)에서 부름
// window.PSB.create(json) → id / choose(id, p1, p2) → 새 기록 줄들 / state(id) / setSkip(id, true)
import { Battle, Dex, Teams } from '@pkmn/sim';

const battles = new Map();
let nextId = 1;

function create(json) {
  const o = JSON.parse(json);
  const b = new Battle({ formatid: 'gen4customgame', seed: o.seed });
  b.__log = 0;
  b.__skip = { p1: false, p2: false };
  // 문제를 틀리면(또는 볼·도구를 쓴 턴이면) 내 포켓몬은 그 턴 아무것도 못 함
  b.onEvent('BeforeMove', b.format, -100, function (target, source, move) {
    const side = target.side.id;
    if (b.__skip[side]) {
      b.add('-skip', target.toString(), b.__skip[side] === true ? 'wrong' : b.__skip[side]);
      return false;
    }
  });
  // 빠르게 맞히면 데미지 배수 (0.90~1.15)
  b.onEvent('ModifyDamage', b.format, -100, function (damage, source) {
    const m = b.__mul && b.__mul[source.side.id];
    if (m && m !== 1) return Math.max(1, Math.floor(damage * m));
  });
  b.setPlayer('p1', { name: o.p1name || 'p1', team: Teams.pack(o.p1) });
  b.setPlayer('p2', { name: o.p2name || 'p2', team: Teams.pack(o.p2) });
  // PP: 원작처럼 기본 PP(포인트업 없음) + 지금 남은 PP (o.pp.p1[i] = [남은 PP…])
  for (const side of ['p1', 'p2']) {
    b[side].pokemon.forEach((p, i) => {
      p.moveSlots.forEach((m, k) => {
        const base = Dex.forGen(4).moves.get(m.id).pp;
        m.maxpp = base;
        const cur = o.pp && o.pp[side] && o.pp[side][i] ? o.pp[side][i][k] : undefined;
        m.pp = cur === undefined ? base : Math.min(base, cur);
      });
      p.baseMoveSlots = p.moveSlots;
      // 지금 HP·상태 (o.hp.p1[i], o.st.p1[i])
      const hp = o.hp && o.hp[side] ? o.hp[side][i] : undefined;
      if (hp !== undefined && hp !== null) p.hp = Math.max(0, Math.min(p.maxhp, hp));
      if (p.hp === 0) p.fainted = true;
      const st = o.st && o.st[side] ? o.st[side][i] : '';
      if (st) p.setStatus(st);
    });
  }
  // 팀 미리보기 없음 → 바로 시작
  const id = nextId++;
  battles.set(id, b);
  return id;
}

function newLines(b) {
  const out = b.log.slice(b.__log);
  b.__log = b.log.length;
  return JSON.stringify(out);
}

function log(id) {
  return newLines(battles.get(id));
}

/** 이번 턴: 두 쪽 선택 ('move 1', 'switch 2', 'pass'…). skip1 = 내 포켓몬 행동 못 함 이유 ('' 아님) */
function choose(id, c1, c2, skip1, mul1) {
  const b = battles.get(id);
  b.__skip.p1 = skip1 || false;
  b.__mul = { p1: mul1 || 1 };
  if (c1) b.choose('p1', c1);
  if (c2) b.choose('p2', c2);
  b.__skip.p1 = false;
  return newLines(b);
}

function sideState(s) {
  return {
    request: s.activeRequest ? JSON.parse(JSON.stringify(s.activeRequest)) : null,
    mons: s.pokemon.map((p) => ({
      name: p.name,
      species: p.species.name,
      num: p.species.num,
      level: p.level,
      hp: p.hp,
      maxhp: p.maxhp,
      status: p.status || '',
      fainted: p.fainted,
      active: p.isActive,
      moves: p.moveSlots.map((m) => ({ id: m.id, pp: m.pp, maxpp: m.maxpp })),
      boosts: p.boosts,
      volatiles: Object.keys(p.volatiles),
      ability: p.ability,
      item: p.item,
      gender: p.gender,
      shiny: !!p.set.shiny,
      position: p.position,
    })),
  };
}

function state(id) {
  const b = battles.get(id);
  return JSON.stringify({ ended: b.ended, winner: b.winner || '', turn: b.turn, p1: sideState(b.p1), p2: sideState(b.p2) });
}

/** 바깥에서 HP·상태 바꿈 (상처약 등) */
function setHp(id, side, slot, hp) {
  const b = battles.get(id);
  const p = b[side].pokemon[slot];
  p.sethp(hp);
  b.add('-heal', p.toString(), p.getHealth().secret);
  return newLines(b);
}

function cureStatus(id, side, slot) {
  const b = battles.get(id);
  b[side].pokemon[slot].cureStatus();
  return newLines(b);
}

/** 기력의조각: 쓰러진 포켓몬을 되살림 (hp = 되살린 뒤 HP) */
function revive(id, side, slot, hp) {
  const b = battles.get(id);
  const p = b[side].pokemon[slot];
  if (!p.fainted && p.hp > 0) return newLines(b);
  p.fainted = false;
  p.faintQueued = false;
  p.status = '';
  p.hp = Math.max(1, Math.min(p.maxhp, hp));
  b[side].pokemonLeft++;
  b.add('-heal', p.toString(), p.getHealth().secret);
  return newLines(b);
}

/** 배틀 도구: 능력 랭크 올리기 (4세대 플러스파워 등 +1), 크리티컬커터(기합), 이펙트가드(흰안개) */
function boost(id, side, slot, stat, n) {
  const b = battles.get(id);
  const p = b[side].pokemon[slot];
  if (stat === 'crit') p.addVolatile('focusenergy');
  else if (stat === 'mist') p.side.addSideCondition('mist');
  else b.boost({ [stat]: n || 1 }, p, null, null, false, true);
  return newLines(b);
}

/** PP 채우기 (k = 기술 칸, -1이면 전부 · amount 0이면 끝까지) */
function addPp(id, side, slot, k, amount) {
  const b = battles.get(id);
  const p = b[side].pokemon[slot];
  p.moveSlots.forEach((m, i) => {
    if (k >= 0 && i !== k) return;
    m.pp = amount ? Math.min(m.maxpp, m.pp + amount) : m.maxpp;
  });
  return newLines(b);
}

function destroy(id) {
  battles.delete(id);
}

/** 도감 자료(4세대): 기술 정보 (이름 영어 → 한국어는 Dart 쪽) */
function moveInfo(name) {
  const m = Dex.forGen(4).moves.get(name);
  return JSON.stringify({ id: m.id, name: m.name, type: m.type, power: m.basePower, acc: m.accuracy, pp: m.pp, cat: m.category, desc: m.shortDesc, exists: m.exists });
}

globalThis.PSB = { create, choose, log, state, setHp, cureStatus, revive, boost, addPp, destroy, moveInfo };
