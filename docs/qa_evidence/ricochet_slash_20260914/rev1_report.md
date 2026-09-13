# RS-1 rev1 — R1·R2 완료 후보

기준 후보는 `c0defc65f96752936f9c10066b09fa819228d89b`, 브랜치는 `codex/viper-ricochet-slash-20260914`, 작업 트리는 `E:/claude_tmp/bosspong_sound_gate_db055c3e1`이다. R1·R2를 후속 커밋으로 인계하며 새 SHA는 최종 응답에 기록한다. 본 트리 편집·통합·푸시·이력 재작성은 하지 않았다. 착지는 관제탑이다.

## R1 — 승인된 오브·비급 납품

rev1 R1의 승인을 적용해 기존 v1 원본을 보존하고 다음 파일을 납품했다. 기존 코드의 등록 경로는 그대로다. README의 비급 목적지만 `skills/`에서 `perks/`로 정정했다.

| 종류 | PNG | 규격·후처리 |
| --- | --- | --- |
| 오브 | `godot/assets/sprites/skills/viper_ricochet_slash_skill_orb_imagegen_v1.png` | RGBA 256×256, 승인 원본 1254×1254를 ffmpeg Lanczos로 축소 |
| 비급 | `godot/assets/sprites/perks/viper_ricochet_slash_manual_icon_imagegen_v1.png` | RGBA 248×248로 축소 후 투명 256×256 중앙 배치; 월담야습 비급과 같은 규격 |

두 파일은 같은 이름의 `_manifest.json`과 에디터가 물질화한 `.png.import`를 갖는다. manifest에는 `dimensions`, `runtime_path`, 원본 SHA-256, 생성·승인 출처, 후처리 명령, alpha 경계 및 출력 SHA-256을 기록했다. `godot/tools/prepare_ricochet_slash_icons.ps1`로 재현할 수 있다. 승인된 그림·테두리·alpha를 유지하며 새 이미지 생성이나 가장자리 재마스킹은 하지 않았다. 네 모서리 alpha는 모두 0이다.

