# NR-ART-1 rev4 런타임 승격 후보

사용자 승인 `8a41acf5e58421d07133410d2d1e339e89bfab00`의 PNG 5장을 **바이트 변경 없이** 런타임 경로로 승격했다. 브랜치는 `codex/smasher-pixel-cloud-fuller-20260914`. 본 트리를 편집하거나 push/착지하지 않았다. 착지는 관제탑 담당이다.

## 적용과 기준선

- idle/left/right: `hanmiryang_pixel_{idle,left,right}_v2_4x2_160.png` — 각 4×2 / 8프레임.
- attack_left: `hanmiryang_pixel_attack_left_v3_4x4_160.png`, attack_right: `hanmiryang_pixel_attack_right_v4_4x4_160.png` — 각 4×4 / 16프레임.
- 셀은 모두 160×160. 원본 캐릭터/발, 88×34 구름, 팔레트, 외곽선, 프레임 일관성은 승인본 SHA 일치로 보존했다. 기존 파일 삭제는 없다. 본 트리의 이전 런타임 PNG 5장도 승인 당시 원본 SHA와 일치한다.
- 픽셀 로더와 실제 소비 경로 `battle_smasher_sprite_paths.gd`를 함께 연결했다. 동기 로드·스레드 프리웜·온라인 idle 모두 기존 nearest 래퍼를 사용한다. `BattleResources._get_smasher_player_texture_specs()`가 새 경로를 프리웜 목록에 제공한다.
- **기준선 주의:** 아트 브랜치의 코드 기준은 9월 10일이었다. 착지된 `73f54a156`을 격리 브랜치에 병합한 커밋이 `0df65cd0e`다. 그 커밋에도 픽셀 로더/인셋/벽 슬라이드 기존 구현은 없었고, 본 트리의 미커밋 WIP에만 있었다. 필요한 기존 nearest·타이밍·소켓·벽 보정 부분을 한정해 포함했다. 비·감전·탑승 연출 등 다른 WIP는 포함하지 않았다. 소스별 본 트리/후보 해시는 [provenance.json](provenance.json)에 기록했다. 관제탑은 이 선행 구현 범위를 함께 검토해야 한다.

## 인셋 실측

기존 `tools/measure_player_sprite_body_insets.py`의 `measure()`를 사용했다. 5장별 `(4,2,8)` 또는 `(4,4,16)`과 셀 160을 명시하고, `alpha > 0` 경계를 측정했다. 기존 표의 다른 항목과 이전 버전 항목은 보존하고 새 5항목을 추가했다. 런타임 표의 비율은 아래 값을 160으로 나눈 값이다.

| 시트 | 좌 / 우 px | 위 / 아래 px | 프레임별 앵커 |
| --- | --- | --- | --- |
| idle v2 | 36 / 36 | 24 / 28 | 8프레임 모두 36 / 36 |
| left v2 | 36 / 36 | 28 / 30 | 8프레임 모두 36 / 36 |
| right v2 | 36 / 36 | 26 / 30 | 8프레임 모두 36 / 36 |
| attack_left v3 | 24 / 35 | 26 / 30 | 기존 정책의 시트 공통 앵커 |
| attack_right v4 | 34 / 24 | 18 / 30 | 기존 정책의 시트 공통 앵커 |

공격은 인접 프레임 이동량 10 / 12px로 기존 예산 6px를 초과하므로 공통 앵커를 사용한다. 구름 바닥/발 접점과 수직 인셋은 유지됐다. 패들·공 충돌 소스와 근두운 상태/컨트롤러는 `0df65cd0e` 대비 diff 0이며, 실창 draw 전후의 물리 패들 rect도 동일했다(GRT-059 표시 전용).

## 검증

- [스모크](smokes.log): **PASS=6 FAIL=0 TOTAL=6**, 래퍼 exit 0. 승격 실측 씰, pixel motion, pixel attack, nimbus ride, 2.5D override, 전체 player wall slide.
- [warning scan](warning_scan.log): 접촉 GDScript 20개, 진단 0, exit 0.
- [headless load](headless_load.log): 정상 종료 마커와 `Godot headless load check passed.`, exit 0.
- [반증](inset_negative.log): idle 좌 인셋을 0.225에서 0.250으로 변조하자 `measured horizontal inset`로 exit 1. [복원 검사](inset_restored.log)는 exit 0.
- [에디터](editor_import.log): 실제 Windows/Vulkan 에디터 포커스를 확인한 뒤 5장 `reimport_files`. `.import`, `.ctex`, `.md5` 물질화 및 source MD5 일치. 헤드리스 `--import` 사용 없음. 래퍼 exit 0.
- PNG 5장: 인덱스 LFS 포인터 OID = 작업 파일 SHA256 = LFS 실물 SHA256 = 승인본 SHA256. 캐시와 원본 해시는 [provenance.json](provenance.json).
- [실창 래퍼](vulkan_wrapper.log): exit 0, 실제 `main.tscn` 및 생산 컨트롤러/렌더러, 760×750 캡처 6장. [프레임 기록](runtime_frames.json)의 새 시트 경로와 알파 좌우 경계를 확인했다. 종료 시 `ObjectDB instances leaked` 경고는 [원시 로그](godot.log)에 남아 있으며 SCRIPT ERROR/ERROR는 없다.
- 최종 인덱스 `git diff --cached --check`: exit 0. 임포트 캐시·LFS 실물화 잡음은 커밋 대상에서 제외했다. 증거 로그는 메시지를 유지하면서 UTF-8/LF로 정규화했다.

초기 격리 캐시 누락으로 발생한 폰트/기존 아트/음성 오류는 source·import 해시가 일치하는 등록 작업 트리의 해당 파일만 준비해 해소했다. 전체 `.godot` 복사나 공유 캐시는 사용하지 않았다. 최종 캐시 계획은 6GiB이며 캐시 실물은 커밋하지 않는다.

## 실창 확인

[지상 idle](ground_idle.png) · [근두운 비행](nimbus_flight.png) · [지상 왼쪽 벽](ground_left_wall.png) · [지상 오른쪽 벽](ground_right_wall.png) · [비행 왼쪽 벽](flight_left_wall.png) · [비행 오른쪽 벽](flight_right_wall.png)

지상과 비행에서 발이 구름 위에 서 있으며, 양쪽 벽에서는 구름의 실제 알파 경계가 벽에 닿는다. 논리 경계 측정은 왼쪽 0 / 오른쪽 760, 오차 <0.05px다. 패들은 계속 155×50이다.
