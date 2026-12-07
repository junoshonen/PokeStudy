// PokéStudy — Daily Anatomy의 학습·퀴즈를 연료로 하는 포켓몬 게임 (PC: 모험·배틀 / 휴대폰: 공부하며 알 깨기 mobile.dart)
// 빌드: flutter build web -t lib/game/main.dart  (진짜 사이트는 --dart-define=GAME_SITE=true)
// 흐름: 시작(구글 로그인) → 처음이면 호박사 소개(이름·성별) → 스타팅(1~4세대 12마리) → 시작 메뉴
//       시작 메뉴: 모험하기 · 배틀하기 · 산책하기(알 깨기) · 상점 · 박준호의 PC · 도감 · 설정  (전투는 다음 단계)
import 'package:flutter/material.dart';

import 'adventure.dart';
import 'da_frame.dart';
import 'dex.dart';
import 'guide.dart';
import 'items.dart';
import 'link.dart';
import 'mobile.dart';
import 'px.dart';
import 'pc.dart';
import 'pokedex.dart';
import 'save.dart';
import 'scenes.dart';
import 'settings.dart';
import 'shop.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const GameApp());
  loadGameFonts();
  loadFrontAtlas();
  dex.load();
  items.load().catchError((_) {});
  link.init();
  // 탭을 닫거나 다른 창으로 가면 세이브를 바로 씀 (자동 저장 3초 기다리지 않고)
  AppLifecycleListener(onHide: () => save.flush(), onPause: () => save.flush());
}

class GameApp extends StatelessWidget {
  const GameApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'PokéStudy',
        debugShowCheckedModeBanner: false,
        navigatorObservers: [FrameCoverObserver()],
        theme: ThemeData(
          useMaterial3: true,
          scaffoldBackgroundColor: Colors.white,
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF4338CA), surface: Colors.white),
          splashFactory: NoSplash.splashFactory,
          highlightColor: Colors.transparent,
        ),
        home: const Scaffold(backgroundColor: GameStage.outside, body: GameRoot()),
      );
}

enum Scene { title, intro, starter, menu, dex, adventure, battle, walk, shop, pc, settings, guide }

class GameRoot extends StatefulWidget {
  const GameRoot({super.key});
  @override
  State<GameRoot> createState() => _GameRootState();
}

class _GameRootState extends State<GameRoot> {
  Scene _scene = Scene.title;
  String _name = '', _gender = 'm';
  String? _note;
  bool _settings = false;
  bool _savePulling = false;

  @override
  void initState() {
    super.initState();
    link.addListener(_onLink);
    save.addListener(_rebuild);
    fontsReady.addListener(_rebuild);
    _waitDex();
  }

