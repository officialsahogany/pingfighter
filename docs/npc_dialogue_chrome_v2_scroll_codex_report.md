# NPC 대화창 v2 — 아트 단계 보고

**APPROVAL REQUIRED / review_pending.** 1·2절 아트 검토 패키지를 격리 브랜치에 커밋했다. **메달리온·술·명판 비율이 1절 수치와 다르므로 아트 규격 전체 GREEN은 아니다.** 비율 확정과 관제탑 승인 전 3절 배선·생산 경로 승격을 진행하지 않는다.

| 항목 | 결과 |
|---|---|
| 시작 기준선 | `fb049ab2b46fb6c29c9d021d1f89510e139233c0` — 작업 시작 당시 최신 HEAD |
| 아트 후보 커밋 | **`7c77012c084f18b76a8fe7c2f5835ecc90f411e4`** |
| 후보 커밋 범위 | `docs/art_candidates/npc_dialogue_chrome_v2/`의 34개 파일 |
| 브랜치 | `codex/npc-dialogue-v2-art-20260914` |
| 격리 트리 | `D:/codex_tmp/bosspong_npc_dialogue_v2_art_20260914` |
| 본 트리 | 이 작업의 편집·통합·푸시 없음 |
| 배선 커밋 | 없음 — 승인 대기 |
| 착지 담당 | 관제탑 |
| 종료 중 관측 main HEAD | `83addf79c8cefb936372ff84dde0ca9774ea0f45` — 작업 중 별도 진행된 main을 후보에 자동 통합하지 않음 |

이 보고서는 위 아트 후보 이후의 문서 전용 커밋이다. 보고 커밋을 아트/배선 커밋과 혼동하지 않는다.

## 후보와 실측

[후보 README](art_candidates/npc_dialogue_chrome_v2/README.md) · [manifest](art_candidates/npc_dialogue_chrome_v2/manifest.json) · [프롬프트](art_candidates/npc_dialogue_chrome_v2/prompts.md)

built-in image_gen으로 본판·명판·진행 표식을 따로 생성했다. 본판은 3회 수정하여 중앙 직선 구간을 확보하고 우측 산수 대비를 낮췄다. 최종 선택 소스는 `source/panel_raw_04.png`. 누끼는 저장소 캐논 chroma_key.py와 닫힌 고리 내부의 매젠타/리샘플링 잔색 보정이며, 장식의 절차 재도색은 하지 않았다.

정본 목업은 1672×941 RGB, SHA-256 `1914b613dab41511cb2702a7790abd98ea1b1cb0d60313951e2fb39046140432`로 핸드오프와 일치한다. 참조 산적 배경·초상 2장·NanumSquareB.ttf도 시작 기준선 blob/LFS oid와 일치한다.

| 층 | 크기 | alpha bbox (우·하단 exclusive) | SHA-256 |
|---|---|---|---|
| panel | 2016×635 | 16, 16, 2000, 619 | `89c4a0c4aec4eae4bbde1680afa84eeb1cb51fa8dcd391572850a9b7fc3961db` |
| nameplate | 768×131 | 16, 16, 752, 115 | `78bf83a1548d784d3f70c1bd09fe835e9749910b17dca8ccba35209967400227` |
| marker | 256×256 | 48, 16, 208, 240 | `2cfd152e52a8cefdba9bf41bc37747e742525846c10a45ac99ae410ef0dc8a52` |
| panel_left | 812×635 | 16, 16, 812, 602 | `429c74b3ce867f96939ff1a5c4a9e052e5d448b05a78b0271ab5fc2ef55b1e55` |
| panel_mid | 364×635 | 0, 250, 364, 577 | `59ee712da089d146b5127a873a268973c8004d7d1eddd3c83e8b00899444aa44` |
| panel_right | 840×635 | 0, 206, 824, 619 | `5cdd338b9be1fabc441321e89f7dd1280069587b1cbe5c03f690d46623860e58` |

rect 표기는 `x,y,width,height`다.

- 본체 보수적 외접/레이아웃 앵커: **(125,207,1771,393)**. [주석 이미지](art_candidates/npc_dialogue_chrome_v2/qa/panel_measurements.png).
- 중앙 절단선: **x812 / x1176**. 중간 폭 364px(본체 폭의 20.55%), 높이 635px.
- 중앙 alpha 레일: 위 y250, 아래 y576(inclusive), 열별 편차 0px.
- 명판 콘텐츠 창: **(162,35,358,57)**. [주석 이미지](art_candidates/npc_dialogue_chrome_v2/qa/nameplate_content_window.png).
- 표식 소켓: 우 캡 좌표 **(614,459,95,115)**.
- 독립 이미지 3개는 최소 16px 여백, 투명 모서리·불투명 외곽 픽셀·검출 매젠타 0. 표식의 alpha bbox 중심은 정사각 캔버스 중앙 (128,128).
- 슬라이스 내부 절단면의 불투명 레일은 재조립 계약상 정상이다. 별도 패딩을 넣지 않는다.

## 검토 이미지

![2020×1246 오프라인 검수 합성](art_candidates/npc_dialogue_chrome_v2/qa/sanjeok_dialogue_2020x1246.png)

