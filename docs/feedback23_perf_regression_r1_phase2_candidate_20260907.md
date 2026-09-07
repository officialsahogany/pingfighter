# FB23 R1 2단계 후보 회신 — 전체 수용 RED

2026-09-07. 격리 브랜치 `codex/fb23-perf-r1-91f719e5e-20260907`.
기준 `91f719e5ec7442c00c9dfd886175e564451d5c02`, 1단계 커밋
`23231ac5cf36758a03575b9b10dcf8217965a31d` 이후 후보다.
본 트리 편집·착지·푸시는 하지 않았다. 착지 권한은 관제탑에 있다.

**코드·픽셀 검증은 통과했으나, 지도/보상/승리 전체 ≤8ms와 냉간 부트
단계 ≤24ms는 충족하지 못했다. 이 문서는 수용 완료 보고가 아니다.**
커밋별 네 OFF 원시 표와 인과 판정 한계는
[1단계 회신](feedback23_perf_regression_r1_phase1_report_20260907.md)에 있다.
해당 표를 확정 기여 ms로 승격하지 않는다.

## 변경과 소유권

- C: 지도 생성의 동일 알고리즘을 7단계로 나누고, 시드·건너뛴 보스·빌드
  모드별 최근 청사진 한 개를 보관한다. 호출자에는 깊은 복사본을 준다.
- C: 실제 부트 컨트롤러가 `prepare_new_run_map_step`을 호출한다. 이미지
  카탈로그는 자산 한 개, 지도 아이콘은 노드 한 개씩 준비한다. 수호샘 의식은
  이미 존재하는 `prewarm_guardian_spring_ritual_fx_step`으로 연결했다.
  절차 FX의 그림·베이크·셰이더·파티클·수명 코드는 수정하지 않았다.
- C: 지도 곡선·점·붓 경로 준비를 나누고, 붓 경로는 8개씩 처리한다. 같은
  순수 경로는 상태 revision이 바뀌어도 2개 한도의 캐시로 재사용한다.
  카메라·노드 가시성·활성 층·입력 상태는 기존 오너가 계속 갱신한다.
  동일 지도 드로우마다 전체 층 복사본을 만들던 작업도 캐시 미스 때로 옮겼다.
- C: 전투 복귀 준비에서 정적 이미지 카탈로그를 유지한다. 전체 reset은
  카탈로그를 비우며, 재화 FX 해제와 BGM/reset/모달 정리는 기존대로 실행한다.
- D·UI-007: 폰트·번역 문자열·정확한 크기/너비/줄바꿈 조건을 키로 하는
  제한된 측정·배치 캐시를 사용한다. `Font.changed`가 캐시를 무효화한다.
  버튼/카드 hit rect, 글자 크기 결정 규칙, 위치, 색, 외곽선은 유지했다.