  Future<void> _waitDex() async {
    while (!dex.ready && dex.error == null) {
      await Future.delayed(const Duration(milliseconds: 200));
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    link.removeListener(_onLink);
    save.removeListener(_rebuild);
    fontsReady.removeListener(_rebuild);
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  /// 로그인(또는 체험) 되면 세이브 받기 → 있으면 시작 메뉴, 없으면 소개부터
  Future<void> _onLink() async {
    if (!link.loaded) {
      save.loaded = false;
      if (mounted) setState(() => _scene = Scene.title); // 준비 끝·로그인 실패 등도 다시 그림
      return;
    }
    if (_scene != Scene.title || _savePulling || save.loaded) {
      _rebuild();
      return;
    }
    _savePulling = true;
    await save.load();
    _savePulling = false;
    if (!mounted) return;
    setState(() {
      if (save.exists && save.party.isNotEmpty) {
        save.healAll();
        // 설명서를 아직 안 봤으면 먼저 (처음 한 번)
        _scene = save.opts['guide'] == true ? Scene.menu : Scene.guide;
        _note = '어서 와, ${save.name}!\n오늘도 함께 공부해 볼까?';
      } else {
        _scene = Scene.intro;
      }
    });
  }

  void _menuPick(int i) {
    switch (i) {
      case 0:
        setState(() {
          _scene = Scene.adventure;
          _note = null;
        });
      case 1:
        setState(() {
          _scene = Scene.battle;
          _note = null;
        });
      case 2:
        setState(() {
          _scene = Scene.walk;
          _note = null;
        });
      case 3:
        setState(() {
          _scene = Scene.shop;
          _note = null;
        });
      case 4:
        setState(() {
          _scene = Scene.pc;
          _note = null;
        });
      case 5:
        setState(() {
          _scene = Scene.dex;
          _note = null;
        });
      case 6:
        setState(() {
          _scene = Scene.guide;
          _note = null;
        });
      case 7:
        setState(() {
          _scene = Scene.settings;
          _note = null;
        });
      default:
        setState(() => _note = '${josa(['모험하기', '배틀하기', '프렌들리숍', '박준호의 PC'][i], '은', '는')}\n아직 준비 중입니다.');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!dex.ready) {
      return GameStage(
        child: Stack(children: [
          const Positioned.fill(child: FieldBg()),
          Center(child: PWindow(child: PText(dex.error == null ? '준비 중입니다…' : '자료를 불러오지 못했습니다\n${dex.error}', size: 13))),
        ]),
      );
    }
    // 휴대폰: 배틀 없이 '공부하며 알 깨기' 화면만 (11/20 준호님). 처음 시작(로그인·소개·스타팅)은 PC와 같음
    // 11/29 준호님: 휴대폰에서도 [PC 화면]으로 모험·배틀 가능 (save.opts.phonePc)
    if (isPhone(context) && save.opts['phonePc'] != true && link.loaded && save.exists && save.party.isNotEmpty && !const {Scene.title, Scene.intro, Scene.starter}.contains(_scene)) {
      return Stack(children: [
        Positioned.fill(
            child: MobileHome(
          onSettings: () => setState(() => _settings = true),
          onPc: () => setState(() {
            save.opts['phonePc'] = true;
            save.changed();
            _scene = Scene.menu;
            _note = null;
          }),
        )),
        if (_settings) Positioned.fill(child: _SettingsPanel(onClose: () => setState(() => _settings = false))),
      ]);
    }
    // 산책하기 (11/24 준호님): PC에서도 휴대폰처럼 공부하며 알 깨기 — 휴대폰 화면 그대로, 화면 전체
    if (_scene == Scene.walk) {
      return MobileHome(
        onSettings: () {},
        onBack: () => setState(() {
          _scene = Scene.menu;
          _note = null;
        }),
      );
    }
    // 모험하기는 화면 전체 (왼쪽 문제 · 오른쪽 전투)
    if (_scene == Scene.adventure || _scene == Scene.battle) {
      return AdventureScene(
        key: ValueKey(_scene),
        trainer: _scene == Scene.battle,
        onExit: (note) => setState(() {
          save.healAll();
          _scene = Scene.menu;
          _note = note.isEmpty ? null : note;
        }),
      );
    }
    final Widget scene = switch (_scene) {
      Scene.title => TitleScene(onSettings: () => setState(() => _settings = true)),
      Scene.intro => IntroScene(
          onDone: (n, g) => setState(() {
                _name = n;
                _gender = g;
                _scene = Scene.starter;
              })),
      Scene.starter => StarterScene(onPick: (sp) {
          save.startNew(_name, _gender, Mon.create(sp, 5));
          setState(() {
            // 처음이면 설명서부터 (닫으면 시작 메뉴)
            _scene = Scene.guide;
            _note = '${josa(dex.sp(sp).name, '과', '와')} 함께하는\n모험이 시작됐어!';
          });
        }),
      Scene.menu => MenuScene(
          onPick: _menuPick,
          note: _note,
          onPhone: isPhone(context)
              ? () => setState(() {
                    save.opts.remove('phonePc');
                    save.changed();
                  })
              : null),
      Scene.dex => PokedexScene(onBack: () => setState(() => _scene = Scene.menu)),
      Scene.shop => ShopScene(onBack: () => setState(() => _scene = Scene.menu)),
      Scene.pc => PcScene(onBack: () => setState(() => _scene = Scene.menu)),
      Scene.guide => GuideScene(onClose: () {
          save.opts['guide'] = true;
          save.changed();
          setState(() => _scene = Scene.menu);
        }),
      Scene.settings => SettingsScene(onBack: () => setState(() => _scene = link.loaded && save.exists ? Scene.menu : Scene.title)),
      Scene.adventure || Scene.battle || Scene.walk => const SizedBox(),
    };
    return GameStage(
        child: Stack(children: [
      Positioned.fill(child: AnimatedSwitcher(duration: const Duration(milliseconds: 250), child: KeyedSubtree(key: ValueKey(_scene), child: scene))),
      if (_settings) Positioned.fill(child: _SettingsPanel(onClose: () => setState(() => _settings = false))),
    ]));
  }
}

/// 설정 (지금은 기본만 — 6단계에서 채움)
class _SettingsPanel extends StatelessWidget {
  final VoidCallback onClose;
  const _SettingsPanel({required this.onClose});
  @override
  Widget build(BuildContext context) {
    final items = ['돌아가기', if (link.loaded) (link.demo ? '체험 끝내기' : '로그아웃')];
    return ColoredBox(
      color: const Color(0x88000000),
      child: Center(
        child: PWindow(
          width: 260,
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const PText('설정', size: 16, bold: true, color: PX.gold),
            const SizedBox(height: 6),
            if (link.user != null) PText('계정: ${link.user!.email ?? ''}', size: 10, color: PX.inkDim),
            if (save.exists) PText('트레이너: ${save.name}', size: 10, color: PX.inkDim),
            const SizedBox(height: 8),
            PMenu(
              items: items,
              size: 14,
              onPick: (i) async {
                if (i == 1) {
                  await save.flush();
                  await link.signOut();
                }
                onClose();
              },
            ),
          ]),
        ),
      ),
    );
  }
}
