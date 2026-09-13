# RS-2 반탄검기 1차 실플레이 피드백

검토 후보 브랜치: `codex/viper-ricochet-slash-rs2-20260914`.
작업 시작 기준선: `aa6fd69c39eeac42084d67c2eb762d9e493b95da`.
`git merge-base --is-ancestor 15fec2517 aa6fd69c39` exit 0을 확인했다.
기존 `E:/claude_tmp/bosspong_sound_gate_db055c3e1`의 porcelain 0을 확인한 뒤 재사용했다.
본 트리 편집·통합·푸시는 수행하지 않았다. 착지는 관제탑 소유다.

## 구현

- 실제 발사 속도: **19.5 px/frame**, 방향별 속도 `(±14.937867, -12.534358)`.
- 기력 **120**, 쿨타임 **10초**를 판정용 맵과 `SKILL_DATA` 모두에 반영했다.
- 반탄검기 툴팁만 `기력 120 소모`로 변경했다. EN/ZH/JA/ES/PT/RU 번역 6줄을 추가했다.
  월담야습의 기존 180 문구와 비급 설명은 보존했다.
- 기존 비트맵을 `BLADE_TINT=(1, .34, .26)`, `TRAIL_TINT=(1, .22, .18)`로 그린다.
  쿼드 along `-122/+26`, across `±32`, 잔광 폭 5·알파 0.5,
  스파크 반경 26, 버스트 배율 `lerpf(.9, 1.4, ratio)`를 적용했다.
- `STEEL`, 오브 색·아이콘, 텍스처 source rect는 보존했다.
  충돌 반경 14·수명 96프레임·반사·공/보스 판정·96px 반동·0.4초 잠금은 동일하다.
  셰이더 검기 제작은 기존 Claude 후속 범위다.

생산 경로는 `viper_skill_ricochet_slash_runtime`의 발사/렌더,
`viper_skill_config`의 비용·쿨타임 조회와 HUD 데이터,
`smasher_skill_orb_tooltip_renderer`의 조작 행이다.
등록·습득·비급 지급·저장/장착 경로는 이번 수치 변경에 추가 수정이 필요하지 않으며
초식 경로/비급 도감 회귀 스모크로 확인했다.

## 검증 분류

| 게이트 | 실제 결과 |
| --- | --- |
| 필수 스모크 4종 최종 묶음 | **GREEN**, wrapper exit 0, `Smoke summary: PASS=4 FAIL=0 TOTAL=4` |
| `viper_ricochet_slash_smoke` | `RS1 checks=500 failures=0`, `viper_ricochet_slash_smoke: ok` |
| `wall_leap_slash_facing_smoke` | `wall_leap_slash_facing_smoke: ok` |
| `perk_fusion_character_skill_edge_smoke` | `perk_fusion_character_skill_edge_smoke: ok` |
| `viper_manual_collection_rebrand_smoke` | `viper_manual_collection_rebrand_smoke: ok` |
| 접촉 `.gd` warning scan | **GREEN**, wrapper exit 0, 6 scripts, `Godot warning scan passed with no GDScript warnings.` |
| 역변경 3건 | 의도한 **RED**, 각각 wrapper exit 1. 복원 후 wrapper exit 0, 500 checks GREEN |
| Vulkan QA | **GREEN**, wrapper exit 0, 760×750, content scale DISABLED, 3장 직접 검사 |
| headless load | **환경 RED**, wrapper exit 1 / engine exit 0. 정상 종료 마커는 존재 |
| 로케일 범위 | `git diff --numstat -- godot/scripts/core/language_settings_data.gd`: **6 additions / 0 deletions** |

실행 명령과 원문 출력: [rs2_validation.txt](rs2_validation.txt).
동시 실행 래퍼는 `-AllowDuringPlay` 및 BelowNormal 우선순위 검증과 복원을 사용했다.
사용자의 기존 에디터는 유지했으며 headless import를 수행하지 않았다.

비급 도감 최초 묶음은 `PASS=3 FAIL=1`이었다. HEAD LFS OID와 일치하는
`triumph_kindle_orb.png`, `tower_ember_capacity_perk_icon_traditional_v1.png` 원본,
그리고 `.import`·source MD5가 일치하는 `nekuring_cutin_art.png` 캐시를 제한적으로
복구한 뒤 단독 및 최종 4종 묶음이 통과했다. 검사 후 두 원본은 작업 전 LFS 포인터
바이트로 복원했으며, 생산 에셋 변경 및 캐시는 커밋에 포함하지 않는다.
도감 스모크의 기존 threaded-prewarm 지연 경고는 남아 있다.

