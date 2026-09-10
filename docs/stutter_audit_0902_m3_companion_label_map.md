# M3 companion 라벨과 생산 호출 대응

측정 소스 v2에서 읽은 대응표다. 최적화는 포함하지 않는다.
라벨 수치는 각 유효 레그의 `companion_labels` 및 외부 CSV가 정본이다.
사용자 종료 지시에 따른 팔 집계·최종 판정·최적화 후보는
[최종 보고서](stutter_audit_0902_m3_final_report.md)에 기록했다. 추가 계측은 실행하지 않는다.

주 생산 파일은 `godot/scripts/lingpet/lingpet_egg_runtime.gd`다.
`physics.callback.lingpet.update`와 `physics.frame_flow.lingpet`은 아래 세부 라벨을
포함하는 부모다. 이들을 서로 더하거나 부모에 자식을 다시 더하지 않는다.

| 라벨 접미사 (`physics.lingpet.`) | 실제 호출/작업 | 소스 위치 |
|---|---|---|
| advance | 알/지속 스킬 쿨다운 및 소환 시 애니메이터·클릭 반응·피드백 시간 진행 | update 전반 |
| prewarm_step | 클릭 반응 시각물의 제한된 prewarm_step 및 미적용 로드아웃 캐시 확인 | 523 부근 |
| duration | `_advance_duration_pool` | 546 부근 |
| vfx_states | starlight passive 조회·advance, ring_dash/ghost_blink VFX advance | 551 부근 |
| companion_motion | guard_hit_tags capture 및 `_update_companion_motion` → motion coordinator | 558, 3285 |
| strike_arm | guard tags 병합·가시 동기화·`maybe_arm_from_sources` 예비 타격 판정 | 565 부근 |
| ball_hit | companion 공 접촉 판정과 incubation; 하위 `ball_hit.companion`을 포함 | 597 부근 |
| afterglow | passive 조회 후 afterglow 상태 advance | 627 부근 |
| skill_effects | `_update_companion_skill_effects` → skill runtime | 632, 3658 |
| draw_anim | `_advance_companion_draw_anim` | 638, 3729 |
| owner_sync | `_sync_owner` | 641, 3080 |

`owner_sync`는 프로필 동기화, active/second skill surface 조회, runtime profile surface
구성, effect text resolve, owner snapshot 동기화, 외형·잔여 지속률·품질/별점의 gated setter,
snapshot cache 무효화를 포함한다. 기존 계측은 이 호출 전체를 재며, 그 내부 한 함수가
해당 라벨 비용을 전부 쓴다고 단정할 근거는 없다. HUD 소비용 상태 게시가 포함되지만
HUD 그리기 시간 자체와는 다르다. `08b.lingpet`는 그리기 쪽 별도 라벨이다.

접촉 시에만 생기는 `contact.*` 라벨은 일부 창에 없다. CSV의 `missing_windows`와
`window_n`을 같이 보고하며, 존재하는 창 평균을 전체 전투 창 평균으로 부르지 않는다.
실측이 없는 내부 호출에 0ms 또는 추정 시간을 배정하지 않는다.

유효 G1에서 부모 update=1.250230ms, owner_sync=0.481368ms,
companion_motion=0.213070ms였다. GI1은 각각 1.369929ms, 0.524745ms,
0.241110ms였다. 두 레그의 관측을 최적화 대상 후보로 제시하며 확정 상수로 쓰지 않는다.
한 호출 1ms라는 결론이 아니라 여러 상시 작업의 합이라는 관측으로 보존한다.
