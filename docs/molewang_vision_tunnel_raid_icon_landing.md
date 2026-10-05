# 지굴왕 땅굴파기 v2 아이콘 — 격리 승격 기록

기준은 `7825bac495bca5b6033e742f858dfc0205c7c4a2`이며, 요청한 본체 커밋
`1637a139f`의 후손이다. 브랜치는 `codex/molewang-icons-v2-20261006`, 작업 트리는
`E:\codex_tmp\bosspong_molewang_icons_20261006`이다. 본 트리는 읽기만 했으며,
이 격리 커밋의 통합·푸시는 별도 작업이다.

## 수락 자산과 범위

`molewang_vision_tunnel_raid_icon_codex_handoff.md` 2-2절에서 수락한
`docs/art_candidates/molewang_vision_tunnel_raid_20261005/v2/`의 두 PNG를 그대로 사용한다.

| 자산 | 원본 규격 | SHA-256 |
|---|---|---|
| 구슬 | 1254×1254 RGBA | `6c2588e4cddc3a9fac578aeff698c52955addc206ba64aa984a7c77ebc9ac8f2` |
| 비급 | 256×256 RGBA | `3a345c7d1db02a10bc5c70c24f2be875432663856330c81a8058c494b3e26e86` |

구슬은 VRAM 압축·256px 크기 제한, 비급은 기존 봉혼궤 비급과 같은 무손실 임포트를 사용한다.
알파와 원본 여백은 수정하지 않았다.

세 캐릭터의 구슬 경로 지도, 지도 없는 옵티머스·벼리의 공통 preload 폴백,
초식/비급 이름공간을 연결한다. `battle_resources`의 동기·단계별·백그라운드 프리웜과
`RuntimePerkIconRenderer`가 같은 임포트 정책을 사용한다. PSO 프리워머는 기존 지도 순회와
공유 캐시 조회를 그대로 사용한다. 없는 ID의 폴백과 명시적 캐릭터 지도 우선순위는 유지한다.

기준 HEAD에는 본 트리의 미커밋 35종 수채 구슬 전환과 `PAINTERLY_ICON_PATHS`가 없다.
이 커밋은 그 WIP를 반입하지 않고 수락된 지굴왕 두 장과 필요한 로더 정책만 추가한다.
공통 6종 씰은 기준 HEAD의 기존 다섯 경로도 보존해서 검사한다. 나중에 35종 전환과 통합할 때
`PAINTERLY_ICON_PATHS`와 공통 씰은 합쳐야 하며, 이 단일 항목 목록으로 기존 목록을 덮으면 안 된다.

## 검증

아래 로그와 캡처의 상대 경로는 별도 표시가 없으면 격리 트리의 `godot/` 기준이다.

격리 캐시는 소스와 `.import` SHA-256이 일치하는 기존 산출물만 복사한 뒤, 격리 프로젝트의
windowed Vulkan 에디터로 생성했다. 본 트리 에디터의 캐시를 공유하거나 headless import를
실행하지 않았다. 검증 프로세스는 BelowNormal, 고유 로그와 격리 사용자 데이터로 실행한다.

배선 전 기준 HEAD의 전체 에디터 검사에서 기존 `tests/smasher_void_phantom_smoke.gd`의
1551·1606·1666행이 `BossAiState.VOID_PHANTOM_REVEAL_DASH_MAX_DISTANCE`를 찾지 못했다.
그 상수는 기준 `boss_ai_state.gd`에 없다. 이후 임포터가 signal 11 / exit `-1073741819`로
종료했다. 파서 오류와 크래시의 인과는 확인하지 않았다. 이 두 파일은 수정하지 않았으며,
이 결과를 전체 프로젝트 검사 통과로 보고하지 않는다. 새 두 자산의 임포트 산출물은 생성됐다.
로그: `godot/.godot/molewang_validation/baseline_27704_20261005163842140.stderr.log`.

### 회귀 씰

