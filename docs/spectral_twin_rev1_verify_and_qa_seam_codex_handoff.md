# 지시문 허실쌍투 rev1 — 잔여 검증 3건: 저장 격리 실전 QA seam · 화염 렌더러 실제 draw RNG 씰 · 지정 RED 귀속 (Codex)

발행: 관제탑 2026-09-05. 선행: `docs/spectral_twin_wip_finish_and_ei1_handoff.md` → 보고
`docs/spectral_twin_wip_finish_and_ei1_report.md`(`85ec816c6`, 코드 기준 `ec68300f1`). 원 세션(본 트리 편집 Claude)은
"전체 완결 아님" 으로 인계하고 종료됐다. **이번 배치는 코드 기능 추가가 아니라 검증 마감이다.**
기준 HEAD: 발행 커밋의 부모. 격리 워크트리 신규 `codex/spectral-twin-rev1-verify-20260905`.
**금지**: 본 트리 편집·통합·푸시. 자기 브랜치에 **커밋** 후 보고. 완전 체크아웃 + 형제 트리 임포트 캐시 씨딩.
에디터 열린 본 트리에서 `--import` 금지.

## 관제탑이 정리한 현재 상태 (보고서 대조 완료)

- 착지 확정 6커밋 전부 HEAD 계보: `4840a494c`(허실쌍투 완결 + EI-1 아이콘 시트) · `2b5365249`(무관 HUD 분리) ·
  `f9c105a8d`(아이콘 QA) · `3dce5a75b`(RNG 생명주기) · `6be490cf4`(충격·폭발·표시 계층, **타 WIP 혼입**) ·
  `ec68300f1`(혼입분 커밋 범위에서 제거, 파일은 WIP 로 보존). 씰 `perk_fusion_spectral_twin_throw_smoke` CI 등재.
- 투척 8종 게임플레이 계층 권위 RNG 잔여 0(정/역 표 보고서 §3). 허실쌍투 소유 미커밋 변경은 **없다** — 본 트리
  `active_item_throw_*`·`grenade_explosion_drawer`·`impact_flare_texture_cache` 더티는 폭화탄/폭렬화통 리브랜딩 등
  **타 세션 WIP** 다. 손대지 마라.
