# 상단 미니 전광판 → 환격전 편액(扁額) 전광판 리스킨 — Codex 배선 핸드오프

작성: 2026-08-06 (Claude 아트디렉션 + 현행 구조 실측). **rev3 — 결정 3건 확정.**
실행 주체: Codex (imagegen 생성 + 누끼 + repo 배치 + 런타임 배선 + 검증 —
[Skill VFX Tool Boundary](skill_vfx_workflow.md#tool-boundary) 분담 기준).

**사용자 확정 (2026-08-06)** — rev2 방향 승인. 결정 3건 락:
- **A = 한국화 대안 확정** (§2.2). 매듭 → 노리개 매듭 + **절제된** 오방색 술 /
  칠보 당초문 → **단청 머리초(연화·주화문)** / 여의두 캡 → **궁궐 현판식 초각**.
  봉황 피니얼 + 놋쇠·옻칠·청적 팔레트는 **유지**.
  **추가 제약: 실치수 212x59에서도 읽히도록 문양은 굵고 단순하게** → §5.0에서
  검증 가능한 수치로 환산.
- **B = 콜론 제거 확정.**
- **C = 기존 듀스 화염 오버레이 재사용 확정** (듀스 전용 프레임 아트는 2차 검토).

착수 지점: **§5.1**.

레퍼런스:
- 원본 `docs/references/scoreboard_top_mini_hwangyeok_board_reference_v1.png` (2172x724)
- 보드 크롭 `docs/references/scoreboard_top_mini_hwangyeok_board_reference_v1_crop_board.png` (1308x385)

---

## 0. 판정

**가능하다. 레퍼런스 요소 중 imagegen으로 못 그리는 것은 하나도 없다.**

이 리스킨의 유일한 설계 문제는 "그릴 수 있느냐"가 아니라 **"무엇을 한 장에
굽고, 무엇을 런타임에 남기느냐"**다. 판정 기준은 하나뿐:

> **프레임마다 값이 바뀌지 않는 것은 전부 굽는다. 바뀌는 것만 런타임에 남긴다.**

| 요소 | imagegen | 굽기 | 판정 근거 |
|---|---|---|---|
| 프레임·봉황 피니얼·단청 머리초·노리개 매듭·술·운문·회문 브래킷 | ○ | **굽는다** | 완전 정적 |
| 패널 바탕(먹빛 남색 + 운문) | ○ | **굽는다** | 완전 정적 |
| 금속 하이라이트(상태색을 태울 부위) | ○ | **굽는다(별도 마스크)** | 형상은 정적, 색만 가변 |
| 숫자 자형 | ○ | ✕ | 점수가 0~10 가변 → 0~9 아틀라스로 분리 |
| 숫자 상태색 | ○ | ✕ | 평시 청/적 + 매치포인트 금 + 위험 적 + 듀스 화염 = 5상태 |
| 글로우 펄스 / 득점 스파클 / 듀스 화염 | ○ | ✕ | 애니메이션 |
| 회색 석재 벽 | ○ | **금지** | 스테이지 1~8 레터박스 배경이 각각 다름 |

현행은 이 보드를 **100% 절차 드로우**(`draw_rect` 밴드 3장 + 보더 + 베이 +
7세그먼트 숫자, ~50 프리미티브/frame)로 그리고 있다. 그 경로로는 피니얼·머리초·
매듭·운문·붓맛 자형을 재현할 수 없으므로 **폐기**한다(텍스처 미준비 프레임용
폴백으로만 존치 — §6.3).

리테인드 호스트가 이미 걸려 있어, PNG 전환 후 정상 상태 per-frame 비용은
**현행보다 줄어든다**(§7).

---

## 1. 에셋 분할 — 왜 3장인가

```
A. 프레임 크롬      (정적, 1장)  ─┐
B. 발광 마스크      (정적, 1장)  ─┼─ imagegen
C. 숫자 아틀라스    (정적, 1장)  ─┘
   ↑ 위 3장 위에 런타임이 얹는 것: 상태색 modulate / 글로우 펄스 / 스파클 / 듀스 화염
```

**A와 B를 왜 나누는가.** 이 보드는 상태가 4개다(평시 / 플레이어 매치포인트 /
보스 위험 / 듀스). 상태마다 프레임 전체를 다시 굽는 것(A를 4장)도 가능하지만,
- 프리웜·VRAM이 4배가 되고,
- 상태 전이가 크로스페이드라 두 장을 동시에 물어야 하며,
- 듀스 화염은 어차피 애니메이션이라 정적 변형으로 못 덮는다.

대신 **A는 1장 고정**, **B = 금 림·회문·매듭·피니얼 등 "빛나야 할 금속 부위만
알파로 딴 밝은 레이어"** 1장을 굽고, 런타임이 B를 상태색으로 `modulate`해서
A 위에 얹는다. 프레임 전체가 노랗게 물드는 사고(금속이 노란 플라스틱으로
읽힘)를 구조적으로 막으면서, 에셋은 2장으로 4상태를 전부 커버한다.

**A와 C를 왜 나누는가.** 점수가 0~10으로 변한다. 121개 조합을 구울 수는 없다.

---

## 2. 아트디렉션

### 2.1 컨셉

현행 = "황동 테두리 + 검은 베이 + 7세그먼트 LED". 이걸 **환격전 편액형
전광판**으로 전환한다. 은유는 "궁궐 문루에 걸린 현판에 영기(靈氣)로 점수가
떠오른다" — LED 계기판이 아니라 **주술 현판**이다.

- **프레임**: 옻칠 흑갈 목재 + 놋쇠/금 림. 상단 가로 봉(棒)이 좌우로 관통하며
  양 끝에 **금 봉황 꼬리 피니얼**이 프레임 밖으로 돌출.
- **좌우 마구리**: **단청 머리초 띠** — 연화(蓮花)·주화(朱花) 모티프, 청록 + 주(朱).
- **중앙 분할**: 콜론(`:`)이 아니라 **오너먼트 컬럼**. 위에서부터
  **궁궐 현판식 초각(草刻) 캡** → 금 봉 → **노리개 매듭 메달리온** →
  **절제된 오방색 술** → 받침.
- **패널**: 먹빛 남색(near-black) 바탕에 아주 옅은 운문. 금 회문 코너 장식.
- **숫자**: 붓맛 나는 라운드 숫자. 코어는 흰빛으로 타고 바깥으로 청/적 블룸.
- **하단 레일**: 어두운 목재 + 금 회문 코너 브래킷 4개.

### 2.2 리브랜딩 정합성 — **한국화 확정** (2026-08-06 사용자)

레퍼런스의 매듭 메달리온 + 술 + 칠보 당초문은 중국풍 색채가 강해
환격전(한국 신화무협) 방향과 충돌한다. **아래 치환을 확정 적용한다.**

| 레퍼런스 | **확정 대안** | 비고 |
|---|---|---|
| 중국 매듭(盤長結) 메달리온 | **노리개 매듭** | 실루엣은 굵고 단순하게(§5.0) |
| 붉은 술(tassel) | **절제된 오방색 술** | ⚠️"절제된" = 5색 전부 나열 금지. 주(朱)를 주조로 2~3색 악센트 |
| 칠보(경태람) 당초문 스트립 | **단청 머리초 띠(연화·주화문)** | 세밀 당초문 금지 — 굵은 연화 1모티프 |
| 여의두 구름 캡 | **궁궐 현판식 초각(草刻) 캡** | |
| 금 봉황 피니얼 | **유지** | 봉황은 한국 궁궐 의장에도 공통 |
| 놋쇠 금 / 옻칠 흑갈 / 청·적 | **유지** | §3.2 팔레트 그대로 |

기존 리브랜딩 자산(`dash_token_frame_imagegen_v2`, 활주방울 다이얼, 귀문
키아트)이 이미 **놋쇠 금 `#c9973f`~`#e8c66a` + 옻칠 흑갈 + 단청 적/청**
팔레트를 쓰므로 팔레트 변경은 없다. 바뀌는 것은 **문양 어휘뿐**이다.

---

## 3. 레퍼런스 실측 (원본 픽셀 기준)

### 3.1 지오메트리

보드 bbox = **x 448..1724, y 169..524 → 1277 x 356, 종횡비 3.587**.
아래 비율은 모두 이 bbox 기준(0~1). **에셋 A/B 구도와 런타임 레이아웃은 이
비율표를 단일 소스로 삼는다.**

| 요소 | 원본 px | bbox 상대 |
|---|---|---|
| 보드 전체 | 1277 x 356 | 1.000 x 1.000 (aspect 3.587) |
| 좌측 외곽 크롬(피니얼+머리초 띠+프레임) | x 448..618 | 0.000 ~ 0.133 |
| **좌 패널 내부** | x 618..987 (370w) | **0.133 ~ 0.422** |
| 중앙 오너먼트 컬럼 | x 987..1185 (198w) | 0.422 ~ 0.577 |
| **우 패널 내부** | x 1185..1553 (369w) | **0.577 ~ 0.865** |
| 우측 외곽 크롬 | x 1553..1724 | 0.865 ~ 1.000 |
| 피니얼 최상단 | y 169 | 0.000 (상단 레일보다 위로 돌출) |
| 상단 레일 | y 190..238 | 0.059 ~ 0.194 |
| **패널 내부 세로** | y 249..450 (202h) | **0.225 ~ 0.789** |
| 하단 레일 | y 460..524 | 0.817 ~ 1.000 |

숫자 실측 (패널 내부 370x202 기준):

| 항목 | 값 |
|---|---|
| `3` bbox | 118 x 159 px |
| `5` bbox | 139 x 183 px |
| 숫자 캡 높이 / 패널 내부 높이 | **0.79 ~ 0.90** → 채택값 **0.88** |
| 숫자 폭 / 높이 | **≈ 0.74** |
| 숫자 중심 | 패널 내부 rect 중심 |

⚠️ 레퍼런스는 글리프마다 높이가 다르다(`3`=0.787, `5`=0.906). 아틀라스는 **모든
글리프가 같은 캡 높이**를 공유하므로 실측 범위의 **상단**을 써야 레퍼런스의 시각
무게가 재현된다 → **0.88 채택**(초판 0.80은 `3` 기준이라 과소).

2자리(듀스 상한 10) 검산 — v2 아트 실측 베이(0.2815 x 0.5427) 기준 @212x59:
숫자 캡 28.2 → 자당 폭 20.9, 자간 3.1 → 총 44.8 ≤ 베이폭 59.5 x 0.88 = 52.4.
**통과.** (0.80/0.90도 전부 통과 — 0.90은 총폭 45.8)

### 3.2 팔레트 (실측 hex)

| 역할 | hex | 비고 |
|---|---|---|
| 금 하이라이트 | `#f2cd71` | 피니얼·회문 최명부 → **에셋 B의 주 화소** |
| 금 중간톤 | `#c9973f`~`#e8c66a` | 기존 활주방울 팔레트와 공유 |
| 옻칠 목재 | `#1c1b20` / `#1b1617` | 상단 레일 / 하단 레일 |
| 패널 바탕 | `#0f1015` ~ `#101015` | 먹빛 남색 |
| 단청 청록(군청계) | `#185f6c` | 머리초 띠 |
| 단청 주(朱) | `#98270a` | 머리초 띠 · 오방색 술 주조색 |
| 청 숫자 코어 | `#ffffff` | 완전 포화 코어 |
| 청 숫자 몸통 | `#90e0f0` ~ `#d0f0f0` | |
| 적 숫자 몸통 | `#f0b0b0` ~ `#f0d0d0` | |
| 적 숫자 채도 엣지 | `#ed4c4c` / 심부 `#802020` | |

---

## 4. 현행 구조 실측 (2026-08-06)

### 4.1 소유 체인

```
stage1_pillar_hud_scene_drawer.gd        ← ⚠️ stage1~8 전 스테이지 공유 래퍼
  └ stage1_top_mini_scoreboard_scene_drawer.gd
      └ scoreboard_renderer.gd  draw_top_mini()
          ├ scoreboard_top_mini_retained_host.gd   (리테인드 자식 Node2D)
          └ scoreboard_top_mini_renderer.gd        (박스 rect 산출 + 듀스 분기)
              ├ scoreboard_top_mini_normal_renderer.gd
              │   ├ scoreboard_top_mini_normal_chrome_renderer.gd
              │   │   └ scoreboard_top_mini_normal_decoration_renderer.gd (핍/스파클)
              │   └ scoreboard_top_mini_text_renderer.gd  (7세그먼트 숫자·콜론)
              └ scoreboard_top_mini_deuce_renderer.gd
                  ├ scoreboard_top_mini_deuce_effect_renderer.gd
                  ├ scoreboard_top_mini_deuce_ember_renderer.gd
                  └ scoreboard_top_mini_text_renderer.gd  (공유)
```

⚠️ **전 스테이지 공유**다. `stage1_*` 이름에 속지 말 것 — stage2~8의
`*_pillar_scene_drawer.gd`가 전부 `stage1_pillar_hud_scene_drawer`를 재사용한다
(grep 확인: stage1/2/3/4/5/5_hongryun/6/7/8). 리스킨은 8개 스테이지에 동시 반영된다.

### 4.2 박스 지오메트리 (`scoreboard_top_mini_renderer.gd:25-36`)

```gdscript
if canvas == null or game_offset.y < 20.0: return          # 밴드 20px 미만이면 숨김
scale_factor = game_size.x / gameplay_width                 # gameplay_width = 760
box_width  = max(96.0, floor(146.0 * scale_factor))
box_height = max(30.0, floor(38.0  * scale_factor))
box_rect.x = game_offset.x + (game_size.x - box_width) * 0.5
box_rect.y = max(2.0, (game_offset.y - box_height) * 0.5)   # 상단 레터박스 밴드 중앙
```

`game_offset` / `game_size`는 `battle_view_layout.build_game_layout()` 산출
(`GAME_RENDER_MARGIN_Y_RATIO = 0.065`, 최소 30). 실측 대표값:

| 뷰 | render_scale | game_size | 상단 밴드(game_offset.y) | 구 상수(146x38) | **신 상수(147x41)** |
|---|---|---|---|---|---|
| 2020x1246 (기본 창) | 1.448 | 1100 x 1086 | 80 | 211 x 55 | **212 x 59** |
| 3840x2160 (4K 전체화면) | 2.507 | 1905 x 1880 | 140 | 365 x 95 | **366 x 102** |

→ **런타임 실치수는 신 상수 기준 212x59 / 366x102.**

⚠️ **정정 이력 (2026-08-06, rev3)**: 초판은 이 표와 §5.0 예산표를 **구 상수(38)**로
계산해 `211x55` / `366x95`로 적었다. §4.2가 지시하는 `147x41` 변경을 반영하면
세로 치수가 **+7.3%**다. 아트 게이트(가로 비율·최소 획 두께)는 사실상 불변이지만,
숫자 캡 높이 등 세로 파생값은 이 정정본을 쓸 것.

**종횡비 정렬 (필수 변경)**: 현행 `146 x 38` = 3.842, 레퍼런스 3.587.
→ **`147 x 41`(=3.585)로 상수 교체**. 4K에서 높이 41x2.507 = 103 < 밴드 140,
기본 창에서 41x1.448 = 59 < 밴드 80 이므로 안전.

추가로 **밴드 오버플로 클램프를 새로 넣을 것**:
```gdscript
box_height = min(box_height, game_offset.y * 0.86)
box_width  = box_height * BOARD_ASPECT      # 3.585, 단일 상수
```
(현행은 `max(30, ...)` 하한 때문에 밴드 20~30px 구간에서 박스가 플레이필드로
12px 삐져나온다. 절차 드로우일 땐 티가 안 났지만 PNG 프레임에선 눈에 띈다.)

### 4.3 리테인드 호스트 계약 (`scoreboard_top_mini_retained_host.gd`)

정상 상태는 픽셀 불변이므로 전용 자식 `Node2D`에 그리고, **상태 키가 바뀌거나
애니메이션 창일 때만** `queue_redraw()`. 상태 키 단일 소스 =
`scoreboard_renderer._build_top_mini_state_key()`.
`physics_interpolation_mode = OFF` (스폰-글라이드 트랩 준수).

⚠️ **이번 슬라이스에서 이 계약이 깨지기 가장 쉬운 지점 = §8-①.**

### 4.4 상태 채널 (반드시 보존)

| 채널 | 소스 | 현행 표현 |
|---|---|---|
| `player_can_win` | `stakes` (would_score_finish) | 숫자·글로우·테두리 금색화, 베이 림 워밍 |
| `boss_can_win` | `stakes` (is_player_in_danger) | 숫자·글로우 적색화 |
| `sparkle_timer` | 득점 시 0.35s | 밝기 펄스 + 데코 스파클 |
| `deuce_mode` | `MatchScoreState.DEUCE_TRIGGER` | 전용 화염/엠버 렌더러 + `DEUCE!` 라벨 |
| `quality_scale` | LOD | `<0.85`에서 레이어 수 축소 |

---

## 5. 에셋 스펙 (Codex 생성 대상 3장)

### 5.0 실치수 가독 예산 (⚠️ 아트의 1순위 제약)

사용자 확정 제약 **"실치수 212x59에서도 읽히도록 문양은 굵고 단순하게"**를
검증 가능한 수치로 환산한 것이다. **아름다움보다 이 표가 우선한다.**

§3.1 비율표 x 런타임 실치수(§4.2):

| 요소 | @212x59 (기본 창) | @366x102 (4K) |
|---|---|---|
| 보드 전체 | 212 x 59 | 366 x 102 |
| 외곽 크롬(한쪽) | 28 x 59 | 49 x 102 |
| **머리초 띠(한쪽)** | **13 x 33** | 23 x 58 |
| 패널 내부(잠금 기준) | 61 x 33 | 106 x 58 |
| 중앙 오너먼트 컬럼 | 33 x 59 | 57 x 102 |
| **노리개 매듭 메달리온** | **지름 10** | 지름 17 |
| **상단 레일** | 212 x **8.0** | 366 x 13.8 |
| **하단 레일**(회문 브래킷이 사는 곳) | 212 x **10.8** | 366 x 18.7 |
| 숫자 캡 높이(0.88) | 28 | 49 |

**여기서 나오는 강제 규칙:**

1. **소스 최소 획 두께 = 12px** (소스 1176 → 211 축소배율 1/5.57. 화면에서
   2px를 보장하려면 11.1px 필요 → 여유 두어 **12px**). 12px 미만 획은
   기본 창에서 사라진다고 보면 된다.
2. **머리초 띠는 13x31px 안에서 읽혀야 한다** → 세밀한 반복 당초문 **금지**.
   **굵은 연화 1모티프**(또는 연화 1 + 주화 1의 2단)까지. 소스 기준으로 띠는
   74x185px이므로 그 안에 모티프 1~2개.
3. **노리개 매듭은 지름 10px로 읽혀야 한다** → 매듭의 내부 꼬임 디테일은
   버리고 **굵은 실루엣 + 금 하이라이트 1~2획**만.
4. **회문 브래킷은 세로 10px 안에 들어간다** → 굴곡 3~4회, 획 2px가 상한.
   레퍼런스처럼 촘촘한 회문을 그대로 옮기면 기본 창에서 회색 뭉개짐이 된다.
5. **오방색 술은 "절제"가 곧 가독** — 5색을 13px 폭에 나열하면 노이즈다.
   주(朱) 주조 + 청록/황 악센트 2색까지.
6. 판정은 **소스를 보고 하지 않는다.** 소스를 212x59로 축소한 이미지를 놓고
   판정한다(§9.3).

---

세 장 모두 공통:
- 생성은 `#ff00ff` 마젠타 크로마키 → 누끼 (`CLAUDE.md` Character Live2D
  Source Art Backgrounds 규칙과 동일한 이유 — 알파 프린지 검증 가능)
- 알파 코너 4곳 완전 투명, 알파 bbox가 캔버스 엣지에 닿지 않을 것(최소 4px 여백)
- 어두운 배경·밝은 배경 양쪽에서 마젠타 프린지 0 확인
- 업스케일이 필요하면 RGB/알파 분리 처리
  (`.claude/skills/sprite-generation/checklists.md` §0.1 게이트)
- **배치 경로는 `godot/assets/ui/hud/`** (기존 `lingpet_pendulum_shell_imagegen_v1.png`과 동일 트리)

### 5.1 에셋 A — 프레임 크롬 `scoreboard_top_mini_hwangyeok_frame_v1.png`

| 항목 | 값 |
|---|---|
| 소스 해상도 | **1176 x 328** (= 논리 147x41의 8배, 종횡비 3.585 정확) |
| 포함 | 프레임 + 양끝 봉황 피니얼 + **단청 머리초 띠** + 상/하단 레일 + 금 회문 코너 브래킷 + **두 패널 바탕(운문 포함)** + **중앙 오너먼트 컬럼(초각 캡·봉·노리개 매듭·오방색 술·받침)** |
| 패널 개구부 | **불투명하게 칠할 것**(바탕이 에셋에 포함). 숫자는 그 위에 런타임 가산 |
| 밝기 | 평시 상태 기준으로 굽는다. 발광은 에셋 B가 담당하므로 A는 **과하게 빛나지 않게** |

**금지사항**
- 레퍼런스의 **회색 석재 벽을 굽지 말 것** (스테이지별 배경 위에 뜬다).
- 프레임 밖 **외부 글로우/드롭섀도우를 굽지 말 것** (상태에 반응해야 함 → 에셋 B).
- **숫자를 굽지 말 것** (0~10 가변).
- **좌/우 비대칭 금지** — 좌우 미러 대칭이어야 스코어 좌우 교체 시 위화감이 없다.

**추가 QA**
- **런타임 실치수(212x59, 366x102)로 축소한 상태에서** 회문/머리초 문양이 뭉개지지
  않는지 확인. 뭉개지면 §5.0 규칙 1~5에 따라 **문양을 더 굵고 단순하게 재생성**할 것 —
  **런타임 축소 배율을 바꿔서 해결하지 말 것**(레이아웃 계약이 깨진다).
- 축소본에서 **좌우 머리초 띠 / 노리개 매듭 / 회문 브래킷이 각각 형태로 식별되는지**
  하나씩 확인. "뭔가 금색 얼룩이 있다"는 실패다.

### 5.2 에셋 B — 발광 마스크 `scoreboard_top_mini_hwangyeok_glow_v1.png`

| 항목 | 값 |
|---|---|
| 소스 해상도 | **1176 x 328** (A와 픽셀 단위로 정합 — 같은 rect로 겹쳐 그림) |
| 포함 | A에서 **빛나야 할 금속 부위만** 알파로 딴 것: 금 림, 회문 브래킷, 봉황 피니얼, 노리개 매듭 메달리온, 오너먼트 봉/초각 캡, 패널 금테 |
| 제외 | 옻칠 목재, 패널 먹빛 바탕, **단청 머리초 띠(안료 채색이라 금속 아님)**, 오방색 술(섬유) |
| 색 | **밝은 금 단색 계열**(`#f2cd71` 기준, 형태 내 명암 약간 허용). 어두운 화소를 넣지 말 것 |
| 알파 | 발광 강도 프로파일. 최명부 1.0, 가장자리로 감쇠 |

⚠️ **"밝은 화소만"이 강제 조건인 이유**: 이 레이어는 상태색으로 `modulate`한 뒤
A 위에 가산 성격으로 얹힌다. 어두운 화소가 섞이면 더할 빛이 없어 결과가 0이 된다
(`docs/godot_runtime_traps.md` "VFX 리브랜드 발광 예산 트랩 — ADD × 어두운 아트 = 빛 0").

⚠️ **A와 B의 정합이 어긋나면 이중 윤곽으로 보인다.** 같은 소스에서 마스크를
추출할 것(A를 먼저 확정 → 알파 추출/페인트로 B 생성). 독립 생성 금지.

### 5.3 에셋 C — 숫자 아틀라스 `scoreboard_top_mini_hwangyeok_digits_v1.png`

| 항목 | 값 |
|---|---|
| 레이아웃 | **10칸 x 2행**, 셀 정사각 **128 x 128**, 시트 **1280 x 256** |
| 1행 (y 0..127) | `0`~`9` **몸통(body)** — 자형 전체 실루엣 |
| 2행 (y 128..255) | `0`~`9` **코어(core)** — 같은 자형을 안쪽으로 침식한 심지 |
| 색 | **흰색 단색 + 알파만** (런타임 `modulate`로 상태색 전환) |
| 자형 크기 | 셀 내부 캡 높이 ≈ 96px (0.75), 폭/높이 ≈ 0.74, 셀 내 중앙 정렬 |
| 정렬 | 코어 셀은 몸통 셀과 **픽셀 단위로 같은 중심·같은 크기**(같은 rect로 겹쳐 그림) |
| 금지 | 셀별 색 굽기, 글로우 굽기, 셀 엣지 접촉, 행 간 자형 어긋남 |

⚠️ **코어 행은 imagegen으로 따로 그리지 말 것 — 몸통 행에서 결정론적으로 파생한다.**
독립 생성하면 행 간 자형이 미세하게 어긋나 런타임에서 **이중 윤곽**으로 보인다.
파생 절차(오프라인 파이썬, 결정론적 후처리라 AutoSprite/imagegen 규칙과 무관):

```
1) 몸통 행 알파 → 이진화
2) distance transform (내부 거리)
3) 코어 = 내부 거리 >= (해당 글리프 평균 획두께 x 0.30) 인 영역
4) 가장자리 2px 가우시안 페더로 알파 램프
5) 몸통 행과 같은 셀 좌표에 그대로 배치 (재정렬 금지)
```

⚠️ 마찬가지로 **imagegen에 10x2 그리드를 직접 요구하지 말 것.** 셀 경계가
픽셀 정렬되지 않는다. `0`~`9` 자형을 받은 뒤 **Codex가 오프라인에서 셀 정렬 ·
중심 정렬 · 캡 높이 정규화**를 수행한다(결정론적 후처리).

⚠️ **흰색+알파 단색이어야 하는 이유**: 상태색 5종(평시 청/적, 매치포인트 금,
위험 적, 듀스 화염)이 전부 런타임 `Color`다. 색을 구우면 이 채널이 죽는다.

⚠️ **2행(body/core) 구조가 필요한 이유**: 레퍼런스 숫자는 **흰빛 코어 + 청/적
블룸**이다(실측: `3`의 심지 `#ffffff`, 몸통 `#90e0f0`~`#d0f0f0`). 단일 흰색
아틀라스를 청색으로 `modulate`하면 `white x blue = blue`라 **코어까지 청색이
되어 그 특징이 죽는다.**

### 5.4 imagegen 프롬프트 (Claude 확정 문구 — 그대로 사용)

도구 = Gemini MCP (`mcp__gemini__gemini-generate-image`).
장변 **2048 금지** — 세션 히스토리 트랩(다음 요청이 many-image로 실패). `1536` 이하로
뽑고 필요하면 결정론적 업스케일. 반복 편집은 `gemini-start-image-edit` 세션 사용.

**에셋 A 프롬프트**

```
A Korean traditional palace plaque (편액) styled horizontal scoreboard frame,
game HUD asset, orthographic front view, perfectly bilaterally symmetric.

Wide horizontal board with a 3.585:1 aspect ratio. Structure, left to right:
gilt bronze phoenix-tail finial protruding beyond the frame — a dancheong
meoricho band (bold single lotus/red-blossom motif, jade-green and vermilion
mineral pigment) — a deep near-black navy panel bay with very faint ink cloud
motifs and a thin gold meander border — a central vertical ornament column —
a mirrored panel bay — mirrored meoricho band — mirrored phoenix finial.

The central ornament column, top to bottom: a carved palace-plaque scroll
crest cap in gilt bronze, a slender gold rod, a bold Korean norigae knot
medallion, a short restrained obangsaek tassel (vermilion dominant with two
small jade and gold accents only), and a small base bracket.

Top and bottom rails are black lacquered wood with brass rims; four bold gold
meander corner brackets on the bottom rail.

CRITICAL — this asset is displayed as small as 212x59 pixels. Every motif must
read at that size: use BOLD, SIMPLE, WIDELY-SPACED ornament. Minimum stroke
width 12 pixels at this canvas resolution. No fine filigree, no dense scrollwork,
no hairline engraving, no tiny repeated patterns.

Palette: brass gold #c9973f to #e8c66a with #f2cd71 highlights, black-brown
lacquer #1c1b20, panel field #0f1015, jade #185f6c, vermilion #98270a.

Background: perfectly flat solid magenta #ff00ff, filling the entire canvas
edge to edge. No wall, no stone, no shadow, no vignette, no gradient, no glow
outside the frame. No numbers, no text, no letters, no characters of any kind.
Even frontal lighting. Sharp, clean, game-ready.
```

권장 캔버스 `1536 x 428` (3.587) → 누끼 후 **1176 x 328로 정규화**.

**에셋 C 프롬프트**

```
Ten glowing numerals 0 1 2 3 4 5 6 7 8 9, arranged in a single evenly spaced
horizontal row, all pure white, on a perfectly flat solid magenta #ff00ff
background.

Style: soft rounded brush-drawn numerals with generous even stroke weight —
warm, hand-formed, slightly humanist, NOT a seven-segment LCD, NOT a pixel
font, NOT a sharp geometric sans. Each numeral is a solid filled white shape
with a clean silhouette.

All ten numerals share exactly the same cap height and the same stroke weight.
Uniform baseline. Generous spacing so no two numerals touch. Wide empty margin
around the whole row.

No color, no gradient, no glow, no bloom, no outline, no shadow, no texture,
no background elements, no decorations.
```

권장 캔버스 `1536 x 256` → Codex가 오프라인에서 자형 10개를 128x128 셀로 정렬 →
몸통 행 완성 → §5.3 절차로 코어 행 파생 → `1280 x 256` 최종 시트.

**에셋 B는 프롬프트가 없다** — A 확정본에서 금속 부위를 알파 추출/페인트로
파생한다(§5.2). 독립 생성 금지.

---

## 6. 런타임 배선 계약

### 6.1 텍스처 경로 상수 + 로더/프리웜 (⚠️ 여기부터 시작할 것)

경로 상수는 **단일 소스**, 스펙과 로더가 그 상수를 읽어야 한다
(기존 `DASH_TOKEN_FRAME_TEXTURE_PATH` 패턴과 동일).

1. `battle_core_texture_paths.gd`에 상수 3개 추가
   (`..._SCOREBOARD_TOP_MINI_FRAME_...` / `..._GLOW_...` / `..._DIGITS_...`).
2. `battle_resources.gd` 텍스처 스펙에 등록 (그 상수를 읽어서).
3. `battle_pso_prewarmer.gd` 프리웜 목록에 등록.
4. 소비는 non-instantiating peek 유지 — `_draw` 안에서 lazy load 금지
   (**핫패스 레이지 초기화 트랩**).

### 6.2 드로우 순서

```
1) 프레임      : A, box_rect 전체, modulate = 흰색 x 스파클 밝기 펄스
2) 발광        : B, box_rect 전체, modulate = 상태색, 저알파 다중 패스
                 (평시 = 약, 매치포인트 = 금 강, 위험 = 적 강, 듀스 = 화염 강)
3) 외부 글로우 : B, box_rect.grow(+), 상태색, 더 낮은 알파 1~2패스 (LOD 0패스)
4) 숫자 글로우 : C 몸통 행, digit_rect.grow(+), 상태색, 저알파 2~3패스 (LOD 1패스)
5) 숫자 몸통   : C 몸통 행, digit_rect, 상태색, 알파 1.0
6) 숫자 코어   : C 코어 행, digit_rect, 흰색 고정, 알파 0.85~1.0(펄스 변조)
7) 스파클      : 기존 decoration_renderer (유지)
8) 듀스 화염   : 기존 deuce_effect/ember_renderer를 프레임 위에, 패널 내부 클립
```

코어 셀만 흰색 고정이므로 상태색이 금/적/화염으로 바뀌어도 심지는 항상 흰빛으로
탄다 — 레퍼런스와 동일한 읽기.

⚠️ 듀스 경로만 예외: 현행 `DEUCE_DEFAULT_DIGIT_COLOR`가 이미 거의 흰색
(`255,255,230`)이라 코어/몸통 대비가 사라진다. 듀스에서는 몸통을 화염 주황으로
낮추고 코어를 흰색으로 유지해 대비를 만들 것(§10-C 결정에 종속).

### 6.3 렌더러 변경

| 파일 | 변경 |
|---|---|
| `scoreboard_top_mini_renderer.gd` | `BOARD_ASPECT := 3.585` 상수화, 박스 147x41 + 밴드 클램프(§4.2) |
| `scoreboard_top_mini_normal_chrome_renderer.gd` | 절차적 밴드/보더/베이/핍 드로우 **제거** → A/B 텍스처 드로우로 교체 |
| `scoreboard_top_mini_normal_renderer.gd` | 레이아웃을 §3.1 비율표에서 산출. `draw_segment_colon` 호출 **제거**(중앙 오너먼트가 대체) |
| **신규** `scoreboard_top_mini_digit_atlas_renderer.gd` | C 셀 → `draw_texture_rect_region()`, 몸통/코어/글로우 패스 |
| `scoreboard_top_mini_text_renderer.gd` | 7세그먼트 경로는 **폴백으로 존치**(텍스처 미준비 프레임용). 삭제 금지 |
| `scoreboard_top_mini_normal_decoration_renderer.gd` | 스파클만 유지, 절차 핍은 제거(A에 구워짐) |
| `scoreboard_top_mini_deuce_renderer.gd` | A/B 공유 + 기존 화염/엠버 오버레이 유지. `draw_segment_number` → 아틀라스 렌더러로 교체 |

### 6.4 텍스처 드로우 API (⚠️ 필수)

**`draw_texture_rect()` / `draw_texture_rect_region()`을 쓸 것** (픽셀 rect를
받으므로 안전).

`draw_polygon(points, colors, uvs, texture)`는 **정규화 [0,1] UV**를 요구해서
아틀라스 `source_rect` 픽셀값을 그대로 넣으면 쿼드 전체가 **무가시**가 된다
(에러 없음, 픽셀 QA로만 잡힘 — `docs/godot_runtime_traps.md`
"draw_polygon Un-Normalized UV Invisible-Quad Trap", 재발 2회).

**`TextureRect` 사용 금지** — 이 호스트는 `Node2D._draw()` 즉시 드로우이며,
별건으로 `TextureRect` min-size 클램프 트랩도 있다.

### 6.5 발광 레이어의 블렌드 모드 (⚠️ 트랩)

에셋 B는 **ADD 블렌드가 이상적**이지만, **immediate `_draw()` 안에서
`canvas.material`을 스왑하는 것은 no-op**이다(머터리얼은 CanvasItem 단위 속성 —
`docs/godot_runtime_traps.md` "바닥밀착 패들 지면 VFX 트랩" 동반 발견).
`status` dict에 `blend_mode:"add"`를 실어 스모크를 GREEN으로 만들면 **화면은
MIX인 거짓 계약**이 된다.

따라서:
- **1차(기본)**: ADD 없이 **밝은 금색 저알파 다중 패스**로 근사. 즉시 드로우
  그대로라 리테인드 게이팅·드로우 순서에 영향 없음.
- **2차(픽셀 QA에서 부족할 때만)**: 리테인드 호스트의 **자식 `Sprite2D` +
  `CanvasItemMaterial(BLEND_MODE_ADD)`** 로 승격. 이 경우 자식은 별도
  CanvasItem이므로 **호스트의 redraw 게이팅과 별개로 살아 있다** — 상태 전이 시
  자식의 `modulate`/`visible`도 같이 갱신되는지 반드시 확인할 것.

### 6.6 상태 키 확장 (⚠️ 조용한 스테일 픽셀 방지)

`scoreboard_renderer._build_top_mini_state_key()`에 **텍스처 준비 여부 bool**을
추가할 것. 근거는 §8-①.

---

## 7. 성능

현행 실측: `stage1.pillar.top_mini_scoreboard` ~0.37ms/frame (2026-07-23 S2
라이브 triage) → 리테인드 호스트 도입으로 정상 상태 재발행은 이미 제거됨.

리스킨 후 정상 상태 드로우 = 텍스처 A 1회 + B 2~3회 + 숫자 4~8회 →
**현행 ~50 프리미티브보다 적다**. 리테인드 게이팅이 유지되는 한 회귀 없음.

VRAM: 1176x328 x 2장 + 1280x256 x 1장 ≈ 3.4MB (RGBA8 기준, 밉맵 별도).

⚠️ **프리웜 미등재 시 스테이지 진입 프레임에 콜드 로드가 얹힌다**
(S6 진입 히치 선례 ~180ms). §6.1 3번을 건너뛰지 말 것.

---

## 8. 함정 체크리스트 (이 슬라이스에 실제로 걸리는 것만)

**① 리테인드 호스트 x 텍스처 지연 로드 = 영구 스테일 픽셀 (최우선)**
호스트는 상태 키가 안 바뀌면 절대 재드로우하지 않는다. 텍스처가 아직 안
올라온 첫 프레임에 폴백(7세그먼트)을 그리고 나면, 그 뒤 텍스처가 준비돼도
점수가 바뀌기 전까지 **영원히 폴백 화면**이 남는다.
→ 상태 키에 `texture_ready: bool`을 넣어라 (§6.6).
(`docs/godot_runtime_traps.md` "Lazy Applied-Key Re-Apply Trap")

**② 예약된-미존재 에셋 per-frame re-stat**
리소스 로더는 **성공만** 캐시한다. 아직 생성 안 된 PNG 경로를 per-frame 드로우
경로에 배선하면 매 프레임 파일시스템을 re-stat하고, 경고 dedup 때문에 조용하다.
→ **아트와 배선을 같은 슬라이스에 랜딩**하고 `FileAccess.file_exists` 어서트를
같이 넣어라. 아트 전이라면 절대 경로를 심지 말 것.

**③ `draw_polygon` UV 정규화** — §6.4. 아틀라스 셀은
`draw_texture_rect_region()`으로.

**④ immediate `_draw()`의 material 스왑 = no-op** — §6.5.
`blend_mode` 계약을 status dict로만 주장하지 말 것(거짓 계약).

**⑤ 발광 마스크에 어두운 화소 = 빛 0** — §5.2.

**⑥ 반쪽 랜딩 금지**
"프레임만 먼저, 숫자는 다음에"로 나누면 새 프레임 개구부에 7세그먼트 숫자가
얹혀 자형이 충돌한다. **A + B + C는 한 슬라이스.**

**⑦ 듀스 경로 누락**
`is_deuce`면 완전히 다른 렌더러가 돈다. 일반 경로만 고치면 듀스에서 **구
디자인이 그대로 튀어나온다**. 7점제에서 듀스 진입선은
`MatchScoreState.DEUCE_TRIGGER` (리터럴 4/5 금지 — 파생 임계값 리터럴 트랩).

**⑧ 콜론 제거의 연쇄**
`COLON_NORMAL_COLOR` / `_get_colon_glow_color()` / `draw_segment_colon`은
스파클·스테이크 강도를 함께 태우고 있다. 제거 시 그 강도 채널이 어디로 가는지
명시할 것(중앙 오너먼트 = 에셋 B의 매듭 부위 글로우로 이관 권장).

**⑨ 스모크 임의 프로퍼티 대입 = 공허 GREEN**
typed 객체에 미선언 프로퍼티를 대입하면 **그 레그 함수만** 조용히 중단되고
러너는 `ok`를 찍는다. 판정은 반드시 표준 러너 `run_smoke_tests.ps1` 관통.

---

## 9. 검증

### 9.1 기존 씰 (GREEN 유지 필수)
- `godot/tests/scoreboard_top_mini_retained_host_smoke.gd`
- `godot/tests/scoreboard_top_mini_stakes_director_smoke.gd`
- `godot/tests/stage1_dalji_commando_hud_layout_smoke.gd`

### 9.2 신규 씰 (최소 4종)
1. **`texture_ready` 상태 키 씰** — 텍스처 미준비 상태 키와 준비 상태 키가
   **달라야** 한다. 미준비 → 준비 전이에서 `redraw_request_count`가 증가하는지
   단언. (**반증**: 키에서 `texture_ready`를 빼면 RED가 떠야 함.)
2. **박스 지오메트리 씰** — 종횡비 3.585 ±0.01, 그리고 `game_offset.y`가 작은
   밴드에서 `box_rect.end.y <= game_offset.y`(플레이필드 침범 0). 픽스처는
   **좁은 밴드**로 잡을 것(넉넉한 밴드는 클램프를 못 태워 변별력 0).
3. **아틀라스 셀 매핑 씰** — 점수 `0`~`10` 각각에 대해 `source_rect`가 올바른
   셀을 가리키고(몸통 행 y=0, 코어 행 y=128), 2자리 총폭이 패널 내부 0.88배
   이내. **코어 rect == 몸통 rect** 단언 포함(어긋나면 이중 윤곽).
4. **코어 흰색 고정 씰** — 상태색을 청/금/적/듀스로 바꿔 가며 코어 패스의
   `Color`가 항상 흰색인지 단언. (**반증**: 코어 패스를 상태색으로 바꾸면 RED.)

### 9.3 픽셀 QA (구조 씰로 대체 불가)
- **축소본 게이트 (아트 승인 선결 조건, 인게임 전에 통과할 것)** — 에셋 A를
  **212x59로 축소한 PNG**를 만들어 놓고 판정한다. 소스 원본을 보고 승인하지
  말 것. 통과 기준: 좌우 **머리초 띠**, **노리개 매듭**, **회문 브래킷**,
  **봉황 피니얼**이 각각 *형태로* 식별될 것. "금색 얼룩이 있다"는 실패 →
  §5.0 규칙 1~5로 재생성.
- 스테이지 1 / 5 / 7 각 1판 진입 — 밝은 배경·어두운 배경·붉은 배경 위에서
  프레임 알파 프린지 확인.
- 기본 창(212x59)과 4K 전체화면(366x102) 양쪽에서 회문/머리초 가독.
- **A/B 정합** — 발광이 프레임 금속과 정확히 겹치는지(이중 윤곽 0).
- **발광이 실제로 보이는지** — 강한 임계 픽셀 카운트로 판정할 것.
  약한 임계는 버그와 정상이 같은 값을 낸다(리브랜드 발광 예산 트랩).
- 매치포인트 상태(플레이어/보스 각각), 득점 스파클, **듀스 진입** 각 1회 육안.
- 점수 `10` 표시(2자리) 오버플로 확인.
- **최종 보완본 하한 기록(2026-08-07)** — C의 평균 소스 획은 22.0px,
  기본 창 212x59에서 런타임 실획은 **6.5px**다. 현 크기에서는 가독 통과지만
  추가 축소 시 가장 먼저 붕괴할 예산이므로, 숫자 아틀라스 재제작과 212x59
  이하의 새 축소본 승인 없이 보드 크기를 더 줄이지 말 것.

---

## 10. 결정 — **3건 전부 확정 (2026-08-06 사용자)**

**A. 리브랜딩 정합 = 한국화 대안 확정.** §2.2 치환표 적용.
노리개 매듭 + 절제된 오방색 술 / 단청 머리초(연화·주화문) / 궁궐 현판식 초각 캡.
봉황 피니얼 + 놋쇠·옻칠·청적 팔레트 유지. **문양은 굵고 단순 → §5.0 수치 게이트.**

**B. 콜론 제거 확정.** 중앙 오너먼트 컬럼이 대체. 콜론이 태우던 스파클/스테이크
강도 채널은 **에셋 B의 노리개 매듭 부위 글로우**로 이관(§8-⑧).

**C. 듀스 = 기존 화염/엠버 오버레이 재사용 확정.** 듀스 전용 프레임 변형 PNG는
2차 슬라이스에서 재검토(이번 슬라이스 스코프 밖).

→ **미해결 결정 없음. §5.1부터 착수 가능.**

---

## 11. 스코프 밖

- 스테이지별 편액 변형(스테이지 테마색 프레임) — 별도 슬라이스.
- 하단 통합 HUD / 필러 크롬 리스킨 — 별도 트랙.
- 점수 룰 변경, 듀스 사다리 튜닝 — 본 문서는 **표시 전용**.
- 유저-대면 문구/다국어 — 미니 전광판에는 텍스트 카피가 없다(듀스 `DEUCE!`
  라벨 제외; 그 라벨 리브랜딩은 별건).
