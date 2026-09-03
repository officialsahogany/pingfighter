# Feedback22 배치 EC 수호령 알 후보 보고

기준선: `549001ff451da918e233892067e2d60e8930434e`

브랜치: `codex/feedback22-ec-guardian-egg-20260904`

격리 워크트리:
`C:\Users\woduq\.codex\tmp\bosspong_feedback22_ec_549001ff`

본 트리는 편집하지 않았고 통합·푸시하지 않았다. 첫 스모크 전에 본 트리의
`godot/logs` 17개 파일(18,049 bytes)을 격리 워크트리에 복사했다.
작업 중 본 트리 HEAD는 `f69572c2d700608d18e5e04ae0fa49e53249bb98`로
진행했지만 그 사이 변경은
`godot/tests/feedback16_t3_perk_hud_activation_fx_smoke.gd` 한 파일뿐이라 본
후보 소유자와 겹치지 않는다.

## 결과

### EC-1 — 캐릭터정보 수호령 별 등급

신규 구현은 필요하지 않았다. 기존 생산 스냅샷 빌더가
`LingpetGuardianStarPresentation.format_name(display_name, star_rating)`으로
이름과 실제 별 값을 같은 `title`에 넣고, presenter가 그 title을 탭 최상단에
그린다. 4성 fixture의 숫자 모델과 표시 문자열, 미보유 상태에서 별 glyph와
`guardian_star_rating`이 생기지 않는 음성 레그를 확인했다.

새 행이나 클릭 영역을 추가하지 않았으므로 GRT-021 행 예산과 GRT-022 그리기/
히트 영역은 변하지 않는다.

### EC-2 — 수호령 알 첫 사용 콜드 비용

측정 도구는 실제 `ActiveItemEffectActionFacade.activate_lingpet_egg()` 생산 진입과
`LingpetAcquireCutinOverlayHost.prewarm_pet_assets_step()`을 호출한다. 같은 프로세스,
같은 Lunabi 대상의 최종 측정은 다음과 같다.

```text
before runtime_new_ms=0.244 activate_ms=24.113 host_new_ms=0.006 accepted=true pet=lunabi
prewarm_step cutin_anim elapsed_ms=110.356
prewarm_step cutin_dismiss_anim elapsed_ms=25.181
prewarm steps=12 wall_ms=236.198 max_step_ms=110.356 done=true
after activate_ms=1.329 accepted=true pet=lunabi
```

큰 비용은 알 로직 자체가 아니라 획득 컷인 animation/dismiss texture의 첫
materialization이었다. `battle_boot_resource_prewarm_controller.gd`의 기존 staged
runtime-loading gate가 활성 카탈로그 수호령 전체를 생산 컷인 호스트를 통해 한
step씩 미리 데우도록 했다. 정상 로딩을 끝낸 뒤의 알 활성화는 24.113 ms에서
1.329 ms로 줄었다. 기존 item-use/incubation safety call은 fallback으로 남아 있다.

### EC-3/4 — 흡수 문구와 1~5회 강화

- 한국어 문구는 정확히 `수호령강화 최대 5회`이며 en/zh/ja/es/pt-BR/ru도 같은
  의미로 동기화했다.
- 횟수는 권위 gameplay RNG의 `randi_range(1, 5)`를 사용하므로 각 값의 기본
  확률은 균등 20%다.
- 강화 내용은 새 보상 롤을 만들지 않고 기존 `apply_random_roll()`과
  `LingpetGuardianEnhanceApplier.resolve_random_roll()` 생산 경로를 반복 사용한다.
  presentation은 RNG를 소비하지 않는다.
- 결과에 `sequence_index`/`sequence_total`을 붙이고 presentation coordinator가
  한 modal pause 안에서 컷인을 순차 재생한다. 각 결과의 루프 오디오는 닫을 때
  정리되며 마지막 결과 뒤에만 cooldown pause를 해제한다. cancel/reset은 남은
  queue도 비운다.

의도적 역변경 증거:

1. 한국어 사본만 `수호령강화 1회`로 복원하면
   `ko absorb copy must advertise the maximum of five enhancements`와
   `Korean absorb copy must use the approved exact wording`으로 RED.
2. `ABSORPTION_ENHANCE_ROLL_MAX := 1`로 복원하면
   `different gameplay RNG seeds must produce a differential absorption count`와
   `absorption must draw 1..5 and reuse the existing production reward roll path`로 RED.
3. 두 역변경을 원복한 뒤 focused smoke는 다시 GREEN.

### EC-5 — 부화 선택 UI bitmap 후보

상태는 **승인 대기 / runtime wiring 없음**이다. 현재 procedural fallback도
유지한다.

- 승인 비교판:
  `docs/art_candidates/feedback22_guardian_hatch_ui/qa/guardian_hatch_modal_before_vs_candidate_1520x750.png`
- 760x750 후보 프리뷰:
  `docs/art_candidates/feedback22_guardian_hatch_ui/qa/guardian_hatch_modal_candidate_preview_760x750.png`
- EC3 생산 Vulkan 결과:
  `docs/art_candidates/feedback22_guardian_hatch_ui/qa/guardian_hatch_modal_runtime_vulkan_after_760x750.png`
- 선택 원본/후처리 산출물/프롬프트/승인 경계:
  `docs/art_candidates/feedback22_guardian_hatch_ui/README.md`

표준 chroma helper를 `--key magenta`로 사용했다. 후보는 1462x922 RGBA,
alpha bbox `(10, 10, 1452, 912)`, 네 모서리 alpha는 모두 0이다. 프리뷰의 두
버튼은 UI-007 primary/secondary 원본 해시를 그대로 재사용했다.

## 검증

- Feedback22/강화 flow/강화 presentation/모달 pause/버프/알 overflow 및 EC-1
  기존 회귀 스모크: 12/12 GREEN. 기존 fixture의 종료 시 Thread/ObjectDB cleanup
  경고 두 건은 남지만 wrapper exit와 모든 terminal `ok`는 GREEN이다.
- 수정 GDScript focused warning scan: GREEN, 12/12, 경고 없음.
- agent harness: GREEN; 새 두 smoke는 focused CI/pre-push 목록에 같은 순서로
  등록했고 nightly `*_smoke.gd` 발견 규칙도 만족한다.
- 실창 Vulkan 760x750 production overlay: GREEN. NVIDIA GeForce RTX 5070,
  Forward Mobile/Vulkan, 6개 capture, `art_hover_corner_delta=0`,
  `interior_delta=24`, `static_choice_chrome_delta=0`, terminal `ok`.

전체 headless load는 기준선 RED다. HEAD의
`battle_loading_screen_renderer.gd`가 HEAD에 존재하지 않는
`loading_ink_haze_host.gd`를 preload하고 기존 cameo/minimal-chrome API와도
불일치하며, 격리 캐시에 없는 기존 font/fog imports도 이어서 실패했다. 본 후보의
수정 경로가 아니다. `battle_boot_resource_prewarm_smoke.gd`도 HEAD의
`impact_flare_texture_cache.gd`가 아직 전체 `BURST_RAY_COUNT` loop를 보유해 기존
정적 seal에서 RED이며, 이 파일 역시 수정하지 않았다.
