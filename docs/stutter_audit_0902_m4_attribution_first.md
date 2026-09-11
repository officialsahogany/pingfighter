# M4 첫 산출물: 수정 전 라벨 귀속

2026-09-10. 기준은 M3 `03d23dc9d5c1e8c77f8b8ec7539ffe2d73af6d28` +
미커밋 계측 후보. 아래 수치는 M3 최종 보고서의 G1/GI1 유효 창별 평균을
재분해한 **선행 측정 증거**다. M4가 새로 실행한 수용 측정이 아니다.
원본: `E:/codex_tmp/bosspong_m3_loadout_03d23dc9d/docs/stutter_audit_0902_m3_final_report.md`.
M3 전체 20회 시도와 유효 5레그는 원본 증거 루트에 그대로 보존한다.

| update의 직접 자식 라벨 | G1 ms | GI1 ms |
|---|---:|---:|
| owner_sync | 0.481368 | 0.524745 |
| companion_motion | 0.213070 | 0.241110 |
| ball_hit | 0.114795 | 0.129994 |
| skill_effects | 0.087200 | 0.086303 |
| strike_arm | 0.072495 | 0.077800 |
| vfx_states | 0.062322 | 0.068994 |
| afterglow | 0.053660 | 0.057284 |
| duration | 0.051013 | 0.057929 |
| draw_anim | 0.046260 | 0.049939 |
| advance | 0.020295 | 0.023110 |
| prewarm_step | 0.007077 | 0.007742 |
| update 전체 | 1.250230 | 1.369929 |

핸드오프의 약 0.56ms는 update에서 owner_sync와 motion을 뺀 값이다.
요약에서 생략된 위 9개 라벨이 대부분을 설명한다. 부모/손자 라벨을 중복 합산하지 않는다.
G1 잔여 0.555792ms = 9개 라벨 0.515117ms + 경계 잔여 0.040675ms.
GI1 잔여 0.604074ms = 9개 라벨 0.559095ms + 경계 잔여 0.044979ms.
update 시작의 snapshot invalidation, pending owner flush, stage transient 검사와
계측 경계 오버헤드는 아직 직접 자식 라벨 밖이다. 이를 별도로 계측한다.

## 기존 두 함정의 현재 상태 (수정 전 소스 확인)

- GRT-028: stage1 공유 래퍼는 `current_stage != 1` 선행 return이 있다.
  `LingpetRailCard.build_entries`는 생산 `get_rail_card_surface`를 우선 사용한다.
  `get_snapshot`은 해당 API가 없거나 빈 표면인 경우의 호환 fallback이다.
  따라서 등재된 '비소유 stage의 폐기 snapshot + 호출마다 전체 snapshot' 경로가
  현재 생산 GI에서 실행된다고 볼 근거는 없다. 실제 call-count 씰로 확인한다.
- GRT-032: `is_lingpet_skill`은 `has_active_skill_entry`를 호출하고, 이는 정적
  `_active_skill_id_index.has()`를 사용한다. 전체 14마리 scan/duplicate 경로는
  현 멤버십 검사에서 제거되어 있다. copy-on-hit API는 별도로 남아 있다.
- 두 항목은 HUD draw 경로다. M3 +1.19ms는 `physics.flow_update` 증가이므로
  draw 비용을 그 내부 비용에 합산할 수 없다. 구형 낭비 경로의 직접 기여는
  실행 부재가 검증되면 0이며, 현재 살아 있는 다른 카탈로그 호출 비용은 별도 계측한다.

## 고정 수용 계약

실제 수용 창은 관제탑이 지정한다. 현재 실행은 진단 프로파일/동작 검증이다.
2026-09-11 사용자 변경으로 수용은 [세 쌍 교대 계약](stutter_audit_0902_m4_paired_acceptance_contract.md)을 따른다.
M1 D + M3 GI, 동일 트리에서 P1 BEFORE→AFTER, P2 AFTER→BEFORE, P3 BEFORE→AFTER다.
세 차이(BEFORE−AFTER)가 모두 양수이고 평균이 차이의 표본 표준편차보다 클 때 수용한다.
기존 조건별 평균 비교와 0.424481379ms 단일 비교 예외는 대체됐다. 관측 편차의 원본은 보존한다.
모든 레그·무효 사유·이상치를 보존한다. 32MiB/s, 레그별 30초 안정, 120초, 메타 제외,
더블링 정의와 유효 창 기준은 그대로다. 커밋·착지는 관제탑 소관이다.