표준 `run_smoke_tests.ps1`로 공통 6종 `chosik_watercolor_icon_smoke`, 땅굴파기 본체,
`character_info_equipped_skill_icon_namespace_smoke`를 실행해 PASS=3 / FAIL=0을 확인했다.
공통 씰은 세 캐릭터의 단계별 프리웜, 지도 없는 두 캐릭터, 비급/구슬 분리, PSO 캐시 조회를 검사한다.
첫 스모크 묶음에는 기존 namespace 테스트의 비동기 로딩 지연 및 ObjectDB 종료 경고가 있었으며,
오류 없는 종료를 경고가 전혀 없는 실행으로 표현하지 않는다.

새 정책의 역검증은 `RuntimePerkIconRenderer._get_texture`에서 PAINTERLY 분기만 임시 제거했다.
테스트는 HUD preload가 채운 엔진 캐시까지 비워야 첫 소비자 회귀를 잡을 수 있었다.
보강 후 임시 제거 상태는 imported resource / bounded GPU dimensions 두 항목에서 exit 1,
정확한 원본 복원 후 exit 0이다. 복원한 런타임 파일 SHA-256은
`c60dec1487ee95cf8f42b0af6c3eb275b36926658edc33c64f8f2a90f2688a0c`이다.
최종 씰은 `ApplicationQuitCoordinator`로 정상 종료하며 별도 재실행도 통과했다.

증거 (`godot/.godot/molewang_validation/`):

- 3종 GREEN: `smoke_43964_20261005171320038/wrapper.stdout.log`
- 정책 제거 RED: `smoke_89024_20261005171456140/wrapper.stdout.log`
- 복원·정상 종료 GREEN: `smoke_79120_20261005171549382/wrapper.stdout.log`

### 실창과 표준 게이트

`run_molewang_vision_tunnel_raid_icon_visual_qa.ps1`의 1920×1080 Vulkan 실제 `main.tscn`
캡처에서 1층 한미량(지도 경로), 2층 벼리(공통 폴백)가 모두 exit 0 / `MOLEWANG_ICON_QA_PASS`다.
각각 5구슬 HUD, 땅굴파기 툴팁, 실제 보상 픽 드로어의 비급 표지를 직접 확인했다.
보상 선택지는 카탈로그의 실제 비급 데이터를 주입한 고정 fixture이며 무작위 출현 확률 검사가 아니다.
한미량 HUD 중앙 영역은 마젠타 대체 시 변경률 1.0000, 원본 복원 후 0.0000이었다.
QA는 캔버스 좌표에 `Viewport.get_final_transform()`을 적용해 캡처 픽셀과 맞춘다.

캡처 (`godot/.tmp/molewang_icon_qa/`):

- `icons_s1_smasher_7408_6573698/`: `01_five_orb_hud.png`, `02_hud_reverse_marker.png`,
  `03_hud_restored.png`, `04_orb_tooltip.png`, `05_reward_pick_manual.png`, `summary.json`
- `icons_s2_blacksmith_36548_6227950/`: `01_five_orb_hud.png`, `04_orb_tooltip.png`,
  `05_reward_pick_manual.png`, `summary.json`
- 실행 로그: `.godot/molewang_validation/visual_s1_final.log`, `visual_s2_final.log`

실창에는 기존 `smasher_void_phantom_writhe` 프리셋, 정산용 biyeon/ure/danhong/mukhyeon 아이콘
누락 경고와 ObjectDB 종료 경고가 남았다. 이 변경의 비급·구슬 경로 누락은 없고, 래퍼가 검사하는
스크립트/로드 오류는 0개다. 이 기록은 전체 nightly나 무경고 실행을 뜻하지 않는다.

최종 `run_warning_scan.ps1 -Paths`는 런타임 4개와 새 검증 스크립트 2개, 6/6 무경고 통과다.
증거: `.godot/molewang_validation/warning_32480_20261005172327853/wrapper.stdout.log`.

표준 `run_headless_load_check.ps1`는 정상 종료 마커와 `Godot headless load check passed.`,
exit 0을 확인했다. 해당 실행은 ObjectDB 종료 경고 없이 통과했다.
증거: `.godot/molewang_validation/load_13112_20261005172333605/wrapper.stdout.log`.

