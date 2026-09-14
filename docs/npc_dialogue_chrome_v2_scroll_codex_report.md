# NPC 대화창 v2 — rev3 본문 폭 수리·씰·시각 QA 보고

**APPROVED_PROMOTED_RUNTIME_WIRED / rev3 repaired / review_pending.** 7절 반송 1건을 수리했다. 760×750 본문 폭은 **220.55→486.15 base px**이며 560px 목표에 소켓 제한을 적용한 결과다. 용량 씰·560→200 RED 반증·복원 후 필수 스모크 8/8·접촉 GDScript 경고 검사·headless load·산적/태극 Vulkan 재캡처·픽셀 씰이 통과했다. 아래의 종전 기준선 RED는 별도 이력으로 유지하며 전체 프로젝트·nightly GREEN이나 본 트리 착지를 뜻하지 않는다.

| 항목 | 결과 |
|---|---|
| 수리 시작 기준선 | `fc286c68575217c57c0bab05f51d9e8e50429d40` — `58c9390d2` 이후 시작 시점 최신 main HEAD |
| **커밋 전 최신 기준선 확인** | **`1101d676428670e80525432977cea2ff3f49aab0`** — 진행 중 추가된 검기파 변경. 관련 공용 런타임·핸드오프 추가 차이 없음 |
| 수리 부모 | `d9d951efac2e9629f4f295737926f3214a1929a1` — 같은 브랜치에 후속 커밋 1개 |
| 수리 범위 | 상태 모델 1개·기존 v2 스모크 1개·본 보고서·수리 증거. 아트/승격/사이드카/renderer/catalog 변경 없음 |
| 수리 착지 방식 | 7절에 따라 리베이스·추가 병합 없이 관제탑 3-way. 기존 배선 시작점 이후 최신 main의 관련 공용 런타임 변경 없음 |
| 배선 시작 기준선 | `83f67fd22d8df4aebb3745dd95062fae201f416a` — 시작 당시 최신 main HEAD |
| 격리 브랜치 갱신 | `fdb234a7aad3f8a9446394521265d0d6cc92cab9` — 기존 아트 브랜치에 기준선 병합 |
| **배선·QA 커밋** | **`6a6660856a9b9e6f51ca31d7dad26b9d99589cf6`** — 정확한 77개 경로 |
| 브랜치 | `codex/npc-dialogue-v2-art-20260914` |
| 격리 트리 | `D:/codex_tmp/bosspong_npc_dialogue_v2_art_20260914` |
| 아트 이력 | 후보 `7c77012c084f18b76a8fe7c2f5835ecc90f411e4`, 보고 `a13985904`; 관제탑 착지 `77a13a8f3`·`1d8946ba5` |
| 아트 승인 | [핸드오프 6절](npc_dialogue_chrome_v2_scroll_codex_handoff.md#6-rev2--c01-아트-승인-기록-관제탑-2026-09-14), 재생성 없음 |
| 본 트리 | 이 작업의 파일 편집·통합·푸시 없음. 착지는 관제탑 |
| 최초 배선 종료 중 관측 main HEAD | `7a67d1f941d0b10e107b48beef120a21dad5ffa6` — 당시 이력 |

최초 보고는 `d9d951efa`에 기록했다. 이번 보고 갱신은 수리 코드·증거와 **동일한 후속 커밋 1개**에 포함한다. 관제탑은 `6a6660856` 배선 및 이 후속 수리를 함께 검토해 착지한다.

## rev3 반송 수리 결과

`build_visual_model()`의 본문 오른쪽 한계를 다음과 같이 고쳤다. 왼쪽 여백 120, 높이 103, 입력 본체, 소켓과 슬라이스 위치는 유지했다.

```text
min(socket.x - 12*s, max(right_cap.x - 12*s, text_origin.x + 560*s))
```

560은 소켓 제한 전 목표 폭이다. 7절의 최종 수용 조건은 760 화면에서 폭 ≥480이며, 실제 560px을 소켓 너머로 확보하는 조건이 아니다. 760에서는 어두운 산수 위로 본문이 확장되고, 와이드에서는 우 캡 앞에서 끝난다.

| 실측 | 760×750 | 2020×1246 |
|---|---|---|
| 본문 폭 (base px) | **486.1476** | **620.5496** |
| 본문 오른쪽 끝 (화면 px) | 654.1476 = 소켓 x 666.1476 − 12 | 1356.4705 = 우 캡 x 1376.4065 − 19.936 |
| 씰 | 폭 ≥480·소켓 앞 12px | 우 캡 앞 12 base px |

용량 씰은 `ThemeDB.fallback_font`, 21px, 본문 폭 486.1476으로 **줄 제한 없는** `get_multiline_string_size`를 측정한다. 폰트 높이 30px, `max_lines=floor(103/30)=3`이다. 한국어는 노드 모달 카탈로그의 산적 독백 원문을 직접 읽고 길이 49를 단언한다. 라틴은 공백·구두점을 포함한 120자 문장이다. 사용자 언어 설정을 변경하지 않는다.

| 용량 레그 | 수리값 560 | 임시 200 반증 |
|---|---|---|
| 한글 49자 | 2줄/3줄, **GREEN** | 5줄/3줄, **RED** |
| 라틴 120자 | 3줄/3줄, **GREEN** | 7줄/3줄, **RED** |
| 실제 폭 | 486.1476px, **GREEN** | 220.5496px, 폭 ≥480 씰 **RED** |

반증 래퍼는 종료 1과 `PASS=0 FAIL=1 TOTAL=1`을 확인했다. 상수를 560으로 복원한 뒤 필수 8개 전체를 재실행했다. 기존 렌더러는 변경하지 않았으며 폭에 따른 기존 폰트 산정으로 실제 760 독백은 17px/2줄로 표시된다. 21px 용량 씰은 이보다 큰 글자로 여유를 검사한다.

| 수리 후 재실행 | 결과·증거 |
|---|---|
| 용량 GREEN / RED | [GREEN](qa_evidence/npc_dialogue_chrome_v2/repair/capacity_green.txt) · [560→200 반증](qa_evidence/npc_dialogue_chrome_v2/repair/reverse_width.txt) |
| 필수 스모크 8개 | 종료 0, **PASS=8 FAIL=0 TOTAL=8**, `All Godot smoke tests passed.` — [로그](qa_evidence/npc_dialogue_chrome_v2/repair/required_smokes.txt) |
| 접촉 .gd 2개 warning | 종료 0·경고 0 — [로그](qa_evidence/npc_dialogue_chrome_v2/repair/warning.txt) |
| Headless load | 종료 0·graceful shutdown·`Godot headless load check passed.` — [로그](qa_evidence/npc_dialogue_chrome_v2/repair/headless_load.txt) |
| 산적 Vulkan | 종료 0·생산 descriptor/modal/renderer·`Tower sanjeok Vulkan visual QA passed.` — [로그](qa_evidence/npc_dialogue_chrome_v2/repair/sanjeok_vulkan.txt) |
| 태극 Vulkan | 종료 0·생산 BattleSceneDrawer·`-DialogueOnly` 5상태 통과 — [로그](qa_evidence/npc_dialogue_chrome_v2/repair/taiji_vulkan.txt) |
| 픽셀 씰 재실행 | **GREEN**, 4뷰 이음선 최대 0.7592/255 ≤12, 표식 변경 108px, 금선/매화 충돌 0, 1px 주입 RED — [JSON](qa_evidence/npc_dialogue_chrome_v2/repair/pixel_seal.json) |
| diff check | `git diff --check` 통과. 수리 코드·보고서·증거의 정확한 경로만 스테이징 |

요청된 재캡처 **2장**을 원본 PNG 그대로 보존했다: [산적 760 독백](qa_evidence/npc_dialogue_chrome_v2/repair/sanjeok_monologue.png) · [태극 2020 공개](qa_evidence/npc_dialogue_chrome_v2/repair/dialogue_revealed_static_hud_lod_2020x1246.png). 산적의 마지막 **“다가온다”**까지 두 줄로 읽히며 산수 위 본문도 구분된다. 태극의 얼굴·명판·표식·우 캡 앞 본문 배치는 유지된다. 실제 windowed/Vulkan 렌더이며 합성이 아니다.

[수리 manifest](qa_evidence/npc_dialogue_chrome_v2/repair/manifest.json)는 소스/PNG/로그 SHA, 캡처 시각, 승인 아트 5종 및 사이드카 불변 검사를 기록한다. [760 좌표](qa_evidence/npc_dialogue_chrome_v2/repair/sanjeok_monologue.png.json)와 [2020 공용 모델 좌표](qa_evidence/npc_dialogue_chrome_v2/repair/shared_layout_2020x1246.json)를 함께 보존했다. 후자는 새 산적 와이드 캡처의 같은 공용 모델이며 태극 전용 메타데이터는 아니다. 픽셀 씰은 새 QA 출력으로 실행했고, 보존된 기존 blank 4장 전체 픽셀 및 typing/revealed 소켓 ROI가 새 출력과 동일함도 확인해 기존 증거를 재사용한다. 나머지 승인 캡처와 모닥불 시각 QA는 7절 허용에 따라 재사용한다.

## 승인 아트와 실측

[후보 README](art_candidates/npc_dialogue_chrome_v2/README.md) · [manifest](art_candidates/npc_dialogue_chrome_v2/manifest.json) · [원본 프롬프트](art_candidates/npc_dialogue_chrome_v2/prompts.md) · [승격 바이트 검증](qa_evidence/npc_dialogue_chrome_v2/promotion.json)

6절에서 메달리온 0.81배, 본체 안에서 끝나는 술, 명판 7.43:1, 중앙 미세 명암을 수용했다. 승인 C01의 다음 5개 파일을 생산 경로에 바이트 그대로 복사했고 v1 PNG 3개는 보존했다.

| 층 | 크기 | alpha bbox (exclusive) | SHA-256 |
|---|---|---|---|
| panel_left | 812×635 | 16,16,812,602 | `429c74b3ce867f96939ff1a5c4a9e052e5d448b05a78b0271ab5fc2ef55b1e55` |
| panel_mid | 364×635 | 0,250,364,577 | `59ee712da089d146b5127a873a268973c8004d7d1eddd3c83e8b00899444aa44` |
| panel_right | 840×635 | 0,206,824,619 | `5cdd338b9be1fabc441321e89f7dd1280069587b1cbe5c03f690d46623860e58` |
| nameplate | 768×131 | 16,16,752,115 | `78bf83a1548d784d3f70c1bd09fe835e9749910b17dca8ccba35209967400227` |
| marker | 256×256 | 48,16,208,240 | `2cfd152e52a8cefdba9bf41bc37747e742525846c10a45ac99ae410ef0dc8a52` |

생산 파일은 `godot/assets/ui/npc_dialogue_chrome/npc_dialogue_scroll_{층}_imagegen_v2.png`이다. 판 전체 2016×635, 본체 `(125,207,1771,393)`, 절단 x=812/1176, 명판 창 `(162,35,358,57)`, 우 캡 소켓 `(614,459,95,115)`를 그대로 사용한다.

## 배선 결과

공용 소유자는 `tower_rpg_dialogue_state.gd`·`tower_rpg_dialogue_chrome_asset_catalog.gd`·`tower_rpg_dialogue_renderer.gd`이다. 기존 이벤트·태극·모닥불 소비자와 부트/스냅샷/맵 프리웜 훅은 유지했다. `main.gd`와 다른 레인의 `tower_scripted_event_dialogue_line_smoke.gd`는 수정하지 않았다.

- 760×750 입력 본체는 `(48,520,664,170)` 유지. 돌출 크롬은 입력 영역에 포함하지 않는다.
- 한쪽 확장 = `clamp((view.x / min_scale - 760) / 2, 0, 200)`. 1000×750에서는 120, 1440×900·2020×1246에서는 200이다. 입력·본문·표식은 확장된 본체를 따른다.
- 세 캡의 세로 배율은 본체 높이/393. 양 캡은 균일 배율이고 중앙만 가로 신축한다. 기존 visual model 키에 크롬·슬라이스·확장 키를 추가했다.
- 본문 왼쪽 여백은 120 base px. rev3에서 오른쪽은 위 수리식에 따라 목표 폭 560과 소켓 앞 12px 제한을 적용한다. 기존 단어 배열/3줄 잘라내기는 배선 때 엔진의 다중행 그리기로 교체했다. 실제 산적 독백의 마지막 **“다가온다”**까지 표시하며 전체 문자열의 폰트 경계를 5개 뷰에서 검사한다.
- 명판은 300px 폭에 균일 배율. 실측 창에서 정확히 한글 14자 축소 맞춤을 검사했다. 이름 공백/독백은 명판 0회, 타이핑은 표식 0회, 공개 후 표식 1회다.
- 표식은 24×24 base px, 소켓 중심에서 아래 5px. 금테·가지와 붉은 매화에 닿지 않는 것을 실캡처로 확인했다.
- `ASSET_SPECS`는 5개. BPTC/ASTC, VRAM compression mode=2, high_quality, no mipmaps, fix_alpha_border를 사용한다. 생산 ready는 정확한 크기의 `CompressedTexture2D` 5개가 모두 있을 때만 성립한다.
- 판 호출은 1→3회(+2). 캡 반복용 배열은 상수이며 새 draw-time 리소스/이미지/텍스처 생성은 없다. 본문은 기존 단어·줄 배열을 없애고 다중행 그리기 1회로 처리한다. 절차 폴백과 LOD 계약은 유지한다.

## 최초 배선 게이트 (6a6660856 이력)

모든 GREEN은 래퍼 종료 0과 해당 terminal line을 확인했다. 로그는 원본 출력을 UTF-8로 변환하고 줄 끝 공백만 정리했다.

| 검사 | 결과·증거 |
|---|---|
| 필수 8개 스모크 | **PASS=8 FAIL=0 TOTAL=8**, `All Godot smoke tests passed.` — [로그](qa_evidence/npc_dialogue_chrome_v2/logs/required_smokes.txt) |
| 접촉 .gd 경고 | 9개 전체 + 이후 변경 3개/2개 재검사, 경고 0 — [전체](qa_evidence/npc_dialogue_chrome_v2/logs/warning_all_touched.txt), [QA 최종](qa_evidence/npc_dialogue_chrome_v2/logs/warning_qa_final.txt), [본문 최종](qa_evidence/npc_dialogue_chrome_v2/logs/warning_copy_final.txt) |
| Headless load | **GREEN**, `Godot headless load check passed.`·graceful shutdown — [로그](qa_evidence/npc_dialogue_chrome_v2/logs/headless_load.txt) |
| 산적 Vulkan | **GREEN**, 생산 descriptor/modal/renderer·거래 FX 경로, 명명된 검수 캡처 14 — [로그](qa_evidence/npc_dialogue_chrome_v2/logs/sanjeok_vulkan.txt) |
| 태극 대화 Vulkan | **GREEN**, `-DialogueOnly`: BattleSceneDrawer 경유 5장, typing 2/revealed 2/scene bitmap 제거 폴백 1 — [로그](qa_evidence/npc_dialogue_chrome_v2/logs/taiji_dialogue_vulkan.txt) |
| 모닥불 Vulkan | **GREEN**, 전체 8상태. 명판 0, 표식 typing gold=0/revealed=21, marker changed=128 — [로그](qa_evidence/npc_dialogue_chrome_v2/logs/campfire_vulkan.txt) |
| 픽셀 씰 | **GREEN**, 아래 측정과 반증 — [JSON](qa_evidence/npc_dialogue_chrome_v2/pixel_seal.json) |
| CI/pre-push | **527/527 같은 순서**, 신규 스모크 각 1개. 시작 기준선 목록 526에 추가 — [JSON](qa_evidence/npc_dialogue_chrome_v2/ci_lockstep.json) |
| diff check | 배선 및 스테이징된 정확한 77개 경로 `git diff --check`·`--cached --check` 통과 |

필수 스모크: `npc_dialogue_scroll_chrome_v2`, `feedback16_u1_npc_dialogue_chrome`, `feedback17_v_npc_dialogue_typing`, `feedback23_a_dialogue_pointer`, `tower_taiji_elder_rpg_dialogue`, `feedback24_c_art_wiring`, `tower_sanjeok_event`, `feedback17_w_campfire_rework` (모두 `_smoke.gd`). 모닥불 대사 reveal/advance/restore는 feedback16·17v와 실캡처도 함께 증명한다.

## 반증과 시각 판정

| 반증 | 결과 |
|---|---|
| `WIDE_EXTENSION_MAX: 200→0` 임시 패치 | **의도적 RED**, `V2_WIDE`에서 중간값·확장 크기 실패. [로그](qa_evidence/npc_dialogue_chrome_v2/logs/reverse_wide.txt) |
| 중앙 슬라이스 경로 `.missing` 임시 패치 | **의도적 RED**, imported 5개/ready/bitmap 호출 씰 실패. [로그](qa_evidence/npc_dialogue_chrome_v2/logs/reverse_missing_slice.txt) |
| 한 층씩 번들에서 제거 | 5가지 모두 절차 폴백·판 bitmap 0. 신규 스모크 GREEN 내부 부정 레그 |
| 1px 밝은 이음선 열 주입 | 픽셀 검사 **RED** 검출. 원본 이미지·아트는 수정하지 않는 메모리 내 측정 반증 |

임시 소스 패치는 모두 복구했다. 복구 후 최종 필수 8개 GREEN을 확인했다. 이음선 측정은 같은 생산 화면에서 타이핑 시작 전 캡처를 사용해 글자 획의 영향을 제외한다. 내부 본체 구간에서 seam±3 열의 인접 열 평균 Rec.709 밝기 차이 최대값은 **0.7592/255**(760), **0.5819**(1440), **0.4245**(2020), **0.4133**(2856)이며 한계 12 이하이다. 사각형 경계도 연속이며 1px 겹침 보정은 사용하지 않았다.

산적 표식 변경 픽셀은 108. 변경 영역 주변 **2px 금선 충돌 0**, **1px 붉은 매화 충돌 0**이다. 산적·태극 얼굴에 메달리온이 겹치지 않고, 술은 화면 하단 안에서 끝난다. 실제 본문·명판이 각각 지정 영역 안에 있는 것을 육안으로 확인했다.

## 최초 배선 생산 캡처 (수리 전 이력)

아래는 오프라인 합성이 아닌 실제 windowed/Vulkan 캡처다. [19장 전체 경로·SHA 목록](qa_evidence/npc_dialogue_chrome_v2/captures.json).

- 산적 760×750: [대사](qa_evidence/npc_dialogue_chrome_v2/captures/sanjeok/sanjeok_revealed.png), [독백 전체](qa_evidence/npc_dialogue_chrome_v2/captures/sanjeok/sanjeok_monologue.png), [타이핑](qa_evidence/npc_dialogue_chrome_v2/captures/sanjeok/sanjeok_typing.png), [협박](qa_evidence/npc_dialogue_chrome_v2/captures/sanjeok/sanjeok_threat.png).
- 산적 와이드: [1440×900](qa_evidence/npc_dialogue_chrome_v2/captures/sanjeok/sanjeok_revealed_1440x900.png), [2020×1246](qa_evidence/npc_dialogue_chrome_v2/captures/sanjeok/sanjeok_revealed_2020x1246.png), [2856×2151](qa_evidence/npc_dialogue_chrome_v2/captures/sanjeok/sanjeok_revealed_2856x2151.png).
- 태극 2020×1246: [공개](qa_evidence/npc_dialogue_chrome_v2/captures/taiji/dialogue_revealed_static_hud_lod_2020x1246.png), [타이핑](qa_evidence/npc_dialogue_chrome_v2/captures/taiji/dialogue_typing_static_hud_lod_2020x1246.png), [씬 아트 제거 폴백](qa_evidence/npc_dialogue_chrome_v2/captures/taiji/dialogue_missing_bitmap_static_hud_lod_2020x1246.png).
- 모닥불 760×750: [타이핑](qa_evidence/npc_dialogue_chrome_v2/captures/campfire/monologue_partial.png), [공개](qa_evidence/npc_dialogue_chrome_v2/captures/campfire/monologue_revealed.png).

## 기준선 실패·환경·미실행 범위

**기준선 RED 유지:** 추가 실행한 `tower_ascent_rest_node_smoke`는 기존 “상자 밖 클릭 무효” 기대에서 시작해 후속 선택·복원 검사가 연쇄 실패했다. 현재 생산 포인터 계약은 FB23의 뷰 안 비컨트롤 클릭 허용이다. `83f67fd22`의 런타임 3개 원본으로 교체해도 동일 실패가 재현됐다. 이 테스트는 이번 작업에서 수정하지 않았다. [후보 추가 실행](qa_evidence/npc_dialogue_chrome_v2/logs/candidate_extra_rest.txt) · [기준선 반증](qa_evidence/npc_dialogue_chrome_v2/logs/baseline_rest_and_fb24.txt).

**기준선 RED 유지:** 태극 전체 래퍼의 question map 3캡처는 gold 전역 수치가 기존 바닥값에 못 미쳤다(positive gold=250 < 300). 같은 기준선 런타임과 원본 QA/래퍼에서도 재현됐다. 전역 지도 임계치는 낮추지 않았다. 기본 전체 모드는 여전히 실패를 보고하며, 신규 `-DialogueOnly`는 요청된 태극 대화 5캡처만 검사한다. [후보 전체 QA](qa_evidence/npc_dialogue_chrome_v2/logs/candidate_full_question_map.txt) · [원본 기준선 QA](qa_evidence/npc_dialogue_chrome_v2/logs/baseline_question_map.txt).

**기준선 픽스처 보정 완료:** 필수 `feedback24_c`의 프리웜 4회 제한도 원본 기준선에서 RED였다. 이미 추가된 원숭이 5개 초상 및 후속 정산 단계 때문에 더 이상 전체 부트 루프를 4회로 제한할 수 없다. 테스트가 소유한 초상 단계 10만 검사하고 3+5=8회 상한과 단계 11 이동을 확인하도록 고쳤다. 최종 필수 스모크 GREEN.

초기 격리 환경의 LFS 포인터·누락 import·MP3 decode 오류는 소스 SHA와 .import가 일치하는 로컬 donor로 해결했다. 새 5개 아트는 별도 GUI editor import 프로젝트에서 BPTC/ASTC를 만들었으며 headless import를 사용하지 않았다. 기존 본 트리 editor/game은 종료하지 않았다. 검증 래퍼는 `-AllowDuringPlay`, BelowNormal과 고유 로그를 사용했다. [소스 물질화 420개/HEAD SHA 불일치 0](qa_evidence/npc_dialogue_chrome_v2/source_materialization_audit.json). 물질화에 따른 LFS 표시 dirt는 커밋에 넣지 않았고 캐시는 ignored 상태다.

전체 warning scan·nightly·독점 성능 측정·패키지 export는 실행하지 않았다. 이번 증거는 지정한 대화 생산 경로와 캡처 해상도에 대한 판정이다. 배선 후보는 격리 브랜치에 보존하며 통합·푸시는 하지 않았다.

## 재현

`godot/`에서 저장소 래퍼로 위 8개 스모크, 접촉 파일 warning scan, headless load를 실행한다. 시각 QA:

```powershell
./tools/run_tower_scripted_event_visual_qa.ps1 -Sanjeok
./tools/run_tower_feedback13_question_node_visual_qa.ps1 -DialogueOnly
./tools/run_feedback15_l_campfire_npc_visual_qa.ps1
py -3 tools/verify_npc_dialogue_v2_pixels.py --captures .godot/codex_captures/tower_scripted_event --report .godot/npc_v2_pixel_seal.json
```

본문 그리기는 [Godot 4.6 CanvasItem.draw_multiline_string](https://docs.godotengine.org/en/4.6/classes/class_canvasitem.html#class-canvasitem-method-draw-multiline-string) API를 사용한다. 리소스 승격 SHA, 생산 소스 SHA와 캡처 좌표는 각각 [promotion](qa_evidence/npc_dialogue_chrome_v2/promotion.json), [runtime sources](qa_evidence/npc_dialogue_chrome_v2/runtime_sources.json), 각 산적 PNG 옆 JSON에서 확인한다.
