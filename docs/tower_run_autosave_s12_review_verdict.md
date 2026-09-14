# S12 검수 판정 — 지도 경계 재개가 런 중 장착한 초식을 잃는다

2026-09-14 · 후보 `aa54131ccdcfa018e04e11eac06fbc37d78ba3fa`
(`codex/autosave-s12-equipped-chosik-20260914`, 기준 `6e0e9be34`) · **합격, 착지**

## 판정 8축

| 축 | 결과 |
|---|---|
| 1 경로 집합 | 92경로 = 보고서 §9 접촉 경로 14 + 증거 폴더 78. 보고서 밖 경로 없음 |
| 2 제외 대상 부재 | `tower_combat_owner_checkpoint.gd`·`runtime_perk_state.gd`·`run_state`·S1 store/codec·`stable_boundary` 목록 무변 |
| 3 형제 등록 계수 | CI yml 535 = pre-push 535(HEAD 534/534 에 +1 록스텝) |
| 4 블롭 대조 | 프로덕션 `.gd` 3·CI 2·`.gitattributes`·신규 테스트/도구 5 = 후보 블롭 그대로. ledger/architecture 만 3-way(HEAD 사이 변경, 충돌 없음) |
| 5 착지 HEAD 에서 씰 전제 | 착지 HEAD `31605b5c8` 은 기준에서 3커밋 앞(보상 카드·검기파·근두운) — 저장 경로 무접촉. 본 트리에서 S12 씰 off/on·경고·로드·S8/S4/S5 형제 씰 재실행(아래) |
| 6 생산 진입점 관통 | writer: `begin_vertical_slice` → `advance_to_node_modal` → 실 unlock owner `apply_choice_from_runtime_state` → `export_persistable_snapshot`(=`export_snapshot`) → 실 S1 Store. reader: 새 PID → `prepare_resume_snapshot` → 정보창 슬롯 source → 실 `DaljiVisionChosikState.update` activated |
| 7 내 배치가 형제 씰을 깨는가 | S8 flow owner 씰 범위(`flow_runtime`·`flow_owner`·`map_overlay_runtime`) 무접촉. `flow_snapshot_progress` 는 static 호출만 추가 |
| 8 의존 폐포 | 신규 4파일이 참조하는 `res://` 24건 중 HEAD 부재 = 후보 자신의 신규 2파일뿐 |

## 코드 판정

- **S5 슬라이스 재사용**: `Owners.schema(1, character)` 에서 `*_skill_config` + `commando_weapon_controller` 행만 투영. 필드 명세 복제 없음. 슬라이스 필드 = 각 config 의 `get_save_snapshot` 필드와 일치하므로 롤백 보상 범위가 좁아지지 않는다.
- **복원 순서**: 퍽(`_restore_runtime_perk_build_state`) → 아이템 → 장착 설치(마지막). `unlock_and_equip_skill` 재호출 없음(씰 `unlock_calls=0`, 역레그 `replay` RED).
- **타락승 우선순위**: `restore_state`(제안·이력, 206행)는 그대로, 건너뛰는 것은 `restore_runtime`(오래된 퍽·스킬 이미지)뿐. "이력 있음 + 퍽 스냅샷 없음" 거절은 `build_unlock_save_snapshot` 이 항상 비어 있지 않은 사전을 돌려주므로 정상 저장에서 헛발 나지 않는다.
- **export 마다 퍽 스냅샷 갱신**: 장착 목록에 든 초식의 레벨이 옛 퍽 이미지에 없는 엇갈림을 막는 필수 조치. `export_snapshot` 은 지도 경계 전용(전투 체크포인트는 S5 봉투).
- **`_build_state` 조기 대입**: `_reset_runtime_state` 는 원래 `_build_state` 를 비우지 않고 거절점은 이전에도 대입 뒤에 여럿 — 신규 회귀 아님.
- **롤백**: KEY 있으면 전체 슬라이스를 먼저 캡처하고 다른 보상 동기화 뒤 마지막에 되돌림. commando 의 레거시 `sync_commando_weapon_controller` unlock 재생 우회.

## 남기는 관찰(착지 차단 아님)

1. `_compatible` 은 초식 id 를 카탈로그와 대조하지 않는다(비어 있지 않은 고유 문자열만). S5 체크포인트 복원과 같은 계약이며, 카탈로그에서 초식이 사라지는 버전 이행 때 `apply_save_snapshot` 의 드롭 로직이 필요해진다 — 후속 항목.
2. 실창 래퍼 RED: 캡처 뒤 정상 종료 요청에서 `tower_guardian_spring_presentation_state.gd:91` `_notification` → `clear_all` → 전투 teardown 오류 4건 + native exit `0xC0000374`. 키 제거 역레그에서도 재현 = S12 무관 공통 종료 결함. **통보 대상**(guardian spring 소유자).
3. S3 fanout: 후보 41 vs 본 트리 40, 추가 1건은 live-save sentinel(실행 중 다른 게임이 저장). 공통 40 = fb25 B `14a8a3542` 선재 RED(기존 통보).
4. 착지 중 발견한 본 트리 워킹 사본 상태(다른 세션):
   - `.github/workflows/godot-ci.yml`·`godot/tools/run_pre_push_checks.ps1` 워킹이 HEAD 보다 5줄 뒤처짐(S9 3건·`d62eb8eb6`·`3d99013a4` 등록 소실, 추가 줄 0, mtime 16:10:04 = NR-FX-2 착지 접기). 보존할 WIP 가 없어 새 블롭으로 맞췄다.
   - `docs/godot_port_architecture.md` 워킹은 CRLF 이고 꼬리에 S11 문단 파편이 붙어 있으며 HEAD 대비 삭제 141줄. ledger 도 CRLF·삭제 147줄. S12 섹션만 덧붙이고 나머지는 손대지 않았다 — 그 세션이 커밋 전에 대조해야 한다.

## 본 트리 재검증

본 판정문 커밋 메시지와 자동저장 메모리에 결과를 기록한다(S12 off/on 씰, 경고 스캔 6파일, 헤드리스 로드, S8/S4/S5 형제 씰).
