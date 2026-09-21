# 수련장 도장 무드 C02 비트맵 4종 (imagegen, Codex 지시문, 2026-09-21)

기준선: 본 트리 최신 HEAD(관제탑이 카탈로그 선택 역할·그리기 자리·명판·후광·꽃잎·스모크를 먼저 착지했다.
이 지시문은 **비트맵 4장 + .import + 매니페스트**만 만든다. `.gd` 편집 없음).
**본 트리(`D:/main/bosspong`) 편집·통합·푸시 금지. 격리 트리에서 브랜치 `codex/training-dojo-c02-20260921`
을 만들어 커밋하고 SHA 를 보고하라. 착지는 관제탑.** ` M godot/assets/**` LFS 유령 M 은 커밋에 넣지 않는다
(`read-tree -u`·`checkout`·`sparse-checkout reapply` 금지).

## 무엇을 만드나

사용자 요청(2026-09-21): 수련장을 레퍼런스 목업
`docs/art_candidates/tower_training_dojo_c02_20260921/reference/tower_training_dojo_mockup_reference_1672x941.png`
의 느낌으로 올린다 — 누각 기둥과 마루 사이로 내다보는 수묵 산수 도장, 홍매화 가지, 석등, 현판 붓글씨.
카드·무대·능력치·버튼 레이아웃과 라이브 텍스트는 그대로다. 런타임 자리는 이미 배선돼 있어서
(`scripts/tower_ascent/tower_training_ui_art_catalog.gd` `OPTIONAL_ROLES`) 아래 경로에 PNG 가 있으면 다음 부트부터
그것을 쓰고, 없으면 C01 표시가 그대로 유지된다. **크기가 승인값과 1px 이라도 다르면 그 역할만 조용히 거부된다.**

배치 계약·안전 영역 상세: `docs/art_candidates/tower_training_dojo_c02_20260921/README.md`.

## 자산 계약 (카탈로그가 읽는 규칙, 바꾸지 말 것)

디렉터리: `godot/assets/ui/tower_training_screen/c02/`

| # | 파일 | 크기 | 알파 | 용도 |
| --- | --- | --- | --- | --- |
| 1 | `tower_training_background_imagegen_c02.png` | **1920x1080** | 불투명 | 풀스크린 배경(cover 크롭, 중앙 기준) |
| 2 | `tower_training_stage_interior_imagegen_c02.png` | **1024x500** | 불투명 | 수련 무대 액자 안창 |
| 3 | `tower_training_title_flourish_imagegen_c02.png` | **512x160** | 투명 | 제목 왼쪽 구름 장식(오른쪽은 런타임 미러) |
| 4 | `tower_training_title_seal_imagegen_c02.png` | **160x160** | 투명 | 설명 문장 끝 낙관 |

### 1. 배경 (1920x1080)

- 구도(목업 그대로): 화면 양 끝 **검은 옻칠 나무 기둥**(x 0~6%, 94~100%, 붉은 술 노리개 하나씩), 맨 위 **단청 받침띠**
  (y 0~4%, 상단 HUD 띠 아래에 깔림), 바닥 **마루 널**(y 88~100%), 기둥 앞 **석등** 좌·우(y 62~90%), 아래 모서리
  **홍매화 덤불**, 왼쪽 위 모서리에서 화면 안으로 뻗는 **홍매화 가지**(x ≤ 28%, y ≤ 22%, 분홍 꽃 송이).
- 오른쪽 기둥 안쪽 벽(x 90~96%, y 8~40%)에 세로 붓글씨 **修練**(크게)·**心身一如**(작게) — 먹으로 그린 장식 한자.
  이 글자는 언어 무관 장식이므로 배경에 굽는다. 다른 글자는 넣지 말 것.
- 가운데는 산수 벽화: 옅은 안개 산·소나무·먼 정자. **x 21%~79%, y 6%~92% 는 밝은 한지 톤(명도 0.78 이상)** 을 유지해
  그 위의 카드·판·텍스트가 읽혀야 한다. 어두운 색면·굵은 먹선을 이 영역에 두지 말 것(안개로 풀어 넣는 것은 가능).
- 크롭 내성: 21:9 창에서는 위·아래 13% 가, 1:1 창에서는 좌우 22% 가 잘린다. 기둥은 바깥 12% 안, 마루는 아래 10% 안에.
- 팔레트: 한지 `#e9dcc0`→`#d9c8a5`, 먹 회색, 옻칠 호두색 `#3a2718`, 금 트림 `#c9a24a`, 진사 `#b8312f`, 홍매 `#f2a7b5`.

### 2. 무대 안창 (1024x500)

- 도장 실내: 어두운 나무 널벽(명도 0.35 이하), 등잔 불빛의 따뜻한 국소광, 아래 **40%(y 60~100%)는 마루 널** 에
  은은한 반사. 좌·우 위 모서리(x 3~16%, 84~97%, y 5~65%)에 세로 족자 **百練自得**(왼쪽) / **無我之境**(오른쪽),
  그 아래 바닥 가까이 촛대/등잔 하나씩.