`run_ricochet_slash_editor_import.ps1`은 이 격리 트리의 `.godot/rs1_rev1_editor_*` 아래 두 자산만 둔 작은 에디터 프로젝트를 만든다. 동일한 `res://assets/...` 경로와 기존 월담야습 import 설정을 사용한다. 비헤드리스 에디터의 실제 포커스를 확인하고 `EditorFileSystem.reimport_files`로 재임포트한 뒤, 소스 해시를 대조해 완성된 sidecar와 독립 캐시 파일을 격리 트리에 복사했다. 해당 API는 외부에서 변경한 파일의 재임포트를 지원한다. [Godot EditorFileSystem 문서](https://docs.godotengine.org/en/stable/classes/class_editorfilesystem.html#class-editorfilesystem-method-reimport-files)

성공 로그 `rev1_editor_import.txt`:

```text
RS1_EDITOR_PID=42500 PRIORITY=BelowNormal
RS1_EDITOR_FOCUS focused=true display=Windows
RS1_EDITOR_TEXTURE path=res://assets/sprites/skills/viper_ricochet_slash_skill_orb_imagegen_v1.png size=(256.0, 256.0)
RS1_EDITOR_TEXTURE path=res://assets/sprites/perks/viper_ricochet_slash_manual_icon_imagegen_v1.png size=(256.0, 256.0)
RS1_EDITOR_IMPORT_OK textures=2 focus_reimport=true
RS1_EDITOR_WRAPPER_PASS exit=0 assets=2
```

headless `--import`는 실행하지 않았다. 본 트리의 사용자 에디터 PID 49404는 그대로 유지했다. 작업 에디터는 자기 프로젝트만 처리하고 종료했다.

## 기능·경고·시각 검증

- `rev1_smokes.txt`: wrapper exit 0, **PASS 3 / FAIL 0**. 신규 스모크는 **474 checks / 0 failures**이며 `wall_leap_slash_facing_smoke`, `perk_fusion_character_skill_edge_smoke`도 통과했다.
- 레그 16은 실제 두 등록 경로의 `FileAccess.file_exists`, `ProjectResourceLoader.load_texture != null`, `get_size == (256,256)`을 단언한다. 오브 등록표 일치, unlock 별칭과 실제 `RuntimePerkIconRenderer.has_icon` 경로도 확인한다.
- `rev1_warnings.txt`: 접촉 GDScript 3개(test, 에디터 플러그인, 아이콘 QA)의 warning scan wrapper exit 0, 경고 0.
- `rev1_icons_vulkan.txt`: wrapper exit 0. Vulkan 1.4.325 / Forward Mobile / RTX 5070, 760×750, content scale disabled, 실제 아이콘 렌더러 8회 draw 성공.
- `08_icons_32_96px.png`: 오브·비급을 32px와 96px에서 어두운 바탕·밝은 바탕에 표시했다. 승인된 강철빛 궤적과 책 구조를 확인했고, 비급의 기존 unlock 배지도 유지된다. 전체 전투 VFX 실플레이 승인 범위는 아니다.

## 실제 누락 경로 반증

`runtime_perk_icon_renderer.gd`의 비급 등록 경로 한 곳을 `rs1_rev1_missing_manual_counterproof.png`로 임시 변경했다. `rev1_reverse_missing_path.txt`의 wrapper exit는 **1**이었다.

```text
RS1 checks=473 failures=3
WARNING: Missing runtime perk icon at res://assets/sprites/perks/rs1_rev1_missing_manual_counterproof.png
ERROR: leg16 registered icon exists: res://assets/sprites/perks/rs1_rev1_missing_manual_counterproof.png
ERROR: leg16 production loader returns icon: res://assets/sprites/perks/rs1_rev1_missing_manual_counterproof.png
ERROR: leg16 production icon cache loads: unlock_ricochet_slash
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

반증을 복원한 `rev1_restored.txt`는 **474 checks / 0 failures**, wrapper exit 0이다. 두 런타임 경로 등록 파일은 기준 후보와 byte-equivalent Git diff 0이며 임시 결함이 남아 있지 않다.

## headless load 경고 grep

표준 `./tools/run_headless_load_check.ps1`을 격리 트리에서 실행했다. `rev1_missing_icon_grep.txt`는 완성된 원본 로그에 대한 아래 명령 결과다.

```text
rg --encoding utf-16 -n -F "Missing runtime perk icon" E:/claude_tmp/rs1_rev1_headless_after.log
rg_exit=1
matches=0
```

`rg` exit 1은 검색 일치가 없다는 뜻이다. 실제 로더·캐시를 통과한 레그 16 및 위 반증과 함께 확인했다. 전체 load wrapper는 **exit 1**, engine은 graceful exit 0이었다. 기존 미실물화 loading/UI 자산 등에서 오류가 남아 있어 전체 프로젝트 GREEN으로 분류하지 않는다. 앞선 후보 상태의 같은 wrapper도 exit 1이었고, 기존 loading 자산·sidecar는 기준 후보에서 변경되지 않았다. 상세 원문은 `E:/claude_tmp/rs1_rev1_headless_after.log`, 저장된 발췌는 `rev1_headless_excerpt.txt`다.

## R2 — PNG를 새 커밋에서 LFS로 전환

`.gitattributes`에 지시문의 두 규칙을 추가했다.

```gitattributes
docs/qa_evidence/ricochet_slash_20260914/*.png filter=lfs diff=lfs merge=lfs -text
docs/art_candidates/viper_ricochet_slash/**/*.png filter=lfs diff=lfs merge=lfs -text
```

기존 후보 2장·기존 캡처 7장을 정확한 경로로 다시 정규화해 stage했다. 두 신규 런타임 PNG와 rev1 캡처를 포함한 대상 **12개 PNG 모두** LFS 포인터 여부, oid와 실제 파일 SHA-256 일치를 검증했다. 기존 후보·캡처 9개의 실제 픽셀 파일은 `c0defc65f`의 raw 블롭과 SHA-256이 동일하다. 과거 커밋의 raw 블롭은 이력에 남으며 재작성하지 않았다. `rev1_lfs.txt`에 네 아이콘 경로와 전체 대상 검증을 기록했다. 정확한 36개 경로만 stage했고 `git diff --cached --check`는 exit 0이다.

## 범위·인계

R1 접촉 파일은 승인 PNG 2개·manifest 2개·import 2개, 후보 README, 레그 16, 납품 및 에디터 import 도구, 아이콘 시각 QA와 기존 QA wrapper의 `-IconsOnly` 선택지다. R2는 `.gitattributes`와 기존 9개 PNG의 저장 형식이다. 이 보고서와 rev1 증거를 함께 인계한다. `.godot` 및 scratch 에디터 프로젝트는 커밋하지 않는다.

R3는 관제탑의 착지 메모로 유지한다. 기존 월영참 후속기 RED, 프리웜 환경 분류 및 Claude VFX 후속은 이번 R1·R2 코드 변경 범위에 넣지 않았다. [기존 report.md](report.md)의 승인 대기·회귀 분류는 `c0defc65f` 당시 기록이며, 현재 아이콘 승격 상태는 이 rev1 보고서를 따른다. 최종 착지·통합·푸시는 관제탑이 처리한다.