### 진입 로딩 예산

표준 `run_entry_loading_budget.ps1`: smasher, stage 1, champion, headless, fresh user data,
dwell 1초, 전후 각 3회. 배선 전에는 런타임 네 파일의 기준 HEAD 해시도 확인했다.
두 PNG는 배선 전 이미 격리 트리에 존재했지만 참조되지 않았다. 자체 검증 Godot 프로세스를
측정과 겹쳐 실행하지 않았으며, 다른 세션은 중단하지 않았다.

| 지표 | 배선 전 | 배선 후 | 관측 변화 |
|---|---:|---:|---:|
| `read_mib` 중앙값 | 1954.7105 | 1988.1201 | +33.4096 MiB / +1.7092% |
| `quiet_cpu_seconds` | 산출 불가 | 산출 불가 | 전후 quiet=0/3 |
| 전체 회차 CPU 중앙값 | 54.3750초 | 51.2188초 | 부하 있는 회차, 개선 판정에 사용하지 않음 |
| 래퍼 판정 / 종료 코드 | GREEN / 0 | WARN / 0 | 읽기 중앙값은 2036 MiB 상한 이내 |

회차별 읽기량(MiB): 전 `1953.2644 / 1954.7105 / 1964.3061`,
후 `1988.1201 / 1966.9069 / 2125.3029`. 후 3회차는 상한을 넘었으며 중앙값 게이트는 WARN이다.
전후 6회 모두 contended다. 읽기량 증가의 인과는 확인하지 않았고 성능 개선을 주장하지 않는다.
`improved=`가 없으므로 예산 파일은 변경하지 않았다. 예산 상한을 높이지도 않았다.

측정 원본 (`.godot/molewang_validation/`):

- `loading_before_48740_20261005170457030/summary.json`
- `loading_after_28616_20261005172547869/summary.json`
- 각 폴더의 `leg1`~`leg3` 및 `loading_history.jsonl`

## 전달 경계

런타임 네 파일, 승인 PNG 두 장과 임포트 두 개, 스모크·실창 QA 두 개와 UID,
실창 QA 래퍼, 이 기록만 커밋한다. `git diff --check`와 스테이지 경로 검사를 수행한다.
본 트리 관련 네 런타임 파일과 인계서는 읽기 전용 해시 스냅샷과 일치한다.
다른 자산/임포트, 본체나 다른 테스트의 수정, 35종 수채 전환, 통합·푸시는 포함하지 않는다.
상태는 `review_pending`이며 잠근 격리 트리에 로그·캡처를 보존한다.

## 통합 기록 (Claude, 2026-10-06)

격리 커밋 `32cf0f6a9` 를 그대로 HEAD 에 얹되, 씰은 `tests/molewang_vision_tunnel_raid_icon_smoke.gd` 로
이름을 바꿨다. 본 트리에 다른 세션의 미추적 35종 수채 아이콘 씰이 `chosik_watercolor_icon_smoke.gd` 로
있어 같은 이름을 쓰면 그 파일이 HEAD 대비 수정으로 보이기 때문이다. 새 씰은 CI·pre-push 에 땅굴파기 본체
씰 바로 뒤로 올렸다. 본 트리 작업본에는 Codex 의 공용 로더 정책을 다시 넣지 않았다(35종 전환 WIP 가 같은
정책을 이미 가진다). 대신 세 캐릭터 지도·PAINTERLY 목록·툴팁/비급 표에 땅굴파기 항목만 얹고, 35종 매니페스트와
그 씰을 공용 6종·36개로 맞췄다(그 WIP 의 소유 세션이 착지할 때 함께 들어간다). 진입 로딩 +1.7% 는 보스 구성이
다른 측정이라 아이콘 몫으로 보지 않는다. 두 아이콘이 실제로 읽히는 것은 BPTC/ASTC 256 구슬과 256 무손실 비급의
임포트 결과물이다.
