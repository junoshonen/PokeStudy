# PokéStudy — 작업 안내 (Claude용)

- 준호님(의대생, 앱 개발 모름)에게는 **늘 한국어로, 쉬운 말로**. 이름은 필요할 때만.
- Daily Anatomy(비공개 저장소 junoshonen/daily-anatomy)로 공부하며 하는 포켓몬 게임. **코드는 Daily Anatomy와 완전히 따로, 데이터만 함께** (12/5 준호님) — 약속은 `DATA.md` (두 저장소에 같은 것).
  - 왼쪽(PC 모험·배틀)·폰 산책 화면 = Daily Anatomy 사이트를 iframe으로 그대로 띄움 (`lib/da_frame.dart`, `?embed=poke`).
    문제를 풀면 Daily Anatomy가 신호(start·graded·shown·done·exit)를 보내고, 게임은 전투 한 턴·알 +1로 씀. 게임은 '전투 중 멈춤'(lock)만 보냄.
  - 공부 기록은 Daily Anatomy가 저장. 게임은 로그인(같은 Firebase) + 게임 세이브(users/{uid}/game/save)만.
- 빌드: main에 push = 진짜 사이트 (`.github/workflows/build.yml`, gh-pages). **main에 올리는 건 준호님이 '빌드해'라고 할 때만.**
  다른 브랜치를 손으로 돌리면(workflow_dispatch) 미리보기 = junoshonen.github.io/PokeStudy/preview/ (세이브 안 함, 왼쪽은 Daily Anatomy 미리보기 /Daily_anatomy_web/preview/).
- 작업 공간에 Flutter가 깔려 있으면(/opt/flutter) `flutter analyze`로 바로 검사.
- 게임 자료: content/mon (포켓몬 1~4세대 그림·도감·아이템), content/game (글꼴 갈무리11·트레이너 그림·전투 엔진 psb.js). 만드는 도구 tools/mon, tools/game.
- 예전 기록(11/18~12/4)은 Daily Anatomy 저장소 CLAUDE.md의 'PokéStudy' 부분 참고 (게임 규칙·밸런스 결정들).
