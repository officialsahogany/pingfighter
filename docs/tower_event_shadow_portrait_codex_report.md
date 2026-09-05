# 배치 C — 그림자 초상 검증 보고

2026-09-05. 격리 후보: `D:\codex_tmp\bosspong_shadow_70341dd`.
브랜치: `codex/c-shadow-portrait-20260905`.
기준 및 현재 브랜치 tip: `70341ddfd284e663ea26d7fda5e748bedbc047e8`.
변경은 **미커밋 후보**이며 index는 비어 있다. 명시적인 커밋·착지 승인은 없으므로
본 트리 편집·통합·커밋·푸시는 수행하지 않았다. 종료 시 본 트리 HEAD는
`3042519e9e031952a6a9af63b7a3fdde31e70ac7`로 전진했다. 통합 시 CI/pre-push를 포함한
3-way 검토가 필요하다. 적용 가능한 소스 패치는 증거 폴더의 `candidate.patch`에 있다.

**결과:** 수용 기준 11개를 지정 범위에서 검증했다. 최종 스모크 6/6, 접촉 `.gd` 6개
경고 스캔, headless load, 760×750 windowed Vulkan QA가 모두 실제 래퍼 종료 코드 0이다.
전체 nightly 및 자연 플레이 전체 흐름을 검사한 결과는 아니다.

## 구현과 소유 경로

`portrait_pose: "shadow"`를 사용했다. 기존
`tower_scripted_event_catalog.gd` → `tower_ascent_scripted_event_node.gd` 줄 번역 →
`tower_rpg_dialogue_state.gd` 정규화 → `tower_scripted_event_presentation_state.gd` →
`tower_ascent_node_modal_state.gd` → `tower_ascent_flow_renderer.gd`의 생산 경로를 그대로 탄다.
줄 도착 순간 적용되고, 다음 지정까지 이어지며, 공개 줄은 `closed_sleeve` 또는
`sleeve_raised`로 지정한다. `neutral`도 일반 초상이다.

이 선택은 저장 키를 하나도 늘리지 않는다. `portrait_kind`는 기존의 소비되지 않는
descriptor 메타데이터로 유지했다. 줄 필드로 승격하거나 그림자 지목에 사용하지 않았으며,
그 한계를 저작 문서에 명시했다.

초상 팔레트 소유자는 `tower_ascent_flow_renderer.gd`다.

- `SCRIPTED_EVENT_SHADOW_PORTRAIT_COLOR`: `272832`.
- `SCRIPTED_EVENT_SHADOW_PORTRAIT_BACKDROP_COLOR`: `bfb49e`.

머리와 연결된 몸·팔 윤곽을 단색으로 그린다. 얼굴·머리카락·의복 내부 디테일,
소품, ADD 발광은 없다. 초상 폴리곤은 생성자 시점에 준비하며 해당 draw 경로에서
배열 생성·이미지 스캔·텍스처 로드를 추가하지 않았다.

실창 검사에서 공용 `tower_rpg_dialogue_renderer.gd`의 fallback 노인이 지정 초상 위에
한 번 더 그려지는 경로를 발견했다. 그림자일 때만 새 선택 인자
`portrait_already_drawn`을 전달해 그 추가 얼굴을 억제한다. 기본값은 false이며,
명패·본문·대사창 크롬은 이 신호와 무관하게 그린다. 기존 일반 초상은 유지했다.

스키마는 줄·descriptor 기본 presentation·선택 효과 presentation 모두에서 지원하는
네 포즈만 허용한다. 기존 대사 스모크의 테스트용 임의 값 `questioning`/`reply_pose`는
`neutral`/`closed_sleeve`로 바꿨으며, 기존 전환·유지·복원 단언은 유지했다.
실제 이벤트 descriptor와 `EVENT_REGISTRY`, 대사·번역 문자열은 바꾸지 않았다.

## 수용 레그 11종 전후

전 상태는 같은 기준 소스에서 새 테스트와 확장 QA를 실행했다. 임포트 캐시 준비 후
기능 RED 로그와 준비 중 환경 오류 로그를 분리해 보관했다.

