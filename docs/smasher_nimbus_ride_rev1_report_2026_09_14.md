# 근두운비행 NR-1 rev1 후보

R1–R3 수정과 R4 게이트를 완료한 `review_pending` 후보다. 착지·통합·푸시는 관제탑 소관이며 본 트리는 편집하지 않았다. 새 SHA는 이 보고서를 포함한 커밋의 완료 응답에 기록한다.

## 기준과 재스냅샷

- 지시문: `7af2aa238c83c2fcbc86439a7af8df4aa03847de`의 NR-1 rev1.
- 이어서 작업한 후보: `2d6c429f726040c82229e3a2235bec4031926c95`.
- 격리 브랜치: `codex/smasher-nimbus-ride-20260914`.
- 트리: `C:/codex_gate_trees/mi_e_bf763d0_20260910`. 이전에 확보한 기존 게이트 트리를 그대로 사용했다. 새 완전시딩 트리는 만들지 않았다.
- rev1 시작 본 트리 HEAD `7af2aa238` → 스테이징 전 최신 `288a19ae4448493f37df943e6d33875ca82581b3`(2026-09-14 07:36 KST 재스냅샷). 본 트리의 다른 세션 변경과 staged index를 보존했다. 후보 HEAD는 `2d6c429f7` 그대로이며 새로운 본 트리 커밋을 섞지 않았다.
- 원래 기준 `5f2543583` 이후 작업 이력과 첫 후보 씰 15개/반증 7개/실창 6장은 [원래 보고서](smasher_nimbus_ride_implementation_report_2026_09_14.md)에 남아 있다. 동작이 달라진 부분은 이 rev1 기록이 우선한다.

## 변경 표면

| 파일 | 변경 |
| --- | --- |
| `smasher_nimbus_ride_state.gd` | 영구 소모 플래그를 `_trail_regen_at_msec`로 교체. 반사 뒤 1000ms 후 같은 FLY에서 잔상 재생성. 외부 락은 `_begin_land(true)`와 24px/frame LAND, 정상 착지는 10px/frame 유지. 바닥에서 6초 쿨/300ms 재이륙 대기. |
| `smasher_player_controller.gd` | wheel input의 공중 차단만 제거. LAUNCH 락과 활성 wheel의 이륙 거부 유지. Nimbus → Wheel 이동 설정 합성 순서 유지. AI pill 락의 낙하에도 delta 기반 fps_scale 전달. |
| `smasher_skill_config.gd`, `language_settings_data.gd` | 6 로케일의 근두운 설명 및 비급 detail에 기존 plasma/warp_gate 이름을 그대로 사용. 7 로케일 실제 조회의 부분 문자열 씰. |
| `battle_resources.gd`, `runtime_perk_icon_renderer.gd`, `smasher_skill_orb_symbol_renderer.gd` | 승인 전 Nimbus 로드 생략 분기 제거. 승인 PNG가 battle orb / runtime mini / unlock 경로에 도달. |
| `smasher_nimbus_ride_skill_orb.png`, `.import` | 승인 v1의 512×512 정규화본, 에디터 재임포트 메타데이터. 소스는 Git LFS 대상. 원본 후보 보존. |
| `smasher_power_smash_runtime_state.gd`, `smasher_power_smash_lifecycle_state.gd` | 실창에서 드러난 기존 천선무 컷인 연결 누락 보완. 본 트리의 동일 수정 19줄을 읽어 격리 후보에 적용. cinematic 종료는 포물선을 시작하지 않고 일반 강타는 시작한다. |
| `smasher_nimbus_ride_smoke.gd` | 기존 NR-1~15 유지 및 NR-10/11 확장. NR-16 이름, NR-17 공중 천선무·실제 반사·컷인, NR-18 빠른 낙하, NR-19 승인 PNG 표면 검사. |
| `smasher_nimbus_ride_windowed_qa.gd`, windowed 래퍼 | `--nimbus-rev1` / `-Rev1` 추가. 기존 6장 경로를 보존하고 07/08만 추가 생성. 실제 renderer의 32px orb/mini 및 64px unlock도 07에서 확인. |
| 소유권 문서·후보 README·QA 증거 | 최종 계약, 승인/정규화 레시피, 수치/반증/검증 기록. Nimbus owner/cloud owner/smoke/QA의 에디터 생성 UID 4개 포함. |

## 계약과 실측

