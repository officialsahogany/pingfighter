# 잿불무녀 단홍 — 제작 및 검증 기록

2026-09-08. Godot 5층의 두 번째 보스 `danhong`. 홍련의 기본 진입을 유지하고
탑 슬롯 `floor_05_danhong` 및 스테이지 선택의 5층 보스 목록에 추가했다.
소유 모듈과 전투 설계는 [보스 설계](../../stage5_danhong_design.md)를 참고한다.

## 자산

- AutoSprite 생성 원본/동작은 `source/`, 격자별 확대 검수는 `qa/`에 보관한다.
- 생성 식별자는 `source_manifest.json`, 최종 격자·프레임·알파 경계·해시는
  `godot/assets/sprites/stage5/danhong/danhong_assets_manifest.json`이 권위다.
- 본체 8프레임, 4×2. 일반 셀 384×512, 대시 셀 448×512. 대시에는 부채의
  측면 여유만 추가했고 몸 크기와 발 기준점은 모든 동작에서 동일하다.
- 비대칭 가면/부채를 유지하며 좌우 반전을 사용하지 않는다. 걷기는 생성된
  16프레임 중 시간순 8프레임을 선택했다. 동작을 코드로 합성하지 않았다.
- 불기둥은 생성된 16프레임, 4×4, 셀 256×256이다. 부적과 낙인도 생성 비트맵이다.
- 최종 PNG 13개, 총 5,058,023바이트. VRAM 압축 고품질 import, mipmap 없음.
  최대 아틀라스 1792×1024. 전투 로딩에서 준비하며 그리기 중 이미지 로드를 하지 않는다.
- 가면 불일치/부채 잘림이 있던 후보는 런타임에 사용하지 않는다. 제공자 서명 URL,
  토큰, 인증 헤더를 프로젝트 파일에 저장하지 않았다.

## 통과한 검증

아래 실행은 저장소 PowerShell wrapper의 종료 코드 및 마지막 통과 문구로 확인했다.

- `stage5_danhong_combat_smoke`: 428개 검사. 실제 공 이동/이벤트 처리 경로,
  고속 swept collision, 부적 반사와 한 번만 파괴, 1/2/3개 생존 부적의 순차 소각,
  1초 예고, 낙인 위치 고정/회피/기절, 쿨타임 일시정지와 라운드 보존,
  의식 취소 후 실제 보스 감속 필드, 홍련 격리, 종료 정리.
- 역검증: 실제 공 이동의 단홍 충돌 분기를 임시 제거하자 10개 검사가 실패하고
  wrapper 종료 코드 1을 반환했다. 분기를 복구한 뒤 다시 통과했다.
- `stage5_danhong_integration_smoke`: 실제 모듈 카탈로그와 effects controller의
  단일 틱, 수입된 모든 자산, 스킬 카드 3개, 탑 초상, 결과 variant 전달,
  리플레이의 단홍 본체, 실제 detached FX registry의 해제 경로.
- `boss_skill_card_cooldown_contract_smoke`: 전체 15보스/42스킬 계약.
- 탑 보스 레지스트리 및 층 계약: 5층 플레이 가능 보스 2종.
- `variant_boss_display_name_smoke`: 이름 및 지원 6개 번역 언어 포함 7개 검증 경로.
- 기존 홍련 boss-hit starpoint 검사. 단홍은 홍련의 용 구슬/화염 스킬을 실행하지 않는다.
- 수정 GDScript 대상 경고 스캔, headless load, 단홍 관련 경로 `git diff --check`.
- CI/pre-push 최종 작업 트리 목록은 443개로 일치하며 단홍 전용 검사 2개를 함께 등록했다.

## 실제 화면

`run_tower_ascent_boss_entry_visual_qa.ps1 -SlotId floor_05_danhong`은
홍련으로 실제 부팅한 뒤 탑의 생산 전환 경로로 단홍에 진입했다. 임의 프레임 수 뒤에
동기 초기화하던 기존 QA를 실제 boot prewarm 완료를 기다리도록 갱신했다.

최종 실행: Vulkan Forward Mobile, RTX 5070, 1280×720. 종료 코드 0,
`tower_ascent_boss_entry_visual_qa: ok`, wrapper PASS.
동시 실행 시 BelowNormal 우선순위를 확인했고 다른 게임/에디터를 종료하지 않았다.

- [부적 결계](qa/runtime_barrier_1280x720.png)
- [1초 예고](qa/runtime_warning_1280x720.png)
- [불기둥 및 스킬 카드](qa/runtime_flame_1280x720.png)
- [부적 전부 파괴](qa/runtime_ritual_broken_1280x720.png)
- [라운드 정리 후](qa/runtime_cleaned_1280x720.png)
- [전투 화면의 패배 동작](qa/runtime_defeat_1280x720.png)
- [현재 정산 두루마리](qa/runtime_result_1280x720.png)

현재 결과 화면은 전투 화면 위에 정산 두루마리를 얹는다. 패배 본체는 실제
`victory_loot_phase_state` → actor context → 단홍 renderer 경로로 그린다.
사용하지 않는 예전 결과 전용 본체 렌더러에는 새 분기를 남기지 않았다.
전투 진입은 실제 전환을 실행하며, 각 스킬 캡처는 그 뒤 상태의 시간을 고정한 시각 fixture다.

## 별도 기록 및 범위

- Vulkan QA는 정상 종료했지만 종료 때 `ObjectDB instances leaked at exit` 경고가
  남았다. 이 경고의 개별 객체/원인은 이번 범위에서 특정하지 않았다.
- 기존 `tower_boss_routing_smoke`의 F1 재진입 경제 fixture는 새 불씨 런 필드와
  `chance_gems` 값에 대한 구형 기대값 때문에 실패했다. 단홍과 무관한 경제 규칙을
  이 작업에서 변경하지 않았다.
- 전체 트리 diff check에는 기존 `NanumBrushScript-OFL.txt` 2/24행의 공백 오류가
  있었다. 단홍 수정 경로 검증은 통과했다.
- HEAD 기반 focused inventory 검사에는 기존 누락 참조 8개가 보고됐다.
  작업 트리 CI/pre-push 일치와 이번 두 검사 파일의 존재는 별도로 확인했다.
- 냉간 로딩/정상 플레이 성능 합격을 주장하지 않는다. 야간 검사와 다른 세션이
  동시 실행 중이어서 이번 Vulkan 실행은 기능 및 화면 검증이다. 전체 nightly는 실행하지 않았다.
- 착수 HEAD `10c46023e386fb5ababd41a198b008aa231e52aa`; 최종 검증 중 다른 작업의
  불씨 착지로 HEAD가 `2562a980a9a32f39c7c0317fdb4c27b65f61416c`로 변경됐다.
  마지막 상태 확인 시 HEAD는 `7241b944a81afee4046df9ff3ea8079876774c01`이었다.
  단홍은 작업 트리 변경이며 이 작업에서는 stage/commit/push를 하지 않았다.
