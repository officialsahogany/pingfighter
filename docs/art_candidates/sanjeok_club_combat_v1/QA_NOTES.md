# 산적 전투 시트 검수 기록

## 생성 분기

- 도트 원화: 정체성과 거대한 통나무 형태를 확인한 초기 비교안.
- 셀 채색 원화: 현재 대화창의 얼굴·수염·상투·호랑이 가죽을 이어받은 전신.
- 첫 공격 `attack`: 몸만 낮추고 방망이를 휘두르지 않아 공격용으로 반려.
- 첫 이동 `walk`: 손잡이가 프레임 왼쪽에 닿거나 잘려 반려(가장자리 비투명 픽셀 82개).
- 두 번째 공격 `attack_v2`: 실제 휘두르기는 있으나 무기·프레임 잘림으로 반려(가장자리 비투명 픽셀 881개).
- 여백 확대 `*_safe`: 원화에 AutoSprite 72% padding을 적용하고 새 캐릭터 원본으로 등록. 7개 시트 모두 가장자리 비투명 픽셀 0개.
- 세 번째 공격 `attack_safe`: 가장자리 검사는 통과했으나 14~19프레임에서 손잡이 쪽에도 굵은 머리가 생기는 무기 변형으로 반려. `attack_safe_impact_detail.png` 참조.
- 네 번째 공격 `attack_v4`: 양손 준비 포즈를 사용해 실제 휘두르기는 확보했으나 두 번 휘두르고 준비 자세로 돌아오지 않아 비교 자료로 보존.
- 최종 공격 `attack_v5`: 같은 양손 준비 포즈에서 한 번 크게 휘두르고 복귀. 무기 손잡이/머리 정체성과 전체 프레임 여백을 육안 검수한 뒤 채택. AutoSprite sheet `cmtxun52z0001hauubfcp5zgm`.

## 준비된 보조 동작

`prepared/`에 런타임으로 복사한 PNG·미리보기 GIF를 보존했다. 생성 원본은 5×5, 25프레임, 각 512×512이며, 실제 JSON 좌표를 검수 도구가 읽는다.

- 이동: 4×4, 16프레임, 256px 셀. 정면을 향한 하나의 이동 시트를 양쪽 방향에 쓰는 포도대장 방식에 맞춤. 좌우 미러를 만들지 않았다.
- 대기·공격·대시·기절·승리·패배: 각각 3×3, 8프레임, 256px 셀. 마지막 셀은 비어 있다.
- 보조 6동작은 고정 `(scale=0.5, tx=0, ty=0)`, 공격은 한 동작 전체에 `(0.54, -3, -7.2)`를 적용해 대기와 머리/발 위치를 맞췄다. 프레임마다 중심·몸 크기를 재조정하거나 보간하지 않았다.
- 공격 원본 인덱스 `[4,7,9,11,13,16,19,22]`, 출력 3번이 타격 자세다. 초기 공격 변환 `(0.55,-12.8,-11.4)`는 가장자리 검사를 실패해 폐기했으며 최종 변환은 통과했다.
- 얼굴/몸통은 산적 전신의 성인 비율을 유지했다. 152×152 렌더 사각형에 투명 여백이 포함되며 실제 전투 화면에서 얼굴·방망이·발과 HUD 간격을 확인했다.

## 적용 상태

`godot/assets/sprites/tower/combat/sanjeok/`에 7장을 추가했다. 에디터 포커스로 소유자 임포트를 완료했으며 headless import는 실행하지 않았다. 산적 전투의 기존 `stage=1, variant=podo` 규칙은 유지한다.

`battle_draw_playfield_scene_context`가 활성 조우 ID를 전달하고 `tower_sanjeok_combat_art`가 프리웜된 산적 텍스처로 actor 별칭 10개를 바꾼다. 일반/알 수 없는 조우, 다른 stage/variant에서는 이 외형을 선택하지 않는다. 축소 아이템 배율도 합성한다. 스테이지/결과 로더가 로딩을 담당하고 전투 draw에서 이미지 처리나 동기 로드는 하지 않는다. 포도대장 경로의 추가 메모리는 RGBA8 기준 최대 17.5MiB, mipmap 없는 무손실 import다.

## 검증

- 집중 smoke wrapper exit 0, `PASS=5 FAIL=0 TOTAL=5`: 새 산적 actor/renderer 7상태, 표시 ID/7개 언어, 기존 포도대장, 조우 catalog/registry 및 저장 복원.
- 조우 ID를 테스트 입력에서 제거한 의도적 역검증 wrapper exit 1, `PASS=0 FAIL=1 TOTAL=1`: 산적 texture/identity 단언이 실제로 실패했다. 프로덕션 파일을 토글하지 않았다.
- 변경 GDScript 7개 warning wrapper exit 0, `Godot warning scan passed with no GDScript warnings.` QA 확장 후 해당 파일 재검사도 exit 0.
- headless load wrapper exit 0, `[ApplicationQuitCoordinator] graceful headless shutdown complete`와 `Godot headless load check passed.`
- 첫 windowed/Vulkan wrapper exit 0: 760×750, 실제 부트→산적 조우 전환→7상태→점수판→저장 복원. actor 제거 역비교에서 3,084픽셀 변화. 로컬 캡처를 열어 크기·자세·잘림을 확인했다.
- 모든 프레임의 추가 Vulkan wrapper exit 0: `runtime_cells=64 restored_art=1`, actor 제거 역비교 3,080픽셀, BelowNormal 192회 확인. `qa/vulkan_all_cells.log`와 `qa/runtime_all_cells.png`에 증거를 보존했다. 64칸을 육안 검수했다.
- `collect_acceptance.py` exit 0: `sheets=7 cells=64 import_md5_match=7 edge_clipping=0 vulkan_cells=64`. 7 PNG의 prepared/runtime SHA-256 일치, 에디터 import source MD5 일치, 빈 마지막 셀, 가장자리 alpha를 확인했다. `runtime_acceptance.json`에 개별 해시를 기록했다.
- 작업 범위 `git diff --check` exit 0. 커밋·스테이징·푸시 없음.

## 증거의 범위와 기존 진단

- 실제 전투 renderer와 프리웜/복원 경로를 사용하되 상태와 프레임을 고정해서 캡처했다. GIF의 60ms 간격은 미리보기이며 실제 공 접촉 타이밍 또는 성능 측정 자료가 아니다. 기존 타격 이벤트/스킬/피격 판정의 시간은 변경하지 않았다.
- 인접 조우 테스트는 변경 대상 밖의 정산용 지도 아이콘 4개 누락 경고를 출력했다. Vulkan은 기존 RGB 포맷 변환 및 종료 시 ObjectDB leak 경고를 출력했지만 serious error 없이 wrapper를 통과했다. 이번 작업에서 해당 공용 시스템을 변경하거나 경고를 숨기지 않았다.
- 전체 작업 트리의 `git diff --check`는 무관한 `NanumBrushScript-OFL.txt` 두 줄의 trailing whitespace로 exit 1이다. 작업 범위 검사와 구분하며 기존 글꼴 파일은 수정하지 않는다.
