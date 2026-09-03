# 지시문 — 수호의 샘터 수호령 초상 미표시: 캐시전용 소비자의 생성 소유자 부재

- 발행: 관제탑 2026-09-03. 기준 HEAD `9e7744ff3` 이후 최신 HEAD. HEAD 락스텝 352/352.
- 격리 워크트리: `D:\codex_tmp\bosspong_spring_portrait_<HEAD7>`
  (브랜치 `codex/spring-portrait-null-renderer-20260903`).
- 금지: 본 트리 편집·통합·**커밋**·푸시. 사용자 실창·에디터 종료 금지.

## 증상

탑 등정 「수호의 샘터」 캡슐 3칸에 수호령 초상 대신 청록 원만 그려진다.
그 원은 `tower_ascent_flow_renderer.gd:6190` 의 폴백이다.

```gdscript
canvas.draw_circle(portrait_rect.get_center(), ... , Color(0.34, 0.78, 0.65, 0.84 if active else 0.42))
```

## ★먼저: 유통 중인 진단은 관제탑이 반증했다

다른 세션이 "프리웜 잡이 텍스처를 수확만 하고 `_texture_cache` 에 커밋하지 않아
`draw_guardian_portrait` 가 항상 false" 라는 사슬을 냈다. **그 인과는 재현되지 않는다.**

관제탑이 격리 트리(HEAD, 무수정)에서 동작 씰을 돌린 결과, **프리웜을 마친 렌더러는
모든 수호령 초상을 정상적으로 그린다.** 대상 한 마리로도, cutin_art 를 가진 전수로도 GREEN 이었다.
따라서 캐시 커밋을 더하는 수정은 이 증상의 해결책이 아니다. **그 방향으로 가지 마라.**

(`_get_imported_texture()` 가 생산 호출자 0개인 것은 사실이나, 별개의 죽은 코드 문제다.
이 배치에서 지우거나 배선하지 말고 발견 사실만 보고하라.)

## 관제탑이 확정한 인과 사슬

`portrait_drawn` 은 세 조건의 논리곱이다(`tower_ascent_flow_renderer.gd:6176-6186`).

```gdscript
icon_renderer != null
and icon_renderer.has_method("draw_guardian_portrait")
and bool(icon_renderer.call("draw_guardian_portrait", canvas, pet_id, portrait_rect, 1.0, active))
```

세 번째는 위에서 반증됐다. 남은 유력 조건은 **`icon_renderer == null`** 이다. 근거:

1. 샘터가 받는 렌더러는 `tower_ascent_flow_node_progress.gd:116` 의
   `_get_cached_node_modal_render_module("runtime_perk_icon_renderer")` 다.
2. 그 헬퍼는 `get_cached_instance` 를 쓴다. `script_instance_cache.gd` 확인 결과
   **`get_cached_instance` 는 절대 생성하지 않는다.** 캐시에 없으면 그대로 `null` 이다.
   (`get_instance` 만 `create_ref_counted` 후 캐시에 넣는다.)
   그 헬퍼의 주석도 "Production registries must therefore expose only already-warmed
   modules here" 라고 스스로 못 박고 있다.
3. **형제 경로는 짝이 되는 생성 소유자를 갖고 있다.** `tower_start_card_state.gd:176-187`
   의 `_prewarm_before_begin_step_index` 0단계가 `runtime_perk_state`·`runtime_perk_catalog`·
   `runtime_perk_overlay_renderer`·`runtime_perk_icon_renderer` 등을 **생성 경로로** 채운다.
   주석: "Populate every begin/draw dependency through the creating path while the boot
   warmup owns time. begin() uses cached-only lookups."
4. **노드-모달(샘터) 경로에는 그 짝이 없다.** `tower_ascent_flow_node_progress.gd` 의
   `_get_registry_instance` 사용처는 204행(픽스처 호환 폴백)과 1171행(`runtime_perk_state`)뿐이다.
   `runtime_perk_icon_renderer` 를 생성 경로로 채우는 곳이 없다.
5. 캐시를 비우는 곳이 있다: `battle_scene_shell.gd` 의 `_clear_module_cache()` →
   `gameplay_modules.clear_instances()` → `instance_cache.clear()`.

즉 **전투를 치르고 돌아온 뒤 샘터를 열면** 시작 카드가 채워 둔 캐시가 이미 비어 있고,
샘터는 생성하지 않으므로 `icon_renderer` 가 null 이 된다. 스크린샷이 재방문 상태
(「이미 샘터의 기운을 받아들였습니다」)인 것과 일치한다. GRT-063 계열이다.

