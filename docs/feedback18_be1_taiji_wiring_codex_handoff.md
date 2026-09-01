# 지시문 피드백18 BE-1 배선 — 태극노인 재작화 승격·배선 (아트 승인 완료)

발행: 2026-09-01 관제탑. 대상 후보: `codex/feedback18-be1-taiji-illust-20260901`
tip `da58597a6` (아트 커밋만 존재, 배선 미착수). 격리 브랜치에서 이어서 작업하라.
본 트리 편집·통합·푸시 금지.

## 작업 위치

- 워크트리: `D:\codex_tmp\bosspong_feedback18_be1_taiji_be4480204` (존재 확인됨)
- 브랜치: `codex/feedback18-be1-taiji-illust-20260901`, 현재 tip `da58597a6`
- **새 워크트리를 만들거나 기준선에서 다시 시작하지 말 것.** 기존 아트 커밋 위에
  배선 커밋을 얹어라.
- ⚠️본 트리는 그 사이 `700c8187d` 까지 크게 전진했다(피드백18 BA·BB·BC·BD 전량
  착지 포함). 그중 **BC 가 `tower_rpg_dialogue_*` 계열과 명판 내부 창 rect 를
  바꿨다**(UI-009 실측 콘텐츠 창 정본화). 배선 시 그 계약과 충돌하지 않게 하되,
  **리베이스하지 말고** 착지 시 관제탑이 3-way 로 흡수하게 두라.

## 관제탑 아트 승인

후보 C01 을 **승인한다**. 정체성 요소(태극 문양 후광·도포·지팡이·백발 수염)와
구도·크롭·화면 배치가 보존된 채 화풍만 전환됐다. 알파/누끼도 크로마 계약
(`#ff00ff`, `chroma_key.py --key magenta --pad 24`)을 따랐다.

## BE-1-W1 — 승격

- `candidate/taiji_elder_dialogue_scene_imagegen_c01_1696x954.png` 를 프로덕션
  경로로 승격하라. 현행 자산은
  `godot/assets/sprites/tower/noncombat/taiji_elder_dialogue_scene_imagegen_v1.png`
  (LFS 추적, `.import` 은 `vram_texture=false`, uid `uid://d3k4elu5j21l5`).
- **승격 방식 결정과 근거를 보고에 명시하라**:
  - (a) 같은 파일명 덮어쓰기 — uid·소비처 경로 전부 그대로. 단 실행 중인 세션은
    이미 로드한 리소스를 계속 쓰므로 새 플레이 세션이 필요하다.
  - (b) `_v2` 새 파일명 + 소비처 경로 갱신 — 롤백이 쉽고 실행 중 세션과 충돌이
    없다. 대신 아래 소비처 4곳을 모두 고쳐야 한다.
  - 관제탑 권고는 **(a) 덮어쓰기**다. 소비처가 경로 문자열을 여러 곳에 박아 두고
    있어 (b) 는 누락 위험이 크다.
- LFS: 이 경로는 이미 LFS 추적 대상이다. 승격 후 `git cat-file -p` 로 포인터가
  맞는지, 워크트리에는 **실바이트**가 있는지 둘 다 확인하라(포인터만 있는 상태로
  에디터에 노출되면 임포트가 실패로 못박힌다 — 아래 함정 참조).
- 캐릭터 단독 알파본(`taiji_elder_character_imagegen_c01_alpha.png`)은 현재
  프로덕션에 대응 소비처가 없다. 배선 대상이 아니면 후보 디렉토리에 남기고
  그 판단을 보고하라.

## BE-1-W2 — 소비처·씰 갱신

경로/자산을 참조하는 곳 전수(현행 4곳, 승격 방식이 (a)면 경로 변경은 없으나
해시·크기 기대값을 쓰는 씰은 갱신이 필요할 수 있다):

- `godot/scripts/tower_ascent/tower_noncombat_node_background_catalog.gd:13`
- `godot/tests/tower_noncombat_node_background_contract_smoke.gd:25,157`
- `godot/tests/tower_feedback13_question_node_integration_smoke.gd:46`
- `godot/tools/tower_feedback13_question_node_live_qa.gd:27`

씰은 자산 존재/`.import` 존재만 보는 게 아니라 **실제로 그려지는지**까지 관통해야
한다. `.godot/imported/...ctex` 경로 접두사를 기대하는 레그가 있으니 승격 후
재임포트가 반영됐는지 확인하라.

## BE-1-W3 — ⚠️ LFS 승격 임포트 함정 (필수 준수)

최근 실사고: LFS 추적 자산을 승격할 때 워크트리에 **포인터 텍스트가 먼저** 놓이면,
열려 있던 에디터가 그걸 PNG 로 임포트하려다 실패해 `.import` 의 `[remap]` 에서
`path*`/`metadata` 를 지우고 `valid=false` 를 기록한다. 그 뒤 실바이트를 채워도
Godot 은 **실패로 기록된 임포트를 일반 스캔에서 재시도하지 않는다** — 창 포커스도
에디터 재시작도 무반응이 된다.

- 승격은 **실바이트를 직접 쓰는 방식**으로 하라(후보 PNG 를 그대로 복사).
- 승격 후 `.import` 에 `valid=false` 가 생겼는지 확인하고, 생겼다면
  `.godot/imported/<name>-<hash>.md5` 삭제 + `.import` 을 커밋본으로 복원한 뒤
  에디터 포커스로 재임포트하라. 헤드리스 `--import` 는 에디터가 열려 있는 동안 금지.
- 재임포트 완료 판정은 `.md5` 의 `source_md5` 가 실제 파일 해시와 일치하는지로.

## 완료 기준

표준 게이트 전체(집중 스모크 + 역방향 RED, touched 경고 스캔, headless load,
CI/pre-push 락스텝 무손실, `git diff --check`) + **실창 Vulkan 캡처**로 태극노인
대화 장면 전/후 비교. 명판·대화창 크롬과 인물의 겹침이 없는지 UI-009 시각 피팅
검수를 동반하라(BC 착지로 명판 내부 창 rect 가 바뀌었다). 격리 후보에 새 커밋을
얹어 tip 을 회신하라.
