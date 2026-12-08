// PokéStudy 설명서: 처음 시작할 때 한 번 + 시작 메뉴 '설명서'. 호박사가 쪽마다 설명 (공부와 게임이 어떻게 이어지는지)
import 'package:flutter/material.dart';

import 'px.dart';
import 'scenes.dart' show Person;

class _Page {
  final String title;
  final List<String> lines;
  const _Page(this.title, this.lines);
}

const _pages = [
  _Page('PokéStudy란?', [
    'Daily Anatomy에서 만든 내 학습·퀴즈로 진행하는 포켓몬 게임이다.',
    '게임 안에 Daily Anatomy가 그대로 들어 있다. 같은 구글 계정이라 내 학습·퀴즈·문족이 다 보인다.',
    '문제를 풀며 포켓몬을 키우고, 도감을 채워 보자!',
  ]),
  _Page('문제 하나 = 전투 한 턴', [
    '모험하기·배틀하기를 고르면 왼쪽에 Daily Anatomy, 오른쪽에 전투가 나온다. 왼쪽에서 학습·퀴즈를 골라 풀기 시작하면 모험이 시작된다.',
    '[퀴즈] 맞혀야 내 포켓몬이 움직인다. 틀리면 머뭇거리고 상대만 공격한다. 문제 위 게이지: 3초 안 강한 공격(1.2배) · 12초 안 중간 · 그 뒤 약한 공격(0.8배).',
    '[R-type] 보기가 15개라 어려운 만큼, 맞히면 기술이 1.5배 세다.',
    '[학습] 배우는 과정이라 맞든 틀리든 한 문제를 넘기면 한 턴 움직인다.',
    '답을 고르면 전투 턴이 먼저 진행되고, 턴이 끝나면 다음 문제로 넘어간다. (기다리는 시간은 문제 시간에 들어가지 않는다)',
  ]),
  _Page('문제 푸는 화면', [
    '왼쪽은 Daily Anatomy 사이트 그대로다. 왼쪽을 한 번 누른 뒤에는 키보드 단축키도 같다. (게임 칸을 누르면 키보드는 게임으로)',
    '학습: X 정답 확인 → Z 틀림 / C 맞음',
    '퀴즈: 보기를 누르거나 숫자 키, 정답 확인은 S',
    '푼 결과는 Daily Anatomy가 그대로 저장한다.',
  ]),
  _Page('자동 사냥', [
    '전투 화면 아래 [자동 사냥] 스위치를 켜면 문제만 풀면 된다.',
    '기술 고르기(가장 잘 통하는 기술), 안 통하면 교체, 쓰러지면 다음 포켓몬, HP가 적으면 회복약을 저절로 한다.',
    '연출 없이 결과만 바로 보여 준다. 새 기술은 가장 약한 기술보다 세면 바꿔서 배운다. 전멸하면 회복하고 처음부터 다시 간다.',
    '포켓몬을 잡고 싶으면 자동 사냥을 끄고 가방 → 볼을 던지자.',
  ]),
  _Page('모험하기', [
    '지역마다 사는 야생 포켓몬과 레벨이 정해져 있다. 마을 근처는 낮고(2~6), 멀어질수록 높다(최대 45~55). 내 레벨에 맞는 곳으로 가자.',
    '[지도]에서 지역 칸의 [출현]을 누르면 그곳에 나오는 포켓몬을 희귀도별로 볼 수 있다. 못 만난 포켓몬은 그림자로 보인다.',
    '10번째에는 그 지역의 주인(보스)이 나온다. 보스는 그 지역 최고 레벨보다 조금 높다.',
    '가방 → 볼로 잡을 수 있다. 약하게 만들거나 상태 이상이면 잘 잡힌다.',
    '이기거나 잡으면 바로 다음 포켓몬이 나온다. 도망친 전투는 세지 않는다.',
    '보스를 이기면 이어진 지역이 지도에 열린다. 다른 지역으로 가려면 [지도]에서 고른다. 그만둘 때는 아래 [모험 그만두기].',
    '배틀하기에서 관장을 이기면 알, 챔피언을 이기면 엄청 희귀한 알을 받는다. 알은 계속 쌓인다. 산책하기(또는 휴대폰)에서 공부를 시작할 때 키울 알을 고르면, 한 문제 풀 때마다(맞든 틀리든) 그 알이 자라고 다 차면 깨어난다.',
    '전멸해도 잃는 것 없이 메뉴로 돌아온다.',
  ]),
  _Page('배틀하기', [
    '여러 트레이너와 연달아 승부한다. 이기면 상금, 지면 돈을 조금 잃는다.',
    '트레이너 승부에서는 도망칠 수 없고 볼도 못 던진다. 가방의 회복약은 쓸 수 있다.',
    '가끔 관장이, 아주 가끔 챔피언이 나온다. 희귀한 포켓몬을 쓰지만 이기면 상금과 도구를 많이 준다.',
    '관장은 1점, 챔피언은 3점. 3점이 모일 때마다 전설의 포켓몬이 하나 풀린다 (드문 전설일수록 늦게).',
    '풀린 전설의 포켓몬은 모험하기에서 가끔 만날 수 있다.',
  ]),
  _Page('그 밖의 메뉴', [
    '프렌들리숍: 볼·상처약·배틀 도구·진화의 돌·기술머신을 산다. 기술머신 주머니에서 1~5세대 기술을 전부 살 수 있다(비전머신은 써도 안 없어짐, 원작에서 그 기술을 배울 수 있는 포켓몬만). 물건을 누르면 오른쪽에 설명(기술머신은 타입·위력·명중·설명)이 나오고, 한 번 더 누르거나 [사기]로 산다. 기술머신은 이름 찾기와 타입 체크로 거를 수 있다. 중요한 물건의 학습장치(₩30,000, 하나만)를 사면 싸우지 않은 파티 포켓몬도 경험치를 절반 받는다(설정에서 켜고 끔).',
    '박준호의 PC: 끌어서 옮기기(화살표에 대면 옆 박스), 포켓몬 정보, 기술 떠올리기·순서, 진화의 돌·기술머신.',
    '도감: 만나고 잡은 포켓몬. 설명서: 이 안내. 설정: 대사 속도·전투 효과·플레이 이력.',
    '시작 메뉴로 돌아오면 포켓몬이 모두 회복된다. 저장은 자동이고, 왼쪽 위 [저장]으로 바로 할 수도 있다.',
  ]),
];

