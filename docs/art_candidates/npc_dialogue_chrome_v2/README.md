APPROVED_PROMOTED_RUNTIME_WIRED

# NPC 대화창 v2 — 족자 크롬 C01 아트 검토

상태: **C01 승인·생산 배선 완료 / review_pending**. [핸드오프 6절](../../npc_dialogue_chrome_v2_scroll_codex_handoff.md)의 관제탑 승인에 따라 PNG 5개를 바이트 그대로 승격했다. 런타임·씰·Vulkan 결과와 잔여 기준선 실패는 [배선 보고서](../../npc_dialogue_chrome_v2_scroll_codex_report.md)에 기록한다. 착지는 관제탑 담당이다.

- 기준선: `fb049ab2b46fb6c29c9d021d1f89510e139233c0` (작업 시작 당시 최신 HEAD, 사용자 지정 `fb049ab2b`).
- 브랜치: `codex/npc-dialogue-v2-art-20260914`.
- 격리 트리: `D:/codex_tmp/bosspong_npc_dialogue_v2_art_20260914`.
- 후속 배선 기준선: `83f67fd22d8df4aebb3745dd95062fae201f416a`. 공용 상태·카탈로그·드로어, 테스트·QA, 생산 PNG 5개를 같은 격리 브랜치에서 갱신했다. 본 트리 편집·통합·푸시 없음.
- 생성: **built-in image_gen**, 판 1회 생성 + 3회 수정, 명판·표식 각각 1회. 최종 판은 `source/panel_raw_04.png`. FLUX/API fallback 없음. [전체 프롬프트](prompts.md).
- 정본: [사용자 목업](references/mockup_2026_09_14.png), 1672×941 RGB. SHA-256 `1914b613dab41511cb2702a7790abd98ea1b1cb0d60313951e2fb39046140432` 일치.

## 먼저 볼 합성

![2020×1246 검토 합성](qa/sanjeok_dialogue_2020x1246.png)

[760×750 대사](qa/sanjeok_dialogue_760x750.png) · [독백](qa/sanjeok_monologue_760x750.png) · [타이핑](qa/sanjeok_typing_760x750.png) · [한글 14자](qa/sanjeok_long_name_760x750.png) · [1440×900](qa/sanjeok_dialogue_1440x900.png) · [2020×1246](qa/sanjeok_dialogue_2020x1246.png)

합성은 **오프라인 검수 이미지**다. 기준선의 실제 산적 배경·초상·대사와 저장소의 NanumSquareB.ttf를 사용했다. 4개 참조 파일의 SHA가 기준선 Git blob/LFS oid와 같음을 자동 검사한다. Godot의 ThemeDB fallback 폰트 선택, 실제 배선, 실제 Vulkan 렌더를 증명하지 않는다. 독백은 명판 0, 타이핑은 표식 0인 별도 레이어 합성이다. 14자는 760 기준 10px까지 줄여 실측 콘텐츠 창에 들어간다.

검토 합성의 본체 rect는 760에서 (48,520,664,170), 와이드는 가로 잉여 폭/2를 한쪽 200 base px로 제한했다. 좌우 캡은 균일 배율, 중앙만 가로 변형한다. 본문을 메달리온·좌하 구름·산수와 겹치지 않도록 안쪽으로 배치했다. 이 절은 아트 단계의 오프라인 합성 기록이다. 승인 후 실제 생산 배선은 배선 보고서의 Vulkan 캡처를 기준으로 확인한다.

## 실측

좌표: rect는 `x,y,width,height`; alpha bbox는 우·하단 exclusive `x0,y0,x1,y1`.

| 층 | 크기 | alpha bbox | SHA-256 |
|---|---|---|---|
| panel | 2016×635 | 16, 16, 2000, 619 | `89c4a0c4aec4eae4bbde1680afa84eeb1cb51fa8dcd391572850a9b7fc3961db` |
| nameplate | 768×131 | 16, 16, 752, 115 | `78bf83a1548d784d3f70c1bd09fe835e9749910b17dca8ccba35209967400227` |
| marker | 256×256 | 48, 16, 208, 240 | `2cfd152e52a8cefdba9bf41bc37747e742525846c10a45ac99ae410ef0dc8a52` |
| panel_left | 812×635 | 16, 16, 812, 602 | `429c74b3ce867f96939ff1a5c4a9e052e5d448b05a78b0271ab5fc2ef55b1e55` |
| panel_mid | 364×635 | 0, 250, 364, 577 | `59ee712da089d146b5127a873a268973c8004d7d1eddd3c83e8b00899444aa44` |
| panel_right | 840×635 | 0, 206, 824, 619 | `5cdd338b9be1fabc441321e89f7dd1280069587b1cbe5c03f690d46623860e58` |