- **컷인 WIP 소유자 확정(관제탑 9/5 조사)**: Claude 세션이 아니라 Codex CLI 스레드
  `01a061b0-d8c7-7f41-ad95-bd689f8d56d3`(9/2 19:36 본 트리 시작, "한미량 C02 원화 고정 외곽 + AutoSprite 내부 모션
  상반신 컷인"). 9/4 22:15~9/5 01:59 사이 `skill_cutin_overlay_host.gd`·`skill_cutin_standard_renderer.gd`·
  `battle_skill_cutin_paths.gd`·컷인 시트 manifest(풍운천선무 미량 v2·철뢰격 미카 v3)에 apply_patch 18건.
  → 컷인 WIP 정리는 **이 배치 범위 밖**. 검증만 하고 절대 스테이징하지 마라.
- 지정 RED 2종(`tower_ascent_route_serve_smoke` 티어다운 누수, `lingpet_one_guardian_roster_smoke` 3단언)은 수리R7
  (`codex/repair-r7-baseline-red-uid-20260905`, 진행 중) 소유. 이 배치는 고치지 않는다.

## 지시

### A. 저장 격리 실전 QA seam + 전체 경로 캡처 (보고서 §8 "남은 것" 1번)

차단 사유(보고서 인용): `battle_scene_selection_startup_lifecycle.gd:53-75 apply_selection_state` 가
`reset_plaza_progress_if_new_game(...)` 를 부르고 Node owner 면 `:105-110` 이 `PlazaSaveStore.SAVE_PATH` 에 쓴다.
`battle_scene_update_callbacks.gd:165-189` lingpet update 도 `should_save` 면 canonical `save_runtime` 을 부른다.
사용자 게임이 동시에 실행 중이라 세이브 복사·복원은 충돌한다.

1. **seam 신설(QA 전용, 생산 기본값 불변)**: 선택-스타트업 owner 에 `_default_plaza_save_path()` 오버라이드 지점
   (또는 동등한 주입 API)과 `lingpet_save_store.set_save_path(...)` 를 QA 러너가 함께 주입할 수 있게 한다.
   생산 경로에서는 호출 0, 기본값 == 현행 `SAVE_PATH`. 씰: 주입 없이 기본값 동일 + 주입 시 실제 쓰기 경로가
   `user://qa_isolated/<run_id>/...` 로 바뀜.
   같은 `config/name="pingfighter"` 라 격리 워크트리의 Godot 도 **본 트리와 같은 `user://`** 를 쓴다 — seam 없이는
   실행 자체가 사용자 세이브를 건드린다. 실행 전후 실제 세이브 파일(PlazaSaveStore·lingpet 세이브) SHA-256 을
   찍어 **불변**을 보고에 넣어라.
2. **전체 경로 캡처**(Vulkan, 760x750 플레이필드): `main.tscn` 진입 → 실 `RuntimePerkState.commit_perk_fusion` 으로
   허실쌍투 획득 → 투척 액티브 발동 → 실체 1 + 허상 1 비행 → 충격/폭발 → 아이콘 HUD. 프레임 로그에 스폰·비행·
   충격 구간의 `spectral clone=0` 과 real>0 을 남겨라. 캡처 3장(비행 중·충격 프레임·결과 HUD).
   보고서 §5 의 표적 캡처는 이 경로를 타지 않았으므로 대체가 아니다.

### B. 화염 렌더러 실제 draw RNG 정/역 씰 (보고서 §8 "표시 계층 수정됨")

`active_item_throw_molotov_renderer.gd::_draw_molotov_flame` 의 `_spark_rng`(고정 시드 `MOLOTOV_SPARK_RNG_SEED`).
현행 씰은 소스 계약 3건 + 인스턴스 소유 + 독립 표본만 본다. 실제 호출·도달 증명이 없다.

1. 실제 `CanvasItem`(SubViewport 아래 Node2D, 헤드리스 가능하면 헤드리스) 위에서 허상 화염 컨텍스트로
   `_draw_molotov_flame` 이 **실제로 호출되고 스파크 분기에 도달**함을 단언(스파크 카운터 또는 `_spark_rng` 상태
   전진 폭 > 0).
2. draw 전후 **전역 RNG 상태(`seed`/`state`) 불변 + 클론 권위 RNG 상태 불변** 단언.
3. 역방향: 스파크 난수를 전역 `randf()` 로 되돌리면 전역 상태가 움직여 RED(되돌린 뒤 복구, 로그 첨부).
4. 실체 화염(spectral=false)도 같은 경로에서 real>0 으로 그려짐(공허 통과 방지).
5. 신설/확장 씰은 `perk_fusion_spectral_twin_throw_smoke` 확장 또는 별도 파일 — 별도면 CI/pre-push 동시 등재(락스텝).
   GRT-063/042: draw 안에서 `new`/`randomize`/`load` 0.

### C. 지정 RED 2종 귀속 확인만

R7 착지 전이면 두 씰을 클린 체크아웃(이 워크트리)에서 1회 돌려 "후보 무관, 동일 메시지" 만 표로 남긴다. 수리 금지.

## 게이트
표준 전체(`.gd` 편집마다 경고 스캔 `-Paths`, headless, `git diff --check`, `git diff` 청결). A 의 seam 은 생산 스모크
`battle_scene_selection*`·`plaza_save*`·`lingpet_save*` 형제 GREEN. B 는 `perk_fusion_spectral_twin_throw_smoke` +
`active_item_throw_molotov*` 형제 GREEN. CI/pre-push 등재 변경 시 차집합 0.

## rev2 — A 스폰 오디오 RNG 수리 승인 (관제탑 2026-09-05, 같은 브랜치에 추가 커밋)

rev1 보고(`c70cbcb08 → 30852ad3a`) 수신. A 전체 경로 캡처에서 허상 스폰이 `game_audio.play_throw()` 의 전역
`randf_range(0.98, 1.02)` 로 전역 RNG 3표본을 소비하는 결함이 잡혔다(스폰 clone=3, 비행/충돌 0). **범위 내**로 확정한다 —
AGENTS "프레젠테이션 난수는 권위 게임플레이 RNG 를 전진시키지 않는다" 규칙 위반이며 허실쌍투와 무관한 실체 투척에도
같은 결함이 있다(실체 25 중 3).

1. `play_throw` 피치 난수를 기존 프레젠테이션 RNG `_core_match_feedback_randf_range()` 로 연결(한 줄). 같은 함수 안의
   다른 전역 `randf*` 호출이 있으면 함께. 허상 오디오 삭제·카운트 차감 금지.
2. 씰: `play_throw` 호출 전후 전역 RNG 계측(기존 `randf()` continuation 계측기)으로 표본 0 단언 + 역방향(전역 randf_range
   복귀) RED. CI/pre-push 동시 등재.
3. 실제 Vulkan 전투 QA 재실행 → 스폰 clone=0, 세 구간 표 갱신, `battle_wrapper.txt` exit 0.
4. C 는 R7 착지(`70341ddfd`)로 route_serve·roster 가 GREEN 이 됐으니 클린 트리에서 2종 재실행 결과만 표에 추가.
   `plaza_save_config_codec_smoke` RED 는 별도 baseline 으로 기록만(수리 금지, R9 B 에 이관).
5. 표준 게이트 후 같은 브랜치 tip SHA 보고.

## 범위 밖
컷인 WIP(Codex 01a061b0 세션 소유), 폭화탄/폭렬화통 리브랜딩 WIP·R5-B debt, 지정 RED 2종 수리(R7 착지로 종결),
codec baseline(R9 B), 활주구슬 연출(`2b5365249` 은퇴분은 사용자 판정 대기), 새 투척 아이템·아이콘 미술.

## 보고
seam diff 요지·기본값 불변 씰 라인, 세이브 SHA 전/후, 전체 경로 캡처 3장 + 프레임 로그, B 씰 정/역 라인,
C 표, CI 등재 diff, 접촉 경로 목록 + 브랜치 tip SHA.