전체 로드는 로딩 UI·라투디·메뉴 등 범위 밖 LFS 원본/캐시가 누락되어 실패했다.
예: `hwangyeok_ink_body_l1_v1.png`, `confirm_dialog_panel_imagegen_v1.png`는
기준선과 동일한 LFS 포인터이고 지정 `.ctex`가 없다.
22개 SCRIPT ERROR는 Tower/메뉴의 에셋 preload 실패·타입 추론·종속 컴파일 실패이며,
반탄검기 아이콘 누락 메시지는 0개다. 전체 프로젝트 GREEN을 주장하지 않는다.
이번 기준선에서 원본 코드로 전체 load를 재실행한 비교나 nightly/독점 실플레이 측정은
수행하지 않았다. 상세 분류·로그 해시·선별 복구 해시는
[rs2_environment.txt](rs2_environment.txt)에 있다.

## 실제 역변경 반증

테스트 기대값을 유지하고 생산 상수/판정 맵만 각각 변경한 뒤 실제 래퍼를 실행했다.
각 임시 변경은 `finally`에서 원복했다. [원문 로그](rs2_reverse.txt).

1. `PROJECTILE_SPEED: 19.5 → 15.0`, **500 checks / 17 failures**, wrapper exit 1:
   - `ERROR: leg6 vx actual=11.4907 expected=14.9400`
   - `ERROR: leg7 first reflection actual=-11.4907 expected=-14.9400`
   - `ERROR: leg7 second unlimited reflection actual=-11.4907 expected=14.9400`
2. `SKILL_COSTS.ricochet_slash: 120.0 → 180.0`, **500 checks / 8 failures**, wrapper exit 1:
   - `ERROR: leg1 spawn charges 120 actual=320.0000 expected=380.0000`
3. `COOLDOWN_SECONDS.ricochet_slash: 10.0 → 22.0`, **500 checks / 2 failures**, wrapper exit 1:
   - `ERROR: leg10 cooldown actual=22.0000 expected=10.0000`

벽 반사 레그는 수동 속도 벡터 대신 실제 발사체의 속도를 보존하고 위치만 이동한다.
그래서 발사 속도를 되돌리면 레그 6과 7이 함께 실패한다.
119/120 경계의 발동·잔여 기력·발사 개수, 좌우 발사 속도,
95프레임 생존/96프레임 소멸, 공의 최소 속도/기존 속도×1.05 양쪽도 검증한다.
툴팁 레그 13은 기존 예산 검증을 유지했다.

## 캡처

기존 QA 도구에 `-Rs2` 옵션을 추가했다. 기존 프레임 진행과 draw 대기는 동일하며,
요청한 세 장만 `rs2_` 접두어로 저장해 기존 승인 이미지를 보존한다.
실제 Player controller/ball motion/Stage 1 actor renderer/skill renderer를 사용한
기존 QA fixture의 Vulkan 캡처다. 전체 실플레이 화면 승인을 대신하지 않는다.

| 프레임 | 플레이어 x / 기력 | 캡처 |
| --- | --- | --- |
| 스폰 버스트 | 300 / 380 | [rs2_02_spawn_burst.png](rs2_02_spawn_burst.png) |
| 첫 벽 반사 직후 | 204 / 380 | [rs2_04_first_wall_reflection.png](rs2_04_first_wall_reflection.png) |
| 공 타격 순간 | 204 / 410 | [rs2_05_ball_hit.png](rs2_05_ball_hit.png) |

붉은 본체·버스트·벽 스파크·굵어진 잔광을 직접 확인했다.
기존 경계 클리핑을 유지하며 보이는 크기만 확대했다.
세 PNG의 크기와 SHA-256은 [rs2_capture_manifest.json](rs2_capture_manifest.json)에 기록했다.
기존 LFS 규칙이 세 캡처에 적용된다.

## 재현

격리 트리의 `godot/`에서:

```powershell
./tools/run_smoke_tests.ps1 -Tests @('res://tests/viper_ricochet_slash_smoke.gd','res://tests/wall_leap_slash_facing_smoke.gd','res://tests/perk_fusion_character_skill_edge_smoke.gd','res://tests/viper_manual_collection_rebrand_smoke.gd')
./tools/run_warning_scan.ps1 -Paths @('res://scripts/characters/viper_skill_ricochet_slash_runtime.gd','res://scripts/characters/viper_skill_config.gd','res://scripts/core/language_settings_data.gd','res://scripts/hud/smasher_skill_orb_tooltip_renderer.gd','res://tests/viper_ricochet_slash_smoke.gd','res://tools/ricochet_slash_windowed_qa.gd')
./tools/run_ricochet_slash_windowed_qa.ps1 -Rs2
./tools/run_headless_load_check.ps1
```

LFS 원본과 해당 기준선의 import 캐시가 필요하다. 기존 격리 트리의 도감 검증용
선별 복구 도구는 `E:/claude_tmp/rs2_assets.py`에 있으며 영수증 해시를 먼저 확인한다.
최종 staged 범위 및 `git diff --cached --check` 결과는
[rs2_staging.txt](rs2_staging.txt)에 기록한다.
