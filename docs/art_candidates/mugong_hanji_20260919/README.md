# 무공 한지 수채화 — 정지 19종 + 시트 9종 전달

상태: **review_pending / 격리 브랜치 배선 완료, 본 트리 미착지**.
17종 승인과 2종 수정 후 시트 진행 지시에 따라 작업했다. 종이 톤은 승인된 RGB 216/195/166 계열을 유지했다.

## 결과

- 황금 궤적: 금속 정반사를 없앤 **무광 황토 공**, 돌에서 튀는 궤적 유지.
- 허실쌍투: **고리 없는 곧은 비수 + 자주색 잔영**. 쿠나이 손잡이 제거.
- 나머지 17종의 승인된 중심 형상·종이 톤 유지. 일반은 붉은 낙관, 희귀는 얇은 무광 금박.
- 정지 10종은 256², 희귀 fallback 7종은 128², 특수 fallback 2종은 512².
- 희귀 7종: 1024×128, 가로 8프레임, 250ms. 풀게이징·원숭이은혜: 4096×512, 가로 8프레임, 110ms.
- 모든 시트의 프레임 0과 정지 fallback은 **RGBA 바이트 단위 동일**.
- 캐릭터 눈·사지, 종이·낙관·금박·외곽 알파를 고정. 안료/영기 안에서만 작은 움직임 유지.

[최종 19종 96·48·32px](final_gallery_all19.png) · [72프레임 전체](final_all72_frames.png) · [초식·워시와 비교](final_style_comparison.png)

기존 대비: [1](final_comparison_01.png) · [2](final_comparison_02.png) · [3](final_comparison_03.png) · [4](final_comparison_04.png)

생산 렌더러 Vulkan: [1920×1080 카드](runtime_qa/1920x1080_page_4.png) · [TAB 합일 툴팁](runtime_qa/1920x1080_page_6.png) · [2020×1246 카드](runtime_qa/2020x1246_page_5.png).
각 해상도에 전체 아이콘 1장, TAB+선택 카드 5장, 합일 툴팁 4장을 보관했다.

## 제작·후처리

정지 원화는 built-in imagegen으로 만들고 두 수정본을 v2로 보관했다. 시트의 실제 움직임은 **AutoSprite MCP**에서 생성했다.
총 11회(turbo 5 credits × 11 = 55): 9종 채택. 이중 촉매의 유리 방울과 허실쌍투의 추가 3D 비수 take는 각각 기각 후 재생성했다.

`pack_autosprite.py`는 고정된 승인 원판 위에 **AutoSprite 현재 프레임 − AutoSprite 프레임 0**의 RGB 차이만 고정 영기 마스크 안에 적용한다.
실제 영상의 안료 변화만 보존하고 코덱의 상수 색차·종이 흔들림·눈 깜박임을 제거하는 후처리다.
새 시간 함수, 확대/축소 애니메이션, 역재생, 보간 프레임, 손으로 만든 모션은 없다.
전 프레임에 동일 좌표와 동일 축소 변환을 사용했다. 움직임은 절제되어 있으며 32px에서는 매우 미세하다.

알파 1–2/255 잔여물을 제거하고 premultiplied Lanczos로 축소했다. 축소 시 셀 끝에 생긴 3–4/255 ringing도 제거했다.
원판 밖 RGB/알파는 0, 중앙 알파는 0.95 이상, 전 프레임의 알파는 동일하다.

- [최종 파일·소스·시트 SHA/계약](final_manifest.json), [기존 경로 교체 전후 SHA](runtime_promotion.json)
- [AutoSprite asset/job ID·프롬프트·기각 이유](autosprite_provenance.json)
- [정지 생성 원문](sources.json), [2종 수정 기록](revision2_sources.json), [알파/크기 준비](prepared_manifest.json)
- `manifest.json`, `gallery_all19.png`, `comparison_*.png`, `audit_sources.py`는 **v1 원화 검토 단계 역사 자료**다. 최신 판정에는 `final_*`와 `runtime_qa/`를 사용한다.

## 런타임·검증