## 미확정 (이 배치의 첫 임무)

위 사슬은 정적 근거로만 세웠다. **실제로 그 프레임에 `icon_renderer` 가 null 인지 확정하라.**
가설이 틀리면 거기서 멈추고 보고하라. 수리부터 하지 말 것.

## 요구

1. **확정.** 생산 컨텍스트 빌더(`get_node_modal_render_context()`)를 실제로 통과시키는
   테스트로 판정하라. 캐시가 빈 레지스트리에서 `icon_renderer` 가 null 인지, 그리고
   그때 캡슐이 폴백을 그리는지 두 가지를 함께 본다. 라이브 로그로 보조해도 좋지만
   사용자 게임을 죽이지 말 것.
2. **수리 방향 판정.** 두 갈래 중 근거를 대고 고르라. 관제탑은 (가)를 선호한다.
   - (가) **노드-모달 경로에 생성 프리웜 소유자를 둔다.** 시작 카드의 0단계와 같은 모양으로,
     샘터/노드 모달이 열리기 전에 캐시전용 소비자들을 생성 경로로 채운다. 드로우 핫패스가
     아니라 진입/프리웜 시점이어야 한다.
   - (나) 샘터의 조회를 캐시 미스 시 생성으로 폴백시킨다. **드로우 패스에서 모듈을 콜드
     생성하면 GRT-003·GRT-042 위반**이므로, 고른다면 왜 스톨이 없는지 계측으로 증명하라.
3. **동일 결함 전수.** `_get_cached_node_modal_render_module` 이 반환하는 다른 키
   (`runtime_perk_overlay_renderer`, `active_item_hud_visuals`)도 같은 구멍인지 확인하고,
   같은 소유자로 함께 덮어라. 노드 모달 전체가 한 계약이어야 한다.
4. **씰 2종.**
   - 관제탑이 만든 렌더러층 씰을 **그대로 가져가라**:
     `godot/tests/guardian_portrait_prewarm_cache_commit_smoke.gd`
     (본 트리 미추적. 프리웜 후 cutin_art 보유 전 수호령이 그려지는지 단언한다.
     HEAD 무수정에서 GREEN 인 것을 관제탑이 확인했다 — 이 씰은 렌더러 계약이 살아 있음을
     고정하는 용도이지 이번 버그를 잡는 씰이 아니다. 이름이 오해를 부르면 바꿔라.)
   - **이번 버그를 잡는 씰을 새로 만들어라**: 캐시가 빈 레지스트리에서 생산 컨텍스트를
     만들고, 소유자가 없으면 `icon_renderer` 가 null 이라 캡슐이 폴백을 그린다는 것을 RED 로
     보이고, 소유자를 넣으면 GREEN 이 되는 반증 레그를 포함하라.
5. 표준 게이트: 변경 파일 워닝 스캔, 헤드리스 로드, `git diff --check`, 락스텝 352 불변.
   보이는 작업이므로 **수리 후 샘터 실제 렌더 캡처 1장**을 첨부하라(기존 윈도우 QA 래퍼,
   `-AllowDuringPlay`, 고유 로그).
6. **커밋하지 말 것.** 격리 브랜치에 두고 파일 목록을 보고한다.

## 참고 — 이 결함이 왜 씰을 빠져나갔나

기존 씰(`tests/stutter_b_boot_warmup_smoke.gd:607-608`)은 소스 텍스트에
`"guardian_portrait":` 와 `_get_imported_texture` 가 있는지만 grep 한다. 두 문자열은 지금도
그대로 있으므로 이 씰은 어떤 배선 소실도 잡지 못한다. 새 씰은 반드시 **동작**을 봐야 한다.

## 수용 기준

- 1번 확정 결과(가설 참/거짓)를 먼저 보고. 거짓이면 거기서 종료도 정상 종료다.
- 참이면 수리 + 씰 2종 + 반증 레그 + 노드 모달 3키 전수 + 실렌더 캡처.
- 생산 변경은 최소로. 드로우 패스 콜드 생성을 도입했다면 계측으로 정당화.

## 보고 형식

확정 근거 / 채택안과 사유 / 변경 파일 / 씰 2종 결과와 반증 / 캡처 / 격리 후보 tip.
