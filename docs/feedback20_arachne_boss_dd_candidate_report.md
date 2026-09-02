# 피드백20 배치 DD 격리 후보 보고

- 기준: `f1a28ebe5`
- 브랜치: `codex/feedback20-dd-arachne-20260902`
- 워크트리: `D:\codex_tmp\bosspong_feedback20_dd_f1a28ebe5`
- 상태: DD-1·DD-2·DD-3 구현/검증 완료
- 통합/푸시: 하지 않음

## 결정과 구현

### DD-1 거미줄 아트

v1은 파란 프린지와 과도한 막 밀도로 반려됐다. 판정문에 따라 내장 ImageGen으로 골격의
비대칭·처짐·굵기 변화는 보존하고, 은백색 실과 비어 있는 칸만 남긴 v2를 재생성했다.
같은 폴더에 완전 평면 `#ff00ff` raw, 정리된 RGBA alpha, 검정/밝은 회색 합성본,
약 100px 가독성 합성본을 `_v2` 파일로 제출했다.

cleaned 후보는 `1254x1254` RGBA, 긴 지름 `83.971%`, 네 모서리 alpha `0,0,0,0`,
청색/마젠타 프린지 각 `0`픽셀, 칸 내부 막 평균 alpha `0.000/255`다. SHA-256은
`2CD646F10E622EEDE3388534095B4BF25137CFCCD492E95CB8FA861738EE9CC3`이다. 생성·보정 프롬프트,
각 파일 해시와 QA 정의는 같은 폴더의 `README.md`에 기록했다.

관제탑 승인서에 따라 cleaned 후보의 동일 바이트를
`res://assets/sprites/stage2/arachne_web_trap_texture.png`로 승격했다. `mode=2` 고품질 VRAM
import와 size-limit 0을 고정했고, 기존 Stage 2 actor → variant boss stage-entry prewarm 경로가
texture/shader/12개 `Sprite2D` 풀을 첫 전투 프레임 전에 준비한다. 기존 절차형 동심원·방사실은
승인 텍스처가 정상 준비된 production 경로에서 호출되지 않으며, 복구용 fallback만 남겼다.

텍스처는 실루엣 긴 지름이 기존 100px trap collision 지름과 맞도록 보정해 스케일하고, trap별
전용 고정-seed presentation RNG 회전값을 쓴다. 밝은 코어를 ADD로 합성하고 playfield Control clip과
캔버스→framebuffer 변환 fragment clip을 겹쳤다. 패들 AABB가 trap과 교차할 때만 실제 접점 주변
UV를 국소적으로 늘리며 idle 변형값은 정확히 0이다. 이 렌더 경로는 slow/dash 파괴 및 실공묶기
guard ownership을 읽거나 변경하지 않는다.

### DD-2 연쇄거미줄발사

원문이 비운 첫 발동 정책은 관제탑 기본안인 **4점 해금 뒤 다음 라운드 경계에서 즉시
1회 발동하고 이후 50초 cooldown**으로 결정했다. `reset()`은 양수 50초 initial을
재장전하고, 해금 첫 시전과 이후 시전은 모두 50초를 재적재한다. `reset_round()`는
활성 연출만 취소하고 남은 cooldown을 보존하며 해금만으로 재시전하지 않는다.

HUD는 `score_latched` 대신 양수 `time` rail을 게시하고, 기존 `instant` metadata를
유지한다. `spider_rage`와 `web_rescue`가 동시에 ready이면 rage 하나만 먼저 열도록
production 우선순위를 봉인했다.

### DD-3 실공묶기 끊김

속도 임계는 관제탑 기본안인 `15 px/frame`으로 상수화했다. 기본 `7.65`보다 충분히
높고 cap `26` 안에서 고속 공만 분리하는 기준이다. 임계 이상 발사 기회마다 전용
authoritative RNG를 정확히 한 번 소비하며, 30% 성공 시 기존 break burst와
`play_spider_mine_setup` 효과음을 재사용하고 가드/ball-motion ownership을 열지 않는다.
같은 접근 기회의 반복 프레임은 재굴림하지 않고, 공이 이탈·하강·serve/reset 경계를
지나야 다음 기회를 연다. 임계 미만은 RNG를 소비하지 않고 기존 확정 가드를 유지한다.

## 검증

