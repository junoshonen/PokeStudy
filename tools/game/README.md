# PokéStudy 전투 엔진 (포켓몬 쇼다운, @pkmn/sim 0.11.0, MIT)
- psb_glue.js = 쇼다운을 감싸는 코드 → esbuild로 묶어 content/game/psb.js (게임이 켤 때 불러옴)
- 다시 만들기: `npm i @pkmn/sim@0.11.0 esbuild@0.24.2` 후
  `npx esbuild psb_glue.js --bundle --minify --format=iife --target=es2019 --outfile=../../content/game/psb.js`
- 문제를 틀리면 BeforeMove에서 내 행동을 막음('-skip' 줄), 빨리 맞히면 ModifyDamage로 배수(0.90~1.15)
- PP는 원작대로(포인트업 없음), HP·PP·상태는 만들 때 넘겨서 이어받음