class GuideScene extends StatefulWidget {
  final VoidCallback onClose;
  const GuideScene({super.key, required this.onClose});
  @override
  State<GuideScene> createState() => _GuideSceneState();
}

class _GuideSceneState extends State<GuideScene> {
  int _i = 0;

  @override
  Widget build(BuildContext context) {
    final p = _pages[_i];
    final last = _i == _pages.length - 1;
    return Stack(children: [
      const Positioned.fill(child: FieldBg()),
      const Positioned(left: 4, bottom: 6, child: Person('ho')),
      Positioned(
        left: 150,
        right: 8,
        top: 8,
        bottom: 8,
        child: PWindow(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const PText('PokéStudy 설명서', size: 10, color: PX.inkDim),
              const Spacer(),
              PText('${_i + 1} / ${_pages.length}', size: 10, color: PX.inkDim),
            ]),
            const SizedBox(height: 4),
            PText(p.title, size: 16, bold: true, color: PX.frame),
            const SizedBox(height: 8),
            Expanded(
              child: SingleChildScrollView(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final l in p.lines)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 7),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Padding(padding: EdgeInsets.only(top: 4, right: 6), child: PCursor(size: 7)),
                        Expanded(child: PText(l, size: 12, height: 1.45)),
                      ]),
                    ),
                ]),
              ),
            ),
            Row(children: [
              PButton('닫기', size: 11, padding: const EdgeInsets.fromLTRB(8, 2, 8, 2), onTap: widget.onClose),
              const Spacer(),
              if (_i > 0)
                PButton('이전', size: 11, padding: const EdgeInsets.fromLTRB(8, 2, 8, 2), onTap: () => setState(() => _i--)),
              const SizedBox(width: 4),
              PButton(last ? '시작하자!' : '다음',
                  size: 11, padding: const EdgeInsets.fromLTRB(8, 2, 8, 2), onTap: last ? widget.onClose : () => setState(() => _i++)),
            ]),
          ]),
        ),
      ),
    ]);
  }
}