- DD-1 v2 raw: RGB, 네 모서리 `#ff00ff`, 네 변 비-`#ff00ff` 픽셀 0.
- DD-1 v2 cleaned: RGBA, 네 모서리 alpha 0, 실루엣 1028x1053(긴 지름 83.971%).
- DD-1 v2 프린지/막: `alpha > 16` 기준 청색 0, 마젠타 0; 3px 실 제외 칸 내부
  696,882픽셀의 평균 alpha 0.000/255.
- DD-1 v2 시각 QA: 검정·밝은 회색·약 100px 합성본에서 컬러 프린지와 채워진 막 없음,
  비대칭 방사실과 처진 나선실 식별 가능.
- 집중 GREEN: `stage2_arachne_boss_port_smoke`,
  `boss_gauge_to_cooldown_conversion_smoke`,
  `boss_skill_card_cooldown_contract_smoke` — `PASS=3 FAIL=0`.
- DD-3 고정 seed: `TRIALS=5000 BREAKS=1499 RATIO=0.2998`, 임계 미만 0 roll,
  broken guard false, 동일 기회 단일 roll.
- 전용 cooldown 씰: `BOSSES=4 SKILLS=12`, activation/reload/round preserve/HUD 각각 12.
- 전수 카드 씰: `BOSSES=14 SKILLS=39 TIME=33 SCORE_LATCHED=1`,
  `ROUND_TRANSITION_CHECKS=35 ROUND_PRESERVE=34`.
- DD-2 역방향 RED:
  `FEEDBACK20_DD2_SPIDER_RAGE_ROUND_REPEAT_FIXTURE=1`에서 라운드 반복·잔량 보존 단언이
  의도대로 실패했다.
- DD-3 제거 RED:
  `FEEDBACK20_DD3_WEB_RESCUE_BREAK_REMOVAL_FIXTURE=1`에서 `BREAKS=0 RATIO=0.0000`으로
  확률/unguarded 단언이 의도대로 실패했다.
- 역방향 환경 변수를 제거한 뒤 동일 3개 집중 스모크를 다시 GREEN으로 복구했다.
- touched warning scan: 4개 GDScript, 경고 0.
- headless load: source/`.import` hash가 일치한 task-local font cache 2개만 보강한 뒤
  `[ApplicationQuitCoordinator] graceful headless shutdown complete`, wrapper GREEN.
- agent harness: GREEN.
- CI/pre-push: 각 330개, delta 0; DD-1 배선 스모크를 포함해 양쪽 등록.
- `git diff --check`: GREEN.
- DD-1 런타임 PNG: 승인 후보와 SHA-256 동일, 1254x1254 RGBA 및 alpha>16 bbox
  `(113,100,1028,1053)` 고정, 고품질 VRAM import/size-limit 0.
- DD-1 production 씰: Stage 2 진입 prewarm → variant boss renderer → retained Sprite2D/ADD/
  이중 playfield clip 경로, 전용 presentation RNG 및 gameplay RNG 추가 소비 0.
- DD-1 guard 동일성: idle/warp 양쪽에서 Web Trap slow·dash 파괴 및 실공묶기 guarded/broken와
  전용 authoritative break roll이 동일.
- DD-1 역방향 RED: 텍스처 교체 복구와 UV warp 제거 fixture가 각각 production-route와
  contact-warp 단언을 의도대로 실패시킨다.
- DD-1 최종 집중 GREEN: 배선/Arachne/cooldown 2종/variant snapshot 5개,
  `PASS=5 FAIL=0`; 두 DD-1 fixture를 제거한 뒤 정상 환경 복원 확인.
- DD-1 touched warning scan: 5개 GDScript, 경고 0. headless load와 agent harness도 GREEN.
- DD-1 비헤드리스 Vulkan 2020x1246: dark-stage `strong_lit=412`, 동일 idle 재촬영
  `idle_delta=0`, 패들 통과 UV 변형 `passing_delta=956`, 왼쪽 pillar `clip_leak=0`;
  `01_idle.png`와
  `02_paddle_pass.png` 2장을 task-local evidence 폴더에 저장했다.

## 통합 경계

DD-1 v2 승인 후속 배선까지 동일 격리 브랜치의 별도 커밋으로 준비한다. 통합·푸시는 관제탑이
후속 tip을 검토한 뒤 수행한다.