| # | 기준 | 구현 전 | 최종 결과 |
|---|---|---|---|
| 1 | 정체 없는 실루엣 | FAIL: shadow 0px, 얼굴색 2,175px, 머리색 1,249px | PASS: 단색 21,629px, 얼굴·머리·공용 fallback 얼굴 모두 0px |
| 2 | 줄 도착·다음 지정까지 유지 | 상태 배관 PASS, 그림자 표현 없음 | PASS: 6줄 실제 modal 진입·진행, 타자 시작 0글자 시점 검사 |
| 3 | 한 인트로 내 공개 | FAIL: 그림자/공개 ROI 차이 0px | PASS: 바로 다음 줄 공개, 차이 55,792px |
| 4 | 지정 제거 역방향 | PASS: 일반 기본 포즈 | PASS: 제거한 descriptor의 생산 렌더와 공개 초상 차이 0px |
| 5 | `sleeve_raised` 유지 | PASS: 기존 pose 전환 2,223px | PASS: 동일 2,223px, 일반 캡처 8종의 전후 차이 모두 0px |
| 6 | 명패 독립 네 조합 | 상태 PASS, 실루엣은 미구현 | PASS: 네 상태 + 명패 픽셀, 모드 간 명패 차이 0px |
| 7 | 중간 저장·복원 | 상태 배관 PASS | PASS: 6개 중간 줄 + decision 총 7회 동치, 무명패 그림자 복원 후 캡처 |
| 8 | 저장 키 불변 | 31 / 5 / 4 / 4 | 동일 수치 및 저장 딕셔너리 전체 동치 PASS |
| 9 | 미지 지정값 거부 | FAIL: 줄·기본·효과 미지값 허용 | PASS: 미지·빈값·자료형 및 기본·효과 총 5개 거부 |
| 10 | SE1 공용 경로 불변 | 1 / 1 / 1 | 주입 descriptor 상태에서도 1 / 1 / 1 |
| 11 | 테스트 descriptor 비유입 | runtime mentions 0 | runtime mentions 0, 실제 registry 수정 없음 |

## 로그 원문과 반증

최종 스모크의 네 조합·저장 키·역방향·SE1 출력:

```text
tower_shadow_nameplate: shadow=1 nameplate=1 line=0
tower_shadow_nameplate: shadow=1 nameplate=0 line=1
tower_shadow_nameplate: shadow=0 nameplate=1 line=2
tower_shadow_nameplate: shadow=0 nameplate=0 line=3
tower_shadow_save_keys: reentry=31 presentation=5 typewriter=4 normalized_line=4 unchanged=1
tower_shadow_reverse: shadow_directives=0 portrait_pose=closed_sleeve
tower_shadow_se1: modal_allowlist_entries=1 renderer_dispatch_entries=1 reentry_state_fields=1 dummy_source_mentions=0
```

구현 전 신규 스모크는 실제 exit 1이며 다음 래퍼 결과로 실패했다.

```text
Smoke summary: PASS=0 FAIL=1 TOTAL=1
Godot smoke suite failed: 1 of 1 tests failed
```

구현 전 Vulkan QA도 실제 exit 1이다. 이후 완성 코드에서 초상 소유 신호만 `false`로
임시 변경한 제거 RED를 추가 실행했다. 이때 경고 스캔은 exit 0이었으나 실제 화면에
공용 노인 얼굴이 다시 그려져 QA exit 1이 됐다. 신호를 복원한 최종 실행은 exit 0이다.

```text
tower_shadow_visual: named shadow_pixels=2819 skin_pixels=0 hair_pixels=0 flat_face_pixels=426
tower_shadow_visual: named shared_fallback_face_pixels=6802
res://tools/tower_scripted_event_visual_qa.gd failed with exit code 1
```

최종 검사별 실제 래퍼 종료 코드와 마지막 성공 터미널 라인:

| 검사 | exit | 마지막 터미널 라인 원문 |
|---|---:|---|
| 신규 1 + 기존 필수 3 + 공용 대사 소비자 2 | 0 | `All Godot smoke tests passed.` |
| 접촉 `.gd` 6개 경고 스캔 | 0 | `Godot warning scan passed with no GDScript warnings.` |
| headless load | 0 | `Godot headless load check passed.` |
| 기존 래퍼 확장 Vulkan QA | 0 | `Tower scripted-event Vulkan visual QA passed.` |
| `git diff --check` | 0 | 출력 없음 |

스모크 합계 원문은 `Smoke summary: PASS=6 FAIL=0 TOTAL=6`이다. 검사한 파일:

- `tower_scripted_event_shadow_portrait_smoke.gd`
- `tower_scripted_event_dialogue_line_smoke.gd`
- `tower_ascent_scripted_event_smoke.gd`
- `tower_scripted_event_currency_fx_smoke.gd`
- `feedback16_u1_npc_dialogue_chrome_smoke.gd`
- `feedback17_v_npc_dialogue_typing_smoke.gd`