`RuntimePerkIconRenderer`의 기존 28개 경로에서 PNG를 교체했다.
ID·rarity·슬롯·기능·간격·시트 우선·프리웜 등록·바나나 VRAM 임포트 예외는 유지했다.
생산 `.gd` 로직 변경은 없다. 변경 코드는 검증 2종, 검증 래퍼, 기존 합일 씰의 크기/목록 계약 갱신이다.

| 검증 | 결과 |
| --- | --- |
| 소스/임포트 MD5 및 산출물 | **28/28 최신**, `import_barrier.json` |
| `mugong_hanji_watercolor_icon_smoke` | 통과: 정지19·시트9·fallback9·프레임 경계/루프/정지 LOD·프리웜28·바나나 실제 압축 텍스처 |
| `perk_fusion_byproduct_icon_smoke` | 통과. 21개 가정을 현재 23개(14+승격 인장2+예약6+은퇴1)로 갱신. 예약/은퇴 64px 검사는 유지 |
| `perk_fusion_icon_runtime_smoke` | 통과 |
| `perk_fusion_result_icon_prepare_smoke` | 통과 |
| 경고 스캔 | 변경 `.gd` 3개, 경고 0 |
| 헤드리스 로딩 | 통과, graceful headless shutdown complete + wrapper exit 0 |
| Vulkan | RTX 5070 / Forward Mobile, 1920×1080·2020×1246 생산 icon/TAB grid/choice card/fusion tooltip |
| 독립 비교표 Vulkan | 1600×1000 통과 |

Vulkan은 **생산 렌더러를 사용하는 검증 장면**이다. 진행 중인 실제 플레이 세션 전체를 재현한 것은 아니다.
선택 카드에는 검토용으로 19종 모두 표시했다. 실제 TAB에서는 보유 무공과 합일 아이콘을, 합일 부산물은 실제 툴팁 경로에서 확인했다.
기존 대비 합성표는 역사적 카드 캡처와 소켓 함수 사본을 사용하는 아트 비교 자료이며 런타임 증거와 구별한다.

### 별도 BASELINE RED

격리 에디터의 전체 스캔은 엔진 exit 0이었지만 기존 테스트 파싱 오류 11줄 때문에 래퍼가 **exit 1**로 실패했다.
아래 테스트/fixture와 관련 의존성은 기준 HEAD와 동일하며 이번 변경에 포함하지 않는다.

- `tests/support/tower_ascent_resume_entry_fixture.gd`: 부모 `begin(...)` 시그니처 불일치
- `tests/smasher_cloud_rev4_windowed_qa.gd`: 부모 `_capture(String) -> Image` 시그니처 불일치
- `tests/smasher_void_phantom_smoke.gd`: 기존 `VOID_PHANTOM_REVEAL_DASH_MAX_DISTANCE` 참조
- `tests/tower_ascent_run_settlement_smoke.gd`: coroutine 호출의 `await` 누락

전체 에디터 스캔을 GREEN으로 보고하지 않는다. **28종 임포트 최신 상태와 요청 범위의 4스모크·경고·헤드리스·Vulkan은 별도 통과**다.
전체 nightly는 실행하지 않았다. 원본 로그와 기준 동일성은 `validation_receipt.json` 참조.

## 착지 경계

- 브랜치: `codex/mugong-hanji-watercolor-20260919`
- 격리 경로: `D:/codex_tmp/bosspong_mugong_hanji_20260919`
- 기준 부모: `fc8625bce57558e5bd9a214c8e6882c213a1b53e`
- 본 트리 편집·착지·push 없음. 워시 51종/초식 통합본은 수정하지 않았다.
- 관제탑에서 커밋과 아트를 검수 후 착지한다. 최종 커밋 SHA는 전달 메시지에 기록한다.
- 본 트리 착지 뒤 그 프로젝트의 에디터 재임포트와 새 플레이 확인이 필요하다. 격리 캐시를 본 트리에 복사하지 않는다.

재현: `prepare_stills.py` → `pack_autosprite.py` → `promote_isolated.py`(이 격리 경로만 허용) → 창 모드 임포트 → `audit_imports.py` → 집중 스모크/경고/헤드리스 → `godot/tools/run_mugong_hanji_qa.ps1`.
생성 원화와 AutoSprite raw sheet/atlas/video는 후보 폴더 및 생성 원본 경로에 보존했다.