- 이름: EN **Cold Spirit Orb / Heaven-Earth Exchange Gate**, ZH **寒灵弹 / 乾坤换门**, JA **寒霊弾 / 乾坤換門**, ES **Orbe de espíritu gélido / Puerta de Intercambio Cielo-Tierra**, PT **Orbe do espírito gélido / Portal de Troca Céu-Terra**, RU **Сфера холодного духа / Врата обмена Неба и Земли**. 한국어 포함 7개 로케일에서 설명과 비급 detail이 모두 해당 이름을 포함한다.
- 잔상: 반사 후 600ms 동안 60px 이동해도 0개. 1000ms 이후 다시 60px 이동하면 3개. 공유 환문잔영 기본값 `2000ms / 12 / 0.92` 불변, Nimbus `600ms / 4 / 0.6` 유지.
- 공중 천선무: FLY offset 200에서 A→W→D → offset 204, 패들 y 496, wheel 활성. 실제 공 접촉은 `smasher_wheel_hit=true`, 반격 공 y 466이며 기존 패들/공 간격을 유지한다.
- 스턴: FLY 350 → 다음 프레임 LAND/y 374 → 매 프레임 최대 24 증가 → 15프레임째 IDLE/y 700/쿨 6초. 재이륙 100ms 차단, 301ms 이후 허용. 라운드 리셋·미장착·ball inactive는 즉시 y 700, 쿨 미등록. 서브 대기 이륙 차단 유지.
- 승인 오브: [원본/정규화 기록](art_candidates/smasher_nimbus_ride/README.md). PNG SHA-256 `342a03e6ca13f648e03dd8238f67b50548b8a7e1feb7447bd84445c633565cfa`. `.import` UID `uid://v0aavxnmcyc0`, 512×512 CompressedTexture2D 로드, 세 소비 표면이 같은 텍스처, 모서리 alpha 0.

## 게이트와 RED

지정 집중 스모크 4개와 추가 power-smash cutin 스모크를 함께 실행해 **PASS=5 FAIL=0**, 래퍼 exit 0. 접촉 GDScript 11개 `warning scan -Paths` 경고 0, headless load graceful shutdown exit 0, 실창 Vulkan 래퍼 exit 0/2 captures. 정확히 26개 경로만 스테이징한 `git diff --cached --check`도 exit 0으로 통과했다.

CI/pre-push는 이미 등록된 `smasher_nimbus_ride_smoke.gd`를 확장한 것이므로 목록 변경 없이 528/528, 양방향 차집합 0을 재검증했다. 전체 nightly 완료를 의미하지 않는다. `smasher_wheel_rebound_smoke.gd`는 본 트리의 미추적 원본을 SHA-256 `93e61db00da2e707a7103b4a22bd21e3633ff54947bcfa8e60102083f0b04901` 그대로 D:/tmp에 복사해 원래 파일명으로 실행했다. 원본 수정 및 커밋은 하지 않았다. 기존 미추적 테스트 3종과 loading budget도 변경하지 않았다.

네 반증의 실제 RED와 wrapper exit 1 인용은 [rev1 증거](qa/smasher_nimbus_ride_20260914/rev1_evidence.md#의도적-red-4건)에 있다.

| 반증 | 값으로 확인한 RED |
| --- | --- |
| EN Dimension Gate 되돌림 | `description_contains=false` |
| 재생성 시각 무한대 | `elapsed=1528 moved=60 samples=0` |
| 공중 wheel 게이트 복원 | `wheel_active=false smasher_wheel_hit=false` |
| 외부 락 force_land 복원 | `next_frame phase=0 y=700.0 cooldown=0.0` |

추가 캡처: [공중 천선무 및 오브](qa/smasher_nimbus_ride_20260914/07_airborne_wheel.png), [공중 스턴 낙하](qa/smasher_nimbus_ride_20260914/08_airborne_stun_fall.png). 둘 다 760×750, content_scale DISABLED, main.tscn의 실제 렌더 경로다.

## 관제탑 가정과 남은 범위

§0 가정 네 가지는 최소 기력 80/별도 비용 없음, 반사 1회 후 전체 소멸·일반 반사 기력 +50, 착지 쿨 6초, 정해진 다국어 이름으로 유지한다. **잔상 전체 소멸 뒤 같은 비행에서 1초 후 재생성**은 rev1의 새 확정 결정으로 추가되었다. 가정을 임의로 달리 구현한 항목은 없다.

온라인은 첫 후보와 같이 phase/offset/launch_t 로컬 snapshot만 있으며, 기존 mirrored MVP의 온라인 스킬 입력·battle snapshot 연결은 추가하지 않았다. 관제탑이 맡은 최초 loading budget/미추적 테스트 착지 정리는 손대지 않았다. Windowed 종료의 기존 RefCounted/ObjectDB 경고는 별건으로 남으며, 최초 컷인 연결 오류와 환경 캐시 오류의 해결 및 최종 GREEN은 [증거의 분류](qa/smasher_nimbus_ride_20260914/rev1_evidence.md#기준선--환경-분류)에 구분했다.