마지막 둘은 공용 대사 렌더러 선택 인자를 추가한 영향 범위를 확인했다.
chrome 스모크의 소스 이미지 직접 로드 WARNING은 테스트의 이미지 검사에서 발생한다.
접촉 파일 GDScript 경고 스캔은 0개다. load는
`[ApplicationQuitCoordinator] graceful headless shutdown complete`도 확인했다.

## 실창 캡처와 증거

기존 `tools/run_tower_scripted_event_visual_qa.ps1`를 확장했다. 새 QA 래퍼는 만들지 않았다.
실제 windowed 프로세스의 Vulkan Forward Mobile / NVIDIA GeForce RTX 5070에서
생산 modal state와 fullscreen renderer를 호출하고 SubViewport 픽셀을 추출했다.
캡처 크기는 모두 760×750, 기존 procedural backdrop/fallback 경로다.

- [그림자 + 명패](qa_evidence/tower_event_shadow_portrait_20260905/shadow_portrait_named.png)
- [같은 인트로의 다음 줄 공개](qa_evidence/tower_event_shadow_portrait_20260905/shadow_portrait_revealed.png)
- [저장·복원한 그림자 + 무명패](qa_evidence/tower_event_shadow_portrait_20260905/shadow_portrait_unnamed.png)
- [일반 + 무명패](qa_evidence/tower_event_shadow_portrait_20260905/normal_portrait_unnamed.png)
- [그림자 지정 제거](qa_evidence/tower_event_shadow_portrait_20260905/shadow_directive_removed.png)

기존 7종과 이번 5종, 총 12장을 생성했다. 위 세 필수 캡처는 직접 열어 검토했다.
공개 시에는 기준에 이미 있던 두 초상이 그대로 보인다. 익명 실루엣의 새 인물 얼굴이나
새 대사를 만들지 않았으며, 캡처용 변형은 기존 제관 이벤트의 번역 키를 재사용한다.

동일 증거 폴더에 최종/RED 래퍼 로그, 일반 초상 8종 전후 픽셀 비교 JSON,
SHA256 manifest와 소스 패치를 보관했다.

## 저작 문서와 목록

[저작 안내서 1-A](tower_scripted_event_authoring.md)에 네 포즈, 줄별 유지·공개,
명패 독립성, 저장 키 수, `portrait_kind` 한계, 인물별 초상·비트맵·새 이벤트가
범위 밖이라는 설명을 한국어로 추가했다. 예시는 대사 대신 자리표시자만 썼다.

CI/pre-push 시작: **394 / 394, 차이 0**.
종료: **395 / 395, 차이 0**. 추가한 항목은 신규 shadow smoke 1개다.
원격 CI/pre-push 실행 및 전체 nightly 실행을 뜻하지 않는다.

## 고정·보류·차단·미검증

- **고정:** 줄별 실루엣, 공개, 미지값 거부, 그림자 모드 추가 얼굴 억제,
  명패 독립, 저장 키 불변, 저작 문서와 CI/pre-push 목록.
- **보류 [Medium·후속 후보]:** 일반 scripted intro에서 지정 초상과 공용 fallback 노인이
  겹친다. 기존 캡처와 최종 일반 캡처 차이 0px로 현상 보존을 확인했다. 인계서의
  추가 결함 수정 금지에 따라 일반 모드와 중복 명패는 고치지 않았다.
- **보류 [Medium·후속 후보]:** 기존 visual QA 래퍼에는 의존성 컴파일 실패 뒤 실행이
  멈추지 않는 경우의 제한 시간이 없다. 캐시 준비 중 이 현상을 만나 본 작업의 QA
  child PID 47024만 식별해 종료했다. 이후 캐시 준비 후 실제 종료까지 검증했다.
- **해소된 환경 오류:** LFS 소스 2,036개를 해시 확인 후 복원했고, 소스와 `.import`가
  모두 같은 2,321개 import의 캐시 2,601개만 격리 트리에 복사했다. 누락 LFS 0.
  에디터 소유 캐시에는 쓰지 않았고 headless import를 실행하지 않았다.
- **차단:** 요청된 구현·지정 검증 범위에는 없음. 커밋·착지는 별도 승인 단계다.
- **미검증:** 전체 자연 플레이, 전체 nightly, 원격 CI, 인물별 고유 초상,
  신규 이벤트 등록, 배치 A/B, 새 HEAD에 통합한 뒤의 결과.

사용자 에디터 PID 6940과 게임 PID 38544는 종료 시에도 살아 있다. 검증 명령은
각각 BelowNormal 우선순위를 확인하고 기존 `-AllowDuringPlay` 래퍼를 실행했으며,
PID/시각별 고유 로그 및 `finally`의 호출자 우선순위 복원을 유지했다.