- 판 본체의 보수적 외접 rect: **(125,207,1771,393)**. 말린 끝 어깨를 포함하고, 메달리온·술·독립 구름 돌출부는 제외한 레이아웃 앵커다. [주석 이미지](qa/panel_measurements.png).
- 슬라이스 절단 x: **812 / 1176**. 중앙 폭 **364px**, 본체 폭의 **20.55%**. 세 장 높이는 모두 635px.
- 중앙 alpha 레일은 모든 열에서 위 **250**, 아래 **576**(inclusive). 각 0px 편차. 중앙 본문 구간에 산수·장식 없음.
- 명판 콘텐츠 창: **(162,35,358,57)**. [창 주석](qa/nameplate_content_window.png).
- 표식 소켓: 우 캡 좌표 **(614,459,95,115)**, 전체 판 기준 x=1790. 매화 가지가 소켓 상부를 지나므로 실제 배선 시 표식이 가지·테두리에 닿지 않는지도 확인해야 한다.
- 독립 이미지인 전체 판·명판·표식은 최소 16px 투명 여백. 표식은 256×256, alpha bbox 중심 (128,128). 내부 슬라이스 절단면은 레일과 맞닿아 불투명 픽셀이 존재한다. 거기에 여백을 더하면 원본 재조립이 깨지므로 여백 예외를 manifest에 명시했다.

## 6절 승인에서 수용된 차이

목업의 옻칠·금장·구름·산수·진홍 장식과 레이어 분리는 구현했다. 다음 수치 차이는 핸드오프 6절에서 명시적으로 수용했다. 재생성 없이 실측치를 생산 레이아웃 권위로 사용한다.

| 항목 | 1절 목표 | C01 실측/상태 |
|---|---|---|
| 메달리온 지름 / 본체 높이 | 약 1.3 | 약 320/393 = **0.81** |
| 왼쪽 실크 술 길이 / 본체 높이 | 약 0.5, 본체 아래로 돌출 | 약 150/393 = **0.38**, 본체 하단보다 위에서 끝남 |
| 명판 가로세로비 | 약 4:1 | alpha 기준 **7.43:1**, 긴 수평 창으로 14자 수용 |
| 중앙 신축 띠 | 문양 변화 없는 직선 | 장식 없고 레일 완전 직선. 미세한 8-bit 명암 변동은 남음 |
| 와이드 중간값 | 1440×900 중간 확장 예시 | 명시된 잉여 폭/2 계산이면 1440×900·2020×1246 모두 한쪽 200 상한 도달 |

술이 본체 하단 690에서 85px 아래로 돌출하면 y775로 화면을 넘는다. 관제탑은 화면 안에서 끝나는 C01을 수용했다. 표식은 소켓 중앙에서 아래 5 base px, 24×24 base px로 배치했고 실캡처에서 주변 2px의 금테·매화 금선 충돌 0을 확인했다.

산수는 최종 수정에서 밝기를 낮췄다. 장식을 피한 ROI (1240,340,460,150)의 최대 Rec.709 luma는 **58.32/255**, 격자 ROI (440,330,240,80)의 범위는 **4.93~19.58/255**다. 이는 명시한 ROI 관찰값이며 전체 산수/격자 의미 마스크의 대비 상한을 자동 보증한 것은 아니다.

## 검증과 재현

[검사 결과 JSON](qa/qa_report.json) · [manifest](manifest.json) · [어둠/밝음 배경 알파 검토](qa/dark_light_alpha_review.png)

```powershell
py -3 docs/art_candidates/npc_dialogue_chrome_v2/qa/build_review_artifacts.py
py -3 docs/art_candidates/npc_dialogue_chrome_v2/qa/build_review_artifacts.py --negative-leg
py -3 docs/art_candidates/npc_dialogue_chrome_v2/qa/build_review_artifacts.py
```

Pillow/numpy 필요. 캐논 `.claude/skills/sprite-generation/chroma_key.py`로 누끼 후, 금 고리 내부의 닫힌 매젠타 구멍과 리샘플링 잔색만 같은 dominance/despill 식으로 정리했다. 숨은 RGB를 0으로 정규화하고, 명판·표식을 균일 축소/패딩했다. 판 전체는 미축소 원본에서 x 절단 2회만 수행했다. 모양·장식의 절차 재도색 없음.

정상 종료 0 / `NPC_DIALOGUE_V2_ART_QA: GREEN reassembly=exact alpha=clean rails=straight previews=6 runtime=unrun approval=required`.
음성 레그는 재조립 메모리의 1픽셀만 바꿔 종료 1 / `SLICE_REASSEMBLY_RED: one-pixel mismatch detected`. 후보 파일의 버그 주입이나 git 복구 없음.

Godot smoke, warning scan, headless load, Vulkan, nightly는 **미실행**. 생산 리소스·imports·.gd 변경이 없고 3절은 승인 후 작업이다. 위 GREEN은 아트 패키지 검증 범위다.
