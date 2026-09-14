# RS-3 최종 정정 후보 — 기력 90 / 쿨타임 7초

브랜치 `codex/viper-ricochet-slash-rs3-20260914`, 기준선
`249122f56c58ff49d950dfd4d044790d41768bb7` (`2ad92e548` 이후 RS-3 §5 정정 HEAD).
지정된 기존 게이트 `E:/claude_tmp/bosspong_sound_gate_db055c3e1`를 재사용했다.
본 트리 편집·통합·푸시는 수행하지 않았다. 착지와 v2 아트 육안 승인은 관제탑 소유다.

## 구현 결과

- 발사 속도 **25.35**, 실제 속도 벡터 `(±19.419227, -16.294666)`.
- 판정 맵과 `SKILL_DATA` 모두 기력 **90.0**·쿨타임 **7.0**.
- 조작 툴팁은 `기력 90 소모`, EN/ZH/JA/ES/PT/RU 6개 번역을 반영했다.
  반탄검기 전용 120 키를 90 키로 교체했으며 80 키는 만들지 않았다.
- 씰은 레그 1의 **500→410**, 레그 10/12의 **89 거부 / 90 허용**, 쿨타임 **7.0**을 검증한다.
  90 기력의 실제 발사 개수 1·잔여 기력 0, 89 기력의 발사 개수 0·잔여 기력 89도 확인한다.
- 속도 레그 6·7·8의 기대 벡터를 갱신했다. 벽 반사는 실제 발사 속도를 보존한 채 위치만 옮겨
  검증한다. 두 번째 벽까지 39회 추가 ball pass, 남은 수명 56프레임을 확인한다.
- 반경 14·수명 96·반사·공/보스 판정·반동·0.4초 잠금·RS-2 임시 붉은 표현은 유지했다.
- 오브/비급 표지를 붉은 검기 v2로 교체했다. 등록 경로 5개 파일을 갱신하고
  생산 v1 PNG·`.import`·manifest 6개 파일을 제거했다.

생산 소유자는 `viper_skill_ricochet_slash_runtime`(발사), `viper_skill_config`(판정/HUD 데이터),
`smasher_skill_orb_tooltip_renderer`(조작 행), `battle_skill_icon_paths`와
`runtime_perk_icon_renderer`(오브/비급 경로)다. 기존 습득·장착·저장·초식 지급 경로는 유지한다.

## 실제 검증

| 게이트 | 결과 |
| --- | --- |
| 필수 스모크 4종 | **GREEN**, wrapper exit 0, `Smoke summary: PASS=4 FAIL=0 TOTAL=4` |
| 반탄검기 씰 | `RS1 checks=500 failures=0`, `viper_ricochet_slash_smoke: ok` |
| 월담야습 방향 | `wall_leap_slash_facing_smoke: ok` |
| 초식 지급 경로 | `perk_fusion_character_skill_edge_smoke: ok` |
| 비급 디버그 탭 | `runtime_perk_debug_picker_tabs_smoke: ok` |
| warning scan | **GREEN**, 수정 `.gd` 9개, wrapper exit 0, `Godot warning scan passed with no GDScript warnings.` |
| v2 에디터 재임포트 | **GREEN**, wrapper exit 0, `RS1_EDITOR_IMPORT_OK textures=2 focus_reimport=true` |
| Vulkan 아이콘 QA | **GREEN**, wrapper exit 0, 760×750 / content scale DISABLED / production renderer 8 draws |
| 역변경 3건 | 의도한 **RED** 각각 wrapper exit 1, 복원 뒤 wrapper exit 0 / 500 checks GREEN |
| 전체 headless load | **환경 RED**, wrapper exit 1 / engine exit 0, 정상 종료 마커 있음 |
| 새/이전 언어 키 | 90 키 6개 번역, 생산 `.gd`의 80/120 키 0건, locale diff **+6/-6** |

원문: [rs3_validation.txt](rs3_validation.txt), [rs3_reverse.txt](rs3_reverse.txt).
기존 실행 중 에디터는 유지했다. Godot 래퍼는 `-AllowDuringPlay`, BelowNormal 검증,
PID/시간별 고유 로그 및 우선순위 복원을 사용했다. headless import는 수행하지 않았다.

전체 load의 `Missing runtime perk icon`은 **0건**이다. 생산 v2 아이콘 로드도 씰 레그 16에서
각각 256×256임을 확인했다. 전체 load 실패는 범위 밖 로딩 UI·라투디·Tower/메뉴 에셋의
LFS 포인터와 누락된 `.ctex` 및 그에 따른 preload/종속 컴파일 오류다.
예를 들어 `hwangyeok_ink_body_l1_v1.png`, `confirm_dialog_panel_imagegen_v1.png`는 기준선과
동일한 LFS 포인터이며 지정 캐시가 없다. [환경 증거](rs3_environment.txt)에 raw 로그 해시,
오류 분류, 모든 SCRIPT ERROR 블록을 기록했다. 전체 프로젝트 GREEN이나 nightly 완료를
주장하지 않는다. 원본 기준선 전체 load 재실행과 독점 실플레이 성능 측정은 하지 않았다.

