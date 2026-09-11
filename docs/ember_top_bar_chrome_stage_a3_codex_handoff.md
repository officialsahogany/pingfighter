# 지시문 A-3 상단 띠 크롬 — c05 기하 + c04 재질, 팔레트 고정 (Codex, 배치 5 A-3)

발행: 관제탑 2026-09-11. 대상 브랜치 `codex/ember-top-bar-chrome-20260911` @ `ba9389a8c`(A-2 후보 c04·c05).
**판정: c04 재질 채택, c05 기하 채택, 둘 다 수락 아님.** 같은 트리·같은 브랜치에 이어 작업. B 미시작 유지.

## 관제탑 판정

- c05 는 기하 4/5 통과(띠/판 1.000 · 돌출 0.106 · 명판 1.082 · 홈 0.711 · 1080p 57.5px). 판 w/h 3.352 만 미달인데 이건 허용한다(아래).
  그러나 **몸체가 진사 빨강** — 프롬프트의 "cinnabar knot accents" 가 몸체 색으로 새었다. 빨간 몸체 위 빨간 보스 불꽃은 대비가 죽고,
  레퍼런스·기존 HUD(어두운 칠기 + 금)와도 어긋난다. **기각.**
- c04 는 재질·색이 정답(흑갈 칠기, 금 필리그리, 붉은 매듭 끈만 빨강, 옥 점). 기하 4/5 미달. **기각.**
- **판 w/h 허용 범위를 3.3~3.7 로 넓힌다.** 런타임이 판을 높이에 맞추고 숫자창은 텍스처 자체 측정 rect 를 쓰면 6% 폭 차이는 보이지 않는다.

## 재생성 제약

A-2 의 기하 제약(H 기준 비율 전부)을 **그대로 유지**하고, 아래 팔레트 절을 추가한다.

**팔레트 (위반 시 즉시 기각):**
- 띠 몸체·명판 몸체·판 몸체·홈 안쪽 = **거의 검은 어두운 칠기**(흑갈~흑적, 대략 #1a1410 ~ #2a1c14 범위). 빨강 몸체 금지. 밝은 나무색 금지.
- 금(황동~금박) = 테두리 필리그리·구분선·기둥·모서리 장식에만.
- 진사 빨강 = **매듭 끈과 작은 매듭 장식에만.** 판·명판·띠 면에는 빨강을 칠하지 않는다. 빨강이 전체 면적의 5% 를 넘으면 기각.
- 옥(청록) = 작은 점 장식 4~8개.
- 홈 안쪽과 숫자창은 균일한 어두운 면(문양·하이라이트 없음).

**프롬프트(관제탑 작성):**

```text
Create one wide, single-piece top HUD bar for the game 환격전 on a perfectly flat solid #00ff00 chroma-key background for background removal.

Palette, strictly: the entire bar body, both plaques, the central panel and all recessed channels are near-black dark lacquer (deep blackish brown, like aged black lacquerware). Aged gold appears only as thin filigree borders, dividers, posts and corner ornaments. Cinnabar red appears only on knotted cords and small knot ornaments at the joints, never as a panel or body color. A few small jade studs. No red panels, no red bar body, no light wood.

Style: Korean maedeup knot tradition, restrained, elegant. One continuous horizontal bar of a single constant height H. Original to 환격전, no dragons, no Chinese palace motifs, no Diablo, no neon.

Strict proportions on the bar body:
- Constant height H from end to end. Nothing hangs below the bottom edge.
- Central scoreboard panel: height H, width 3.6 H, two recessed uniform dark number windows each about 38 percent of the panel width, separated by a slim gold post.
- A small bell-and-knot ornament may rise above the panel top edge by at most 0.15 H. Nothing else rises above the bar.
- Left and right plaques: each 1.1 times the panel width, height H. Left plaque: recessed uniform dark well with one thin vertical gold divider at center. Right plaque: abstract gold talisman line motif, no legible characters.
- Between each plaque and the panel: a long recessed dark channel at least 0.5 H tall with a uniform dark lacquer interior and only a thin gold filigree border; the interior stays empty for flames drawn later. Red knotted cord and gold chain-ring joints connect channel to plaque and to panel, staying inside height H.
- The channels are simple repeating patterns that can be stretched horizontally.

No text, no numbers, no icons, no flames, no coins, no characters, no gameplay, no watermark, no cast shadow, no floor plane. Generous empty margin around the bar. Background exactly flat #00ff00 with no gradient. Do not use #00ff00 inside the bar.
```

## 산출

후보 2장(c06, c07) → 누끼 → 측정표(A-2 판정값 5개 + 1080p 환산) + **팔레트 판정값 2개 추가**:
- 몸체 대표색: 홈 안쪽·명판 홈·판 창 각각의 중앙 32x32 평균 RGB 와 휘도(목표 휘도 ≤ 45/255).
- 빨강 면적 비율: 알파 영역 중 `r > 140 and r > g*1.8 and r > b*1.8` 픽셀 비율(목표 ≤ 5%).
검정·밝은 비교판, 64px 축소 실루엣. 보고 후 **멈춘다.** B 미시작.

## 범위 밖

런타임·임포트·배선(B), 필러 벽, 하단 HUD.
