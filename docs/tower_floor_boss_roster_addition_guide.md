# 층별 보스 로스터 추가 절차

## 범위와 정본

현재 플레이 가능한 1~8층의 배치 정본은
`godot/scripts/tower_ascent/tower_ascent_boss_registry.gd`의
`FLOOR_BOSS_SLOTS`다. 각 층은 정확히 세 위치를 유지하며, 아직 실보스가 없는
위치는 `null`로 둔다. 기존 보스를 복제한 shell/stand-in으로 빈자리를 채우지
않는다.

9~12층의 가짜 엔딩·신선계·4천왕 연전은 같은 오너의
`SPECIAL_FLOOR_ENCOUNTER_SLOTS`에 보존한 별도 서사 계약이다. 특히 11층
4천왕은 한 노드 안의 4연전이므로 이 문서의 “일반 층 최대 3슬롯” 대상이 아니다.

| 층 | 현재 채움 | 보스 ID | 빈 위치 |
|---:|---:|---|---:|
| 1 | 3/3 | `dalji`, `gaksital`, `podo` | 0 |
| 2 | 3/3 | `cheongringwi`, `molewang`, `arachne` | 0 |
| 3 | 3/3 | `yeonmyo`, `teddy_bear`, `alice` | 0 |
| 4 | 1/3 | `ponk` | 2 |
| 5 | 1/3 | `hongryun` | 2 |
| 6 | 1/3 | `tetriser` | 2 |
| 7 | 1/3 | `akamu_rigo` | 2 |
| 8 | 1/3 | `minotaur` | 2 |

## 실보스 한 명을 배치하는 방법

보스 런타임·아트·아이콘·전투 변형이 이미 완성됐다는 전제에서, 배치 변경은
`FLOOR_BOSS_SLOTS`의 대상 층 `null` 한 곳을 다음 사전으로 교체한다.

```gdscript
{
	"slot_id": "floor_04_new_boss",
	"display_name": "새 보스",
	"status": STATUS_PORTED,
	"stage": 4,
	"boss_id": "new_boss",
	"variant": "new_boss",
}
```

- `slot_id`: 세이브와 노드가 보관하는 안정 ID다. 기존 ID를 개명하거나 재사용하지
  않는다.
- `boss_id`: 보스 자신의 고유 ID다. 같은 층의 다른 보스 ID와 같을 수 없다.
- `stage`: 실제 전투 씬/배경의 기존 스테이지 번호다.
- `variant`: 전투 진입 시 `StageBossVariantCatalog`가 해석하는 완성된 변형 ID다.
  현재 4~8 스테이지는 단일 보스 전투이므로 새 변형 제작 트랙에서 선택·전투
  런타임을 먼저 완성해야 한다. 배치 표 변경만으로 새 전투가 만들어지지는 않는다.
- `display_name`: 지도 관문 노드가 보관할 한국어 이름이다.
- `status`: 실제 전투가 준비된 보스만 `STATUS_PORTED`로 넣는다.

1~8층 배치에는 `TowerAscentTuning.TEMP_BOSS_STANDIN_BY_SLOT` 항목을 추가하지
않는다. 그 표는 아직 남아 있는 9~12층 레거시 서사 플레이스홀더 전용이다.
지도 아이콘 `res://assets/sprites/tower/map_icons/boss_<시각 ID>_imagegen_v1.png`와
전투 변형 등록이 없다면 로스터부터 채우지 말고 해당 제작 트랙을 먼저 끝낸다.

## 선택·고정 계약

`select_floor_gatekeeper_slot(floor_number, map_seed)`가 채워진 슬롯만 모아 층별
salt가 적용된 권위 지도 RNG로 한 명을 고른다. 같은 `map_seed`와 층은 항상 같은
슬롯을 반환한다. `_assign_boss_slot`이 선택 결과의 `boss_slot_id`,
`boss_encounter_key`, `standin`, `label`을 생성 그래프 노드에 함께 기록하고,
런 스냅샷은 그 노드를 그대로 보관한다.

지도는 그 노드의 `standin`에서 아이콘을 해석하고, 실제 전투도 같은 노드의
`resolve_battle_encounter_for_node` 결과를 사용한다. 따라서 지도 관문과 조우가
별도 RNG를 굴리거나 서로 다른 stand-in을 조회해서는 안 된다.

정상 아이콘이 있으면 지도에서 이름 문자열을 숨기는 기존 표시 계약은 유지한다.
노드의 이름과 아이콘 누락 시 표시하는 이름은 선택된 보스의 한국어 이름이다.

v19 전체 그래프 저장은 선택과 진행을 유지한 채 복원한다. 공유 `boss_id`는
실보스 ID로 정규화하고, 삭제된 4~8층 shell 관문은 저장된 시드로 같은 층의
실보스에 복구한다. 정상 슬롯은 재추첨하지 않으며 재저장부터 v20을 기록한다.

## 필수 씰

배치 후 다음을 모두 통과시킨다.

```powershell
./tools/run_smoke_tests.ps1 -Tests @(
  "res://tests/tower_ascent_boss_registry_smoke.gd",
  "res://tests/tower_ascent_snapshot_recovery_smoke.gd",
  "res://tests/tower_boss_routing_smoke.gd",
  "res://tests/tower_map_iconography_contract_smoke.gd",
  "res://tests/tower_optional_extra_boss_distribution_smoke.gd"
)
./tools/run_warning_scan.ps1 -Paths @(
  "scripts/tower_ascent/tower_ascent_boss_registry.gd"
)
./tools/run_headless_load_check.ps1
./tools/run_tower_ascent_map_overlay_visual_qa.ps1 -FloorRoster
```

로스터 씰은 1~8층 각 3위치(채움 1~3개), 채움 슬롯의 레지스트리 해석, 층내 고유
`boss_id`, 권위 시드 재현, 지도 관문 이름·아이콘과 전투 조우 일치까지 검사한다.
반증은 `FB6_9_INJECT_DUPLICATE_BOSS_ID=1`을 설정하고 같은 로스터 스모크를 실행해
`duplicate_floor_boss_id` RED가 나는지 확인한다. 마지막으로 실제 창/Vulkan 지도
캡처에서 추가한 보스가 선택된 시드의 관문 아이콘과 이름을 확인한다.