- **가운데 x 20~80% 는 소품 없이 비운다** — 캐릭터와 목인이 그 자리에 선다. 위쪽 y 0~35% 중앙에는 판정 문구가 뜬다.
- 액자 테는 C01 무대 액자가 그대로 두르니 그리지 말 것(안창은 액자 12px 안쪽에 딱 맞춰 늘려 그려진다).

### 3. 제목 구름 장식 (512x160, 투명)

- **왼쪽용 한 장**만: 금빛 구름·당초 무늬. 굵은 소용돌이 끝이 **왼쪽**, 가늘어지는 선이 **오른쪽**(제목 쪽)으로 뻗어
  x ≈ 95% 에서 끝난다. 세로 중심 y = 50%. 오른쪽 장식은 런타임이 좌우 뒤집어 그린다.
- 금 `#c9a24a`→그늘 `#8c6a2a` 두 톤 채색, 외곽선·그림자·배경 없음, 알파 가장자리에 흰 프린지 금지(한지 위에 놓인다).

### 4. 낙관 (160x160, 투명)

- 정사각 진사 인장(`#b8312f`, 눌린 먹 질감으로 불균일), 전서체 두 글자 **修練**. 사방 12px 투명 여백.

## 화풍 (docs/art/art_direction.md 우선)

부드러운 핸드페인티드 조선 요괴 판타지, 큰 색면, 절제된 디테일, 게임플레이 가독성. 목업의 결(수묵 + 따뜻한 나무 + 금)을
따르되 사실화·3D 렌더 느낌·선명한 선화 외곽선 금지. 텍스트는 위 한자 장식 외 일절 넣지 않는다(한글·영문·숫자 금지).

## 도구·절차

- 생성: **imagegen(Codex 내장)**. Gemini 는 imagegen 불가 시 예외·보고. FLUX 금지.
- 배경은 목업을 img2img 레퍼런스로 써도 좋으나 **목업의 UI 요소(카드·판·버튼·상단 HUD·한글)는 반드시 제거**해
  빈 무대만 남겨라. 잔상이 남으면 후보 기각.
- 투명 자산(3·4)은 `#00ff00` 또는 `#ff00ff` 크로마키 → 누끼 → 어두운(`#1a1010`)·밝은(`#f0e8d8`) 두 배경에서 프린지 확인.
- `.import` 규칙(★지난 착지 결함 3종 재발 금지):
  1. **UTF-8 BOM 금지**(PowerShell `Out-File` 기본이 BOM 이다 — `-Encoding utf8NoBOM` 또는 파이썬으로 써라).
  2. **`uid=` 줄을 넣지 말 것**(임의 uid 금지, 에디터가 생성한다).
  3. `path.*`·`dest_files` 의 해시 = **`res://` 전체 경로 문자열의 MD5**. 다른 파일의 `.import` 를 복제했으면 해시를
     반드시 다시 계산해 바꿔라.
  4. 배경·안창: `compress/mode=2`, `compress/high_quality=true`, `mipmaps/generate=false`
     (`godot/assets/ui/tower_training_screen/c01/tower_training_background_imagegen_c01.png.import` 형식).
     장식·낙관: `compress/mode=0`(lossless), `mipmaps/generate=true`(축소 표시).
  에디터가 열려 있으면 헤드리스 `--import` 금지.
- 매니페스트: `godot/assets/ui/tower_training_screen/c02/tower_training_ui_c02_manifest.json` — C01 매니페스트 형식으로
  4개 역할의 `path`/`source_size`/`sha256`, `approval.status = "candidate"`, `runtime.catalog = OPTIONAL_ROLES`.
- 검수: `godot/tools/run_smoke_tests.ps1 -Tests res://tests/tower_training_dojo_polish_smoke.gd,res://tests/feedback17_ab1_training_ui_wiring_smoke.gd`
  GREEN(전자는 착지한 4장의 크기가 승인값과 일치하는지 본다), `godot/tools/run_tower_training_relayout_visual_qa.ps1`
  캡처(`godot/.godot/codex_captures/tower_training_relayout/*.png`) 중 `training_relayout_00_idle` 과
  `training_relayout_01_card_1_hit` 을 `docs/art_candidates/tower_training_dojo_c02_20260921/qa/codex/` 에 복사해 첨부.
  전체 트리가 없어 Godot 검수가 불가하면 그 사실을 보고하고 PNG·.import·매니페스트만 커밋한다(관제탑이 게이트 트리에서 검수).

## 보고

SHA · 생성 프롬프트 원문(4장) · 누끼/편집 방식 · 캡처 경로 · 스모크/경고 결과 · 가정 · 미실행 범위.
화풍(art_direction)에 안 맞는 후보는 승격하지 말고 `docs/art_candidates/tower_training_dojo_c02_20260921/candidates/`
에 두고 보고만 한다. 승격(에셋 경로 배치)은 사용자 승인 후.
