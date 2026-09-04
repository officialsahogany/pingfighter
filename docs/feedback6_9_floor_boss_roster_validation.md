# FB6-9 층별 보스 로스터 검증 기록

기준 HEAD: `00168d495797fb9d4bf8d296c15c46cc0aea0b2d`  
브랜치: `codex/fb6-9-floor-boss-roster-20260905`  
워크트리: `D:/codex_tmp/bosspong_fb6_9_floor_boss_roster_00168d495`

## 구현과 초기 채움

`tower_ascent_boss_registry.gd::FLOOR_BOSS_SLOTS`가 일반 층 배치의 정본이다.
1~3층은 각각 3/3, 4~8층은 각각 1/3이다. 4~8층의 빈 열 10개는 `null`이며,
기존 shell 슬롯 10개와 대응 `TEMP_BOSS_STANDIN_BY_SLOT` 항목을 제거했다.
S2의 지굴왕·거미각시, S3의 포웅귀·옥토선자는 공유하던 스테이지 대표
`boss_id` 대신 자신의 ID를 사용한다. 실제 stage/variant와 AI는 유지한다.

9~12층 엔딩·4천왕 메타데이터는 `SPECIAL_FLOOR_ENCOUNTER_SLOTS`에 보존한다.
일반 로스터의 3슬롯 제한에 11층 4연전을 섞지 않으며, 기존 slot 조회 API와
저장 ID는 유지한다. 신규 보스나 아트는 제작하지 않았다.

선택 권위는 `select_floor_gatekeeper_slot(floor_number, map_seed)`다.
기존 지도 RNG의 `map_seed ^ 0x4D4150 ^ (floor * 0x45D9F3B)`로 채워진
슬롯을 섞고 첫 슬롯을 고른다. `_assign_boss_slot`이 선택 ID·전투 키·이름·
실제 route를 그래프에 함께 저장한다. 지도 아이콘과 전투 도달 경로는 동일
노드의 route를 소비한다.

저장 오너 `tower_ascent_flow_snapshot_progress.gd`는 v19 전체 그래프도
수용한다. 진행과 정상 보스 선택을 보존하고, 공유 ID와 삭제된 shell 관문만
수리한다. 재저장은 v20이고 반복 복원은 보스를 재추첨하지 않는다.

## 실행 증거

- 로스터 96시드: `valid=true issues=[]`, 1~3층 각 3종 모두 선택됨.
  시드 1의 관문은 포도대장 → 지굴왕 → 포웅귀 → 퐁크 → 홍련 → 테트리서 →
  아카무 리고 → 미노타우로스이며 `map_equals_battle=true`.
- 중복 ID 역방향: `FB6_9_INJECT_DUPLICATE_BOSS_ID=1`로 같은 스모크를 실행.
  `duplicate_floor_boss_id=4:ponk`, 자식 종료 코드 1,
  `Smoke summary: PASS=0 FAIL=1 TOTAL=1`을 확인했다.
- 저장 복구: `[TowerFloorBossRoster] v19_restore gates=8 repeated_restore=stable`.
  정상 전체 그래프의 바이트 동일 왕복, 재도전 시 불변, 구버전/잘못된 저장
  거부 검사도 함께 실행했다.
- 지도 구조 128시드: 결정성 128/128, 111종 토폴로지,
  `tower_ascent_map_topology_smoke: ok`.
- 12층 밀도 256시드: `failures=0`, 재생성 시도는 전부 0.
- 추가 보스 256시드: 2·3층은 각 3명, 4~8층은 각 1명.
  `generation_failures=0`, `spawned=1024`, 우회 및 강제 경로 반증 2개 실행.
- 1층 확장 128시드: 잘못된 선택 행 0, 동일 행 중복 반증은 `RED_REJECTED`.
- 일반/오디션 계약: clear=9/7, 11층 잠금/4연전 메타데이터 유지.