- D: 층 제목의 실제 크기 글자/외곽선은 로딩에서 층 하나씩 준비한다.
  교체 제목은 기존 자산 prewarm에서 현재 창 크기로 준비한다. 미표시
  임시 CanvasItem RID를 즉시 해제하며 최종 드로우는 기존 네이티브 API다.
  API 근거: [Font](https://docs.godotengine.org/en/4.6/classes/class_font.html),
  [RenderingServer](https://docs.godotengine.org/en/4.6/classes/class_renderingserver.html).
- E는 1단계 계측만 유지했다. 모션과 그림의 축소/수리는 하지 않았다.

## 수치 — 전체 예산과 부분 비용을 분리

3840×2160, Vulkan Mobile, 72fps 제한, 시드/시간 고정. `cold max`는 첫
20회 중 최대, `warm max`는 그 다음 120회 중 최대다. 아래 값은 ms다.

| 최종 관측 화면 | cold max | warm max | 전체 8ms |
|---|---:|---:|---|
| 로딩 준비 경로를 거친 층 제목 지도 | 13.175 | 4.269 | RED |
| 외부 교체 모달 | 10.845 | 0.741 | RED |
| UI-007 노드 모달 | 18.476 | 0.916 | RED |
| 보상 3장 | 153.037 | 7.158 | RED |

`--PrewarmMap`은 실제 flow의 `prewarm_new_run_map_render_step`을 숨겨진
캔버스에서 순차 호출한 뒤 동일 생산 드로우를 측정한다. 사용자의 전체
새 런/로드아웃 플레이를 재연한 증거는 아니다. 준비하지 않은 지도 대조는
167.061/3.805ms였다. 준비된 값과 대조의 차이를 한 커밋의 순수 인과량으로
읽으면 안 된다.

같은 첫 드로우 안에서 측정한 부분 비용:

| 부분 오너 | 1단계 첫 호출 예시 | 최종 첫 호출 | 해석 |
|---|---:|---:|---|
| 지도 모델 | 66.587 | 0.052 | C 로딩 준비 후 캐시 조회 |
| D 층 제목 전체 | 13.664 | 0.084 | 글자/외곽선 사전 준비 포함 |
| D 교체 텍스트 | 8.305 | 7.176 | 제목 준비·측정 캐시, 냉간 비용 잔존 |
| UI-007 버튼 텍스트 | 3.240 | 2.862 | 버튼 전체 화면 수용과 별개 |
| E backdrop + overlay | 0.094 | 0.051 | 수치만; 모션 변경 없음 |

E 수치는 기존 72fps reduced-LOD 경로다. 금박 원호/광선의 full-LOD 수용
근거로 사용할 수 없다. 교체/버튼 bitmap blit은 1단계에도 이미 매우 작았다.
보상 cold stats rows는 마지막 관측에서도 117.559ms였다. 해당 공통 스탯
오너의 수리를 D나 UI-007 변경으로 포장하지 않는다.

## 냉간 부트와 승리 — 남은 오너

최종 `phase2_prepare_owner_budget_red`는 사전 이미지 priming을 끄고 실제
부트 준비 함수를 **129회** 호출했다. 첫 전투 도착 callback은 1회였으며
고정 시드 59001과 기존 승리 준비 경로를 통과했다.

| 구간 | 최종 최대/비용 ms | 판정 |
|---|---:|---|
| 부트 한 호출 최대 | 96.394 | 24ms RED |
| 수호샘 의식 기존 협력식 준비의 한 호출 | 96.394 | 별도 절차 FX 오너 |
| 수호샘 `asset:statue` | 25.237 | 24ms RED, 이미지 복사/업로드 후속 |
| 지도 geometry 준비 한 호출 | 14.351 | 관측값 24ms 이내 |
| 승리 준비 전체 | 49.286 | 8ms RED |
| 그중 재화 FX 준비 | 46.731 | 별도 오너, 미수리 |
| 승리 전체에서 재화 FX 시간만 뺀 나머지 | 2.555 | 전체 수용을 뜻하지 않음 |

1단계의 이미지 사전 priming 조건에서는 부트 한 호출이 199.035ms였고,
분할 초기 후보에서는 최대 14.288ms였다. 하지만 priming을 끈 검사에서
수호샘 의식 준비가 306.429ms임을 발견했다. 기존 협력식 API 연결 후에도
조각 하나의 베이크가 최대 96.394ms여서 냉간 기준은 여전히 실패한다.
이전의 유리한 primed 값으로 최종 24ms를 주장하지 않는다.

남은 소유 경로:

1. `tower_guardian_spring_ritual_fx_host.prewarm_step` →
   `tower_guardian_spring_fx_texture_cache.prewarm_step` → 개별 Image.set_pixel
   베이크. 도입 `b5d3154ac`(CF). 기존 단계 API 연결까지만 했으며, 개별 절차
   조각 베이크의 오프라인화/세분화는 Claude 절차 FX 레인에 회신한다.
2. `tower_guardian_spring_presentation_asset_catalog._load_bitmap_once`
   (`source_png=true`)의 imported texture `get_image()`와 ImageTexture 생성.
   statue 25.237ms는 그대로 남았다. 그림/해상도를 낮추지 않았다.
3. `TowerScriptedEventCurrencyFxHost.prepare` →
   `PlazaCoinTradeFxRuntimeHost.ensure_ready`. 도입 `3c8e21682e`(SE-C).
   네 OFF 대상 밖의 준비·수명 오너로 1단계에서 분리했다. 범위 확대 답변이
   없어 별건 수리 회신 상태이며, 재화 FX 수명 코드는 수정하지 않았다.
4. 보상 공통 `RuntimePerkOverlayRenderer` 스탯 presenter의 냉간 rows 비용.
   실제 로드아웃에서 하위 오너 확정과 별도 수리가 남았다.

## 검증

- `feedback23_r1_static_cache_smoke`: 기준 커밋의 지도 바이트 해시 12개 일치,
  전역 RNG 보존 12개, 소비자 수정 격리 12개, 폰트 변경 무효화 통과.
  760×750 / 2020×1246 / 3840×2160에서 동기식/협력식 지도·카메라 모델이
  같고, revision-only 갱신이 순수 경로를 다시 만들지 않음을 확인했다.
- 역검증: 지도/줄바꿈 캐시 적중 분기를 임시 OFF하자 각각 12개 assertion이
  실패했다. wrapper exit 1, `PASS=0 FAIL=1`. 원복 후 GREEN을 재확인했다.
- 생산 경로: 지도 렌더, 수직 슬라이스/첫 전투/승리, 보상, D 크롬 253개
  사례, UI-007 7개 화면·2개 크기·7개 언어 스모크 통과. 최종 글자 준비
  변경 후 D/수직 슬라이스/새 캐시 스모크 `PASS=3 FAIL=0 TOTAL=3`.
- CI와 pre-push에 새 스모크를 함께 등록했다. nightly 전체 실행은 주장하지 않는다.
- 4K 실창 네 화면의 전후 RGBA 차이는 모두 **0**. 지도/외부 모달은 최종
  글자 준비 변경 후 다시 비교했다. 최종 지도 캡처를 육안으로도 확인했다.
  7개 언어 모두의 전후 Vulkan 캡처를 새로 수행한 것은 아니다.
- 마지막 전체 touched-path 경고 검사 13개 스크립트 GREEN. 이후 detail
  기록 변경 2개도 GREEN이다. headless load는 정상 종료/terminal을 확인했다.
  최종 라인: `Godot warning scan passed with no GDScript warnings.`,
  `Godot headless load check passed.`
- PowerShell 문법과 CI/pre-push 등록 일치 검사 통과. `git diff --check`는
  저장소의 정상 CRLF 정규화 설정으로 검사한다.
- `-RequireBudget` 실험은 native exit 0, serious 0, 생산 probe terminal이
  있어도 wrapper exit 1 / `FB23_R1_BUDGET_RED`를 냈다. 실행 성공과 예산
  성공을 구분하는 게이트다.

## 증거 위치와 재개 조건

공통 루트 `D:/tmp/fb23_r1/`. 각 실행 폴더의 `source.json`은 계측 시점의
HEAD와 변경 소스 SHA256, `wrapper.json`은 PID/우선순위/동반 프로세스를
보존한다. `measurements.json`, `prepare.json`, PNG와 native log를 함께 읽는다.

| 증거 | 폴더/파일 |
|---|---|
| 최종 지도·외부 모달 | `phase2_verified_prepared_map_4k`, `phase2_verified_external_4k` |
| 노드·보상 | `phase2_final_node_4k`, `phase2_final_reward_4k` |
| 최종 냉간 오너/예산 RED | `phase2_prepare_owner_budget_red` |
| 픽셀 비교 | `pixels_phase2_verified_map_title.json`, `pixels_phase2_verified_external.json`, `pixels_phase2_node.json`, `pixels_phase2_reward.json` |
| 역검증/복원 | `removed_static_cache_red.txt`, `restored_static_cache_green.txt` |
| 최종 생산 스모크 | `smoke_phase2_glyph_final.txt`, `smoke_geometry_reuse.txt`, `smoke_phase2_initial.txt` |
| 경고/로드 | `warning_phase2_final.txt`, `warning_phase2_owner_detail.txt`, `load_phase2_owner_detail.txt` |

모든 수치는 `diagnostic_only`다. 사용자의 에디터를 유지했고, 다른 레인의
headless/windowed Godot가 동반 실행된 기록도 있다. 이 문서의 최종 측정 중
자신의 Godot 검사를 겹쳐 실행하지 않았고, 플래그는 자기 토큰으로만 취득·반납했다.
다른 프로세스나 외부 플래그를 종료/삭제하지 않았다. 보상은 기존 Smasher
3장 fixture이며 사용자 Viper 실로드아웃과 동일하다고 주장하지 않는다.

관제탑은 위 별도 오너와 냉간 초과를 해결한 뒤, 플래그가 비고 경합 없는
새 프로세스에서 전체 예산을 재검증해야 한다. 현재 후보를 R1 성능 수용
완료로 착지시키는 근거는 없다.
