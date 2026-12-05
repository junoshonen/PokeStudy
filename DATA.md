# Daily Anatomy ↔ PokéStudy 연결 약속 (12/5 준호님: 코드는 완전히 따로, 데이터만 함께)

두 사이트는 코드를 서로 가져다 쓰지 않는다. 이 문서에 적힌 것만 주고받는다.
같은 내용을 PokéStudy 저장소에도 둔다 — 한쪽을 바꾸면 다른 쪽도 같이 고칠 것.

## 1. 화면: PokéStudy가 Daily Anatomy를 자기 안에 띄운다
- PokéStudy(junoshonen.github.io/PokeStudy)가 iframe으로 `https://junoshonen.github.io/Daily_anatomy_web/?embed=poke` 를 띄운다.
  같은 주소(origin) 아래라 구글 로그인·기기 저장소를 함께 쓴다.
- 사용자는 그 안에서 평소처럼 학습·퀴즈·문족을 고르고 푼다. 기록 저장·서버 연동은 Daily Anatomy가 평소대로 한다.
- `?embed=poke` 가 없거나 혼자 열렸으면 Daily Anatomy는 아무 신호도 안 보낸다 (lib/platform/embed_web.dart).

## 2. 신호 (window.postMessage, 같은 origin끼리만)
Daily Anatomy → PokéStudy (`src: 'da'`) — `type` = ttang(사진 학습)·cloze(빈칸)·mcq·short·rtype·jokbo, `study` = 학습(맞든 틀리든 한 턴)
| t | 내용 | 언제 |
|---|---|---|
| `ready` | — | Daily Anatomy가 켜졌을 때 |
| `start` | `qid`, `type`, `study`, `name` | 학습·퀴즈·문족 풀기 화면이 열렸을 때 |
| `shown` | `answered`: 이미 푼 문제인지 | 새 문제가 화면에 나올 때 |
| `graded` | `qid` 퀴즈 id, `card` 문제 id, `right` 맞힘?, `answer` 고른 답, `timed`, `type`, `study` | 한 풀이에서 그 문제를 처음 채점했을 때 (학습 O/X·객관식·주관식·R-type·문족·빈칸) |
| `done` | — | 다 풀었을 때 |
| `exit` | — | 풀기 화면을 닫을 때 |

PokéStudy → Daily Anatomy (`src: 'poke'`)
| t | 내용 | 뜻 |
|---|---|---|
| `lock` | `on`: true/false, `text`: 보여 줄 글 | 전투 진행 중이라 잠깐 못 고름 (풀기 화면에 `text`를 띄움) |

## 3. 서버 (Firebase daily-anatomy-3c048, 같이 씀)
| 위치 | Daily Anatomy | PokéStudy |
|---|---|---|
| `users/{uid}/backup/*` (학습·퀴즈·기록) | 읽고 씀 | 안 씀 |
| `users/{uid}/game/*` (게임 세이브) | 안 건드림 | 읽고 씀 |
| `users/{uid}/gamelog/*` (예전 방식: 게임에서 푼 결과) | 받아서 합치고 지움 | 이제 안 씀 (예전 게임이 남긴 것만 정리) |
- 보안 규칙 `firestore.rules`는 Daily Anatomy 저장소에 있는 것 하나만 진짜.

## 4. 사진·자료
- 문제 사진·문족 자료는 Daily Anatomy 사이트 `content/`. PokéStudy는 띄운 화면을 통해서만 본다.
- 포켓몬·게임 자료(`content/mon`, `content/game`)는 PokéStudy 저장소·사이트에만 있다.