관련 검증 중 현재 생성 규칙과 어긋난 기존 기대값도 정리했다. 물음표 노드가
모닥불/태극노인을 가리는 v19 규칙과 3~4레인 폭을 그대로 검사하도록 고쳤다.
로스터 충원 시 테스트의 실보스 총수를 별도로 수정할 필요가 없도록 현재
최소 14종 보존과 최대 24슬롯 범위로 검사한다.

도달 검사에서는 기능 10개가 통과해도 FakeRegistry와 flow의 잔류 참조 때문에
종료 시 51개 RID/134개 리소스 누수로 래퍼가 실패했다. 검증 후 테스트
fixture를 reset하고 상호 참조를 해제하도록 정리했다.

실제 래퍼 종료 기록은 다음과 같다.

| 실행 묶음 | 마지막 terminal / 종료 |
|---|---|
| 로스터·라우팅·아이콘·저장·토폴로지·12층 | `PASS=6 FAIL=0 TOTAL=6`, 종료 0 |
| 로스터·도달·층 계약·1층 ID·추가 보스·1층 확장 (정리 전) | `PASS=5 FAIL=1 TOTAL=6`, 위 fixture 누수로 실패 |
| 도달·아이콘 (fixture 정리 후) | `PASS=2 FAIL=0 TOTAL=2`, 종료 0, 누수 없음 |
| 최종 로스터·일반/오디션 층 계약·저장 | `PASS=3 FAIL=0 TOTAL=3`, 종료 0 |
| 최종 헤드리스 로드 | `graceful headless shutdown complete` → `Godot headless load check passed.`, 종료 0 |

변경 GDScript는 14개이며 focused warning scan과 이후 수정 파일 재검사로
`Godot warning scan passed with no GDScript warnings.`를 확인했다.
`git diff --check`도 통과했다. 런 스냅샷/아트 캐시와 캡처는 작업용 사본에서만
검사했으며 사용자 에디터/게임 프로세스를 종료하지 않았다.

## 실제 화면

`./tools/run_tower_ascent_map_overlay_visual_qa.ps1 -FloorRoster`로 실제
windowed Vulkan/RTX 5070, 2020×1246 화면을 캡처했다.
`captures=12`, `tower_ascent_map_overlay_visual_qa: ok`,
`Tower-ascent map-overlay Vulkan visual QA passed.`, 종료 코드 0을 확인했다.

- [1~8층 관문 확대 모음](../godot/.godot/codex_captures/tower_map_overlay/map_overlay_floor_gate_roster.png)
  (윗줄 1~4층, 아랫줄 5~8층)
- [5층 지도 원본](../godot/.godot/codex_captures/tower_map_overlay/map_overlay_gate_floor_05.png)
- [전체 지도 원본](../godot/.godot/codex_captures/tower_map_overlay/map_overlay_human_realm.png)

확대 모음 SHA-256:
`02FE6903D17D9E70CE6D6B6DF65D66D63D5D2A2A4CB4AC6F98923A6CDD370DF4`.
실제 이미지를 열어 8종 관문을 확인했다. 정상 아이콘에는 이름 문자열을 숨기는
기존 표시 계약을 유지하며, 노드 이름/누락 폴백과 전투 이름의 일치는 스모크로
검사한다. 캡처는 QA가 8층까지 공개한 지도이며 전체 게임 수동 플레이 인증은 아니다.
이미지는 `.godot` 아래 로컬 증거이고 Git에 추가하지 않는다.

## 후속 배치

[보스 추가 절차](tower_floor_boss_roster_addition_guide.md)를 따른다.
완성된 보스의 등록·전투·아이콘이 준비되면 대상 층의 `null` 한 곳을 채운다.
CI와 pre-push에 로스터/저장 복구 스모크를 함께 등록했다.
전체 목록은 381/381로 일치하며 차이는 0이다. focused 전체 381종 및 nightly
전체 실행을 주장하지 않는다. 본 트리 편집·통합·커밋·푸시는 하지 않았다.
