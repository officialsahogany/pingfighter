# 지시문 A-2 상단 띠 크롬 재생성 — c03 방향 채택, 기하 재작업 (Codex, 배치 5 A-2)

발행: 관제탑 2026-09-11. 대상 브랜치 `codex/ember-top-bar-chrome-20260911` @ `01c066670`(A 후보 3장).
**판정: c03 방향 채택. 세 후보 모두 수락 아님.** 같은 트리·같은 브랜치에 이어 작업한다. B 미시작 유지.

## 관제탑 아트 판정

- **c03 채택 사유**: 붉은 매듭 끈·사슬 고리·옥 점·금 필리그리 = 레퍼런스의 한국 매듭 언어. 불씨 홈이 비어 있음. 술이 띠 아래로 안 늘어짐.
- **c01 기각**: 용머리(중국풍 이탈), 아래로 늘어진 술, 홈 질감 과밀. **c02 기각**: 홈 안까지 금속 문양이 차서 불꽃이 묻힘.
- c03 을 그대로 못 받는 이유는 **레터박스 기하**다. 아래 계산을 프롬프트 제약으로 옮긴다.

## 기하 계산 (측정표 기준, 1080p)

레터박스 64px. 게임 미니판(`box_rect`) 52px 높이 × 186px 폭(3.585:1).
c03 판 몸체 421×131. 판 높이를 52px 로 맞추면 배율 0.397 → 판 폭 167px(부족), **띠 전체 높이 204×0.397 = 81px** → 레터박스 초과.
원인 = 위 장식 돌출 71px = 판 높이의 54%. 레퍼런스 방울은 약 20%. 홈 높이 51/204 = 25% 로 얕음.

## 재생성 제약 (프롬프트에 그대로 반영)

1. **판 몸체 3.6:1**(두 숫자창 + 가운데 기둥). 창 2개는 각각 판 폭의 약 38%.
2. **띠 몸체 높이 = 판 몸체 높이.** 한 높이로 이어진다. 판이 띠보다 높지 않다(계단 없음).
3. **위 장식(방울/매듭)은 판 높이의 15% 이하**로만 위로 솟는다. **아래로는 아무것도 안 나온다**(술·고리·매듭 전부 띠 안).
4. **명판 폭 = 판 폭 × 1.1**, 높이는 띠 몸체와 같다. 좌 = 어두운 홈 + 세로 구분선 1개, 우 = 부적 문양.
5. **홈 높이 ≥ 띠 높이의 50%**, 안쪽은 균일한 어두운 칠기면(문양 없음). 테두리 필리그리만 얇게.
6. c03 의 재질·색(칠기 흑갈, 금박, 진사 매듭 끈, 옥 점, 사슬 고리) 유지. 용·짐승 얼굴 금지.
7. 소스 폭 약 2048, 상하좌우 여백 넉넉히(알파 bbox 가 가장자리에서 60px 이상). 배경 완전 평탄 `#00ff00`.
   도구가 정확한 녹색을 못 내면(A 에서 (22,241,17) 관측) 그대로 두고 `chroma_key.py --key green` 으로 처리, 보고에 실측값 기록.

**프롬프트(관제탑 작성):**

```text
Create one wide, single-piece top HUD bar for the game 환격전 on a perfectly flat solid #00ff00 chroma-key background for background removal.

Material and style: dark lacquer body, thin aged-gold filigree edges, cinnabar-red knotted cord accents and chain-ring joints in the Korean maedeup knot tradition, a few small jade studs, restrained highlights. One continuous horizontal bar of a single constant height, not separate panels. Original to 환격전, not Chinese dragon motifs, not Diablo, no neon, no sci-fi.

Strict proportions, measured on the bar body:
- The bar body is one constant height H from end to end. Nothing hangs below the bottom edge.
- The central scoreboard panel has the same height H and is 3.6 times as wide as H. Inside it are two recessed dark rectangular number windows, each about 38 percent of the panel width, separated by a slim gold post.
- A small bell-and-knot ornament may rise above the panel top edge by at most 0.15 H. No other element rises above the bar.
- Left and right plaques are each 1.1 times the panel width and exactly height H. The left plaque has a recessed uniform dark well with one thin vertical gold divider at its center. The right plaque has an abstract talisman motif with no legible characters.
- Between each plaque and the panel runs a long recessed dark channel whose height is at least 0.5 H, with a uniform dark lacquer interior and only a thin filigree border. The channel interior is empty: small flames will be drawn there later. Knotted cord or chain-ring joints connect the channel to the plaque and to the panel, staying inside height H.
- The two channels must be simple repeating patterns so they can be stretched horizontally.

No text, no numbers, no icons, no flames, no coins, no characters, no gameplay, no watermark, no cast shadow, no floor plane. Generous empty margin around the whole bar. Background exactly flat #00ff00 with no gradient. Do not use #00ff00 inside the bar.
```

## 산출

후보 2장(c04, c05) → 누끼 → `images/ui/hud/top_bar_chrome_imagegen_c0N_{source,alpha,anchors}.png`.
측정표는 A 와 같은 항목 + 다음 **판정값 3개를 표 첫 줄에**:
- `판 몸체 w/h`(목표 3.5~3.7), `띠 몸체 h / 판 몸체 h`(목표 1.00~1.10), `위 돌출 / 판 몸체 h`(목표 ≤ 0.15),
- `명판 몸체 w / 판 몸체 w`(목표 1.0~1.2), `홈 h / 띠 몸체 h`(목표 ≥ 0.50).
- **1080p 환산**: 판 높이 52px 로 맞췻을 때 띠 전체 높이(px)와 판 폭(px). 띠 전체 ≤ 64px 이어야 통과.

검정·밝은 배경 비교판, 후보별 64px 축소 실루엣. 관제탑에 보고하고 **멈춘다.** B 미시작.

## 범위 밖

런타임·임포트·배선(B), 필러 벽, 하단 HUD.