## 역변경 증거

기대값을 고정하고 실제 생산 상수/판정 맵만 각각 변경했다. 모든 변경은 `finally`에서 복원했다.

1. 속도 `25.35→19.5`: **500 checks / 17 failures**, wrapper exit 1.
   - `ERROR: leg6 vx actual=14.9379 expected=19.4200`
   - `ERROR: leg7 first reflection actual=-14.9379 expected=-19.4200`
   - `ERROR: leg7 second unlimited reflection actual=-14.9379 expected=19.4200`
2. 비용 `90→120`: **500 checks / 8 failures**, wrapper exit 1.
   - `ERROR: leg1 spawn charges 90 actual=380.0000 expected=410.0000`
3. 쿨타임 `7→10`: **500 checks / 2 failures**, wrapper exit 1.
   - `ERROR: leg10 cooldown actual=10.0000 expected=7.0000`

## 아이콘 v2

내장 image_gen으로 v1 원본을 참조해 붉은 문양을 제작했다. 오브의 원형 청색 테두리와 남색
바탕, 비급의 책 구조·금색 장정·빈 표찰을 유지했다. 최초/후속 image_gen 출력의 배경은
실제 알파가 없는 RGB 체커보드였으므로 그대로 납품하지 않았다. 지시문의 같은 마스크 조건에
맞춰 **RGB는 첫 image_gen 결과**, **알파는 승인 v1 원본**을 사용했다. ffmpeg alphamerge 후
기존 Lanczos 규격으로 축소했다. 새 마스크나 코드로 그린 검기는 사용하지 않았다.

두 1254×1254 RGBA 원본의 알파 바이트는 각각 승인 v1과 동일하다.
256×256 런타임의 네 모서리 알파는 모두 0이며, 알파 분포/범위/해시는
[rs3_alpha.json](rs3_alpha.json)에 있다. 생성 프롬프트·원본 파일·후처리 명령은
[후보 README](../../art_candidates/viper_ricochet_slash/README.md)에 기록했다.

생산 v1 파일은 제거했다. 과거 승인 원본은 `docs/art_candidates/`에 출처로 보존하고,
v2 manifest의 참조는 원본의 불변 LFS SHA-256으로 기록했다.
`godot/`의 `.gd`·`.ps1`·`.json`에 대한 `rg 'viper_ricochet_slash_.*_v1'`은 **0건**이다.
`rg '기력 (80|120) 소모' godot --glob '*.gd'`도 **0건**이다.
[실제 명령/결과와 캡처 해시](rs3_scope.txt).

[v1/v2 32·96px 비교 캡처](rs3_icons_32_96px.png)는 양쪽 모두 실제 `draw_icon()`으로 그린다.
기준 쪽의 텍스처 캐시만 보존한 이전 PNG로 바꿨고, v2 쪽은 실제 등록 경로에서 읽었다.
작은 오브의 붉은 지그재그와 비급 표지 문양, 큰 아이콘의 테두리·빈 표찰·투명 외곽을
직접 검사했다. 이 비교 QA는 전체 실플레이 승인이나 관제탑의 최종 아트 승인을 대신하지 않는다.

## 재현

격리 트리 `godot/`에서:

```powershell
./tools/run_smoke_tests.ps1 -Tests @('res://tests/viper_ricochet_slash_smoke.gd','res://tests/wall_leap_slash_facing_smoke.gd','res://tests/perk_fusion_character_skill_edge_smoke.gd','res://tests/runtime_perk_debug_picker_tabs_smoke.gd')
./tools/run_warning_scan.ps1 -Paths @('res://scripts/characters/viper_skill_ricochet_slash_runtime.gd','res://scripts/characters/viper_skill_config.gd','res://scripts/core/language_settings_data.gd','res://scripts/hud/smasher_skill_orb_tooltip_renderer.gd','res://scripts/hud/runtime_perk_icon_renderer.gd','res://scripts/resources/battle_skill_icon_paths.gd','res://tests/viper_ricochet_slash_smoke.gd','res://tools/ricochet_slash_editor_import/plugin.gd','res://tools/ricochet_slash_icon_qa.gd')
./tools/run_ricochet_slash_windowed_qa.ps1 -IconsOnly
./tools/run_headless_load_check.ps1
```

최종 범위와 LFS 포인터 검사는 [rs3_staging.txt](rs3_staging.txt)에 기록한다.
