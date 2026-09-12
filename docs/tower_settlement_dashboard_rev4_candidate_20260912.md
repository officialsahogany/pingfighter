# 등정 종료 대시보드 rev4 후보

- 기준선: `98a3f8ecf0cf5de78f3b5ba27856bd2f1ec55d59` (`4de7b3f8c` 이후 작업 시작 시 최신 HEAD).
- 브랜치: `codex/tower-settlement-dashboard-rev4-20260912`.
- 격리 트리: `E:/codex_tmp/tower_settlement_dashboard_v2_20260912`. 본 트리 편집·통합·푸시 없음. 착지는 관제탑.

G1 원천은 Spring의 `active_guardian`과 `runtime_snapshot`이다. 정산 개방 직전 이미 캐시된 pet runtime의 저장 스냅샷으로 Spring 투영을 갱신한다. 성급 정본은 `active_guardian.guardian_run_state.hatch_stat_rolls[pet_id].guardian_offer_profile.guardian_star_rating`이며, 오퍼의 성급이 hatch 저장소로 전달되는 경로를 확인했다. 값이 없는 구형 데이터만 미리 소유한 profile과 `compute_from_profile`로 재계산한다.

장착 슬롯 정본은 `runtime_snapshot.lingpet_loadouts[pet_id]`이다. 표시 스냅샷의 `companion_skill_*`·`companion_passive_skill_*` 및 `*_1`이 주어지면 명시적 빈 슬롯까지 존중한다. 저장되는 `lost_build.guardian`은 요청한 6개 필드만 포함한다. 복원 후 현재 언어의 카탈로그 이름과 별 글리프를 재조립한다. 활성 정보가 없으면 마지막 봉인 목록/이력을 읽는다. 현재 Spring은 폐기된 봉인 목록을 비워 내보내므로, 봉인 표시는 과거 데이터 호환 경로이며 봉인 게임 기능은 추가하지 않았다.

G2 초상은 **(a)**: 개방·복원에서 `render_context.icon_renderer`를 약한 참조로 전달한다. 기존 registry 프리웜은 수호령 `cutin_art`도 준비하므로 추가 정산 로드가 필요 없다. draw는 메서드 검사와 캐시 조회만 사용하며 캐시가 없거나 owner가 해제되면 기존 절차 심볼을 표시한다. 태그는 오른쪽 끝 x=710, 소켓 44px, y=150~194이다. 셀 격자와 하위 rect는 한 레이아웃에서 8px 내려간다. rev3의 실측 높이 170px를 유지하여 하단 행은 y=414~584, 푸터는 기존 y=584부터다.

G3 문구 4개를 7개 로케일에 추가했다. 호버는 이름/액티브/패시브 최대 세 줄이며, 터치는 누른 동안만 표시하고 일반 마우스 클릭 확인 동작은 유지한다.

검증 로그: `godot/.godot/dashboard_rev4_evidence/`. 집중 스모크 3/3 (렌더러 4,795 checks), 수정 GDScript 12개 경고 검사, headless 로드와 Vulkan 11장 모두 종료 0. 2번째 액티브 이름을 제거한 역검증은 G1 단언으로 종료 1, 정상 재실행은 종료 0. `git diff --check` 통과. 캐시 미적중 절차 심볼, 약한 참조 해제, 7개 로케일, 전체 런 복원 및 터치/마우스 입력을 함께 검사했다.

캡처: `godot/.godot/codex_captures/tower_ascent_phase_d/rev4_after01/`의 `04_defeat_settlement.png`(有), `07_zero_settlement.png`(無), `11_guardian_hover.png` 및 `06_true_ending_settlement.png`를 직접 확인했다. JSON에 실제 초상 draw 여부·수호령 데이터·PNG 해시를 기록했다. 기존 `smasher_void_phantom_writhe` preset 경고는 별도이며 전체 nightly·성능 측정은 실행하지 않았다.