| 해상도/상태 | 이미지 |
|---|---|
| 760×750 산적 대사 | [보기](art_candidates/npc_dialogue_chrome_v2/qa/sanjeok_dialogue_760x750.png) |
| 760×750 독백, 명판 없음 | [보기](art_candidates/npc_dialogue_chrome_v2/qa/sanjeok_monologue_760x750.png) |
| 760×750 타이핑, 표식 없음 | [보기](art_candidates/npc_dialogue_chrome_v2/qa/sanjeok_typing_760x750.png) |
| 760×750 한글 14자 명판 | [보기](art_candidates/npc_dialogue_chrome_v2/qa/sanjeok_long_name_760x750.png) |
| 1440×900 대사 | [보기](art_candidates/npc_dialogue_chrome_v2/qa/sanjeok_dialogue_1440x900.png) |
| 2020×1246 대사 | [보기](art_candidates/npc_dialogue_chrome_v2/qa/sanjeok_dialogue_2020x1246.png) |
| 어두운/밝은 배경의 프린지 검토 | [보기](art_candidates/npc_dialogue_chrome_v2/qa/dark_light_alpha_review.png) |

모두 **오프라인 합성**이다. 실제 산적 대사를 실제 폰트 파일로 그렸고, 산적 얼굴·본문이 메달리온과 겹치지 않도록 검토했다. 첫 합성에서 발견한 본문/메달리온 겹침은 검토용 본문 패딩을 늘려 해소했다. 14자는 760에서 10px로 축소하여 실측 창에 들어간다. 실제 Godot ThemeDB 폰트 선택이나 런타임 생산 경로를 통과한 증거는 아니다.

## 검증 분류

| 분류 | 검사 | 실제 종료 코드 / 터미널 |
|---|---|---|
| focused GREEN | 아트 생성·알파·슬라이스·6개 합성 검사 | **0**, `NPC_DIALOGUE_V2_ART_QA: GREEN reassembly=exact alpha=clean rails=straight previews=6 runtime=unrun approval=required` |
| intentional RED | 메모리 재조립의 1픽셀 변조 | **1**, `SLICE_REASSEMBLY_RED: one-pixel mismatch detected` |
| restored GREEN | 정상 재실행 | **0**, 동일 GREEN 터미널 |
| GREEN | 6개 후보 PNG의 manifest SHA 재확인 | **0**, `MANIFEST_FILE_HASHES: GREEN assets=6` |
| GREEN | staged `git diff --cached --check` | **0**, 출력 없음 |
| 승인 대기 | 1절 아트 수치/육안 승인 | 아래 차이 존재, 전체 GREEN 아님 |
| 미실행 | Godot smoke·warning scan·headless load·Vulkan·nightly | 생산 `godot/` 변경 없음, 승인 후 3·4절에서 수행 |

재조립은 RGBA 배열의 완전 일치를 검사했다. RED는 파일이나 런타임을 변조하지 않고 메모리에서만 1픽셀 차이를 만들었다. [재현 스크립트](art_candidates/npc_dialogue_chrome_v2/qa/build_review_artifacts.py)와 [검사 JSON](art_candidates/npc_dialogue_chrome_v2/qa/qa_report.json)에 좌표·텍스트·합성 배율·소스 해시를 남겼다.

전체 체크아웃 기본 reserve 80GiB 검사는 공간 부족으로 실패했다. 이 아트 전용 생성 건은 reserve 40GiB, LFS smudge 생략, Godot cache 0으로 생성했다. 생성 당시 보수적 추정 21,959,540,736 bytes, 생성 후 예상 잔여 62,933,041,152 bytes로 40GiB 하한을 통과했다. 전역 기준이나 도구는 수정하지 않았다. 워크트리는 잠금과 lifecycle `review_pending` 상태로 보존하며 제거하지 않는다.

## 승인 전 확정할 사항

1. **메달리온**: 지름 약 320px / 본체 높이 393px = 0.81배. 1-A의 약 1.3배와 다르다.
2. **술**: 왼쪽 실크 길이 약 150px = 0.38배. 0.5배 및 본체 아래 돌출 목표와 다르고 현재는 하단 위에서 끝난다. 본체 끝 y690 아래로 85px 전부 돌출시키면 y775가 되어 760×750 화면을 넘는다. 목업 비율을 채택할지, 재생성 및 돌출 배치를 바꿀지 먼저 확정해야 한다.
3. **명판**: alpha 기준 7.43:1로 1-B의 약 4:1보다 길다. 실측 콘텐츠 창과 14자 수용은 확인했다.
4. **신축 띠/대비**: 직선 레일과 무장식 구간을 확보했지만 미세한 명암 변동이 남는다. 산수 대표 ROI의 luma 최고값은 58.32/255, 격자 ROI 범위는 4.93~19.58/255다. 전체 산수의 의미 마스크 기반 +18% 상한을 증명했다고 주장하지 않는다.
5. **표식 소켓**: 매화 가지가 소켓 상부를 지난다. 승인 후 실제 표식이 금테·가지에 닿지 않는지 픽셀 검토해야 한다.
6. **와이드 예시**: 잉여 폭/2, 한쪽 200 상한을 적용하면 1440×900도 최대 확장이다. 중간 확장 검증 해상도는 후속 배선 시 별도로 잡아야 한다.
7. **생산 검증**: 태극노인·모닥불·산적 실제 Vulkan, 5키 프리웜/폴백, 입력 rect, CI/pre-push 락스텝은 승인 후 3·4절 작업이다.

이번 제출은 위 차이를 공개한 **C01 아트 후보 승인 대기 보고**다. 수치 차이가 승인된 것으로 간주하지 않으며, 본 트리 착지 권한은 관제탑에 있다.
