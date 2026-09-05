# 배치 E 수정2 — 로딩 페이싱 제거 및 렌더 구간 진단

**판정: 페이싱 제거 효과와 재활성화 RED는 확인했지만 E2-3 수락은 미달이다.**
수정 후 프레임 p50은 3/3 13.89ms다. 로딩 벽시계는 57.046 / 49.908 /
29.506초로, ≤45초는 1/3만 충족했다. 기존 부트/임포트 스모크 2종도 기준선과
동일하게 RED다. 후보 착지와 실플레이 수락을 주장하지 않는다.

## 변경 범위

- 후보: `codex/stutter-e-rev2-4599f042c`, 기준 `4599f042c`.
- 편집: `D:\codex_tmp\bosspong_stutter_e_rev2_4599f042c` sparse 트리.
- 실행: 지정된 `D:\codex_tmp\bosspong_g_gate_4e6817c99` @ `9d5817bfe` 재사용.
- 실행 소스는 게이트 기준선에 이번 Godot 변경 경로를 적용한 구성이다.
  후보 기준 `4599f042c`의 무관 변경까지 게이트에 동기화하지 않았다.
- 원시 증거: 게이트의 `godot/.godot/codex_captures/`.
- 게이트/분석 로그: `D:\tmp\stutter_audit_0902\e_rev2_20260905`.
- 본 트리 편집, 착지, 푸시는 하지 않는다. 사용자 소유 프로세스를 종료하지 않는다.

검증한 Godot 스크립트 10개는 후보와 게이트의 LF 정규화 본문이 모두 일치했다
(`validated_source_sha256.json`). 측정/검증 종료 후 게이트의 소스는 원래
`9d5817bfe` 상태로 복원하고 임포트 캐시 및 원시 증거를 유지한다.

로딩 페이싱 컨트롤러와 UID, 셸 진입/유지/복원 연결, 인트로 및 전투 프레임의
복원 호출을 제거했다. 셸의 기존 종료 정리는 유지한다. 예산은 기존
`battle_boot_warmup_controller.resolve_loading_frame_budget_usec`에 위임한다.
일괄 수확, 다음 스텝 선요청, 인트로 병렬 준비와 폴백은 유지한다.

기존 `stutter_e_rev1_loading_pacing_smoke.gd` 이름은 유지하고 내용을 전환했다.
실제 셸의 `_ready` → `_run_boot_warmup_step` → `_exit_tree`를 실행해
0/60/72/144 FPS, 물리 틱, VSync 보존과 24ms 예산 위임을 확인한다.
G4 캡 핀 구현 및 `loading_pacing_observed`는 그대로이며, G 스모크는
제거된 오너와 이전 오너의 호환 픽스처 양쪽을 검증한다.
삭제된 스모크가 없으므로 CI/pre-push 등록 목록은 변경하지 않았다.

## 측정 계약

`run_stutter_g_matrix.ps1 -Matrix attribution`에 반복 횟수, 공통 셰이더 시드,
렌더 분리 계측 및 워밍업 경계 종료 옵션을 추가했다. 기본 실행 경로는 유지한다.
`-StopAtWarmup`은 실제 캐릭터 선택 확정과 워밍업 완료 경계까지 동일하게 실행한
뒤 종료한다. 로딩 완료 후 긴 인트로 구간은 이번 수락 지표에 포함하지 않는다.
픽셀 캡처와 파일 직렬화는 측정 구간 뒤에 수행한다.

모든 레그는 새 프로세스, 실제 smasher/champion/S1 확정 경로, 1초 선택 유휴,
Windows/Vulkan Forward Mobile, Godot 4.6.2, RTX 5070 조건이다.
셰이더 시드는 첫 매트릭스
`stutter_g_matrix_28220_20260905021138452/shader_seed`로 고정한다.
각 매트릭스는 임포트 파일명/크기/수정시각 매니페스트 불변을 검사한다.
수락 데이터는 독립 단조시계의 `selection_to_warmup_frames`를 사용한다.
렌더 서버 합계는 같은 경계 안에 완전히 포함되는 pre_draw → post_draw 이벤트다.

첫 실행의 게이트 래퍼는 이후 착지된 종료 누수 분리 처리 수정이 없었다.
엔진 exit 0에도 종료 RID/Shader 누수 8건으로 wrapper exit 1이었다.
관제탑이 이미 착지시킨 래퍼 처리를 게이트에만 반영했다.
이 실패 레그와 companion이 관측된 레그는 수락 데이터에서 제외한다.

## E2-2 계측의 한계

- `render_server_frame`: 기존 CPU 단조시계 구간.
- 뷰포트 GPU/CPU 시간: RenderingServer의 지연된 완료 샘플.
- RD 시간: 렌더 스레드에서 `get_captured_timestamps*`를 읽고 RD frame ID로 중복 제거.
  원시 첫/끝 타임스탬프와 라벨을 함께 저장한다.
- 텍스처: 실제 CPU 캐시 커밋 횟수와 `width * height * 4` 메타데이터 추정량.
  압축/밉맵을 반영한 전송량이 아니며 이미지 읽기나 GPU 동기화를 추가하지 않는다.
- present/acquire 대기와 실제 GPU 업로드 횟수/바이트: 공개 API에서 관측하지 못했으므로
  JSON에 `null`과 사유를 기록한다. 나머지 시간을 present 대기로 간주하지 않는다.

Godot 4.6.2의 Vulkan GPU 타임스탬프는 ns, CPU 타임스탬프는 us다.
일부 API 문서의 GPU us 표기 대신 해당 엔진 버전 소스와 엔진의 프로파일 변환식을
따라 변환했다:
[Vulkan timestamp 변환](https://github.com/godotengine/godot/blob/4.6.2-stable/drivers/vulkan/rendering_device_driver_vulkan.cpp#L5352),
[RenderingServer 변환](https://github.com/godotengine/godot/blob/4.6.2-stable/servers/rendering/rendering_server_default.cpp#L125).

## 검증 결과

### 전후 3+3 및 재활성화 1레그

아래 7개는 모두 companion 0, engine exit 0, wrapper exit 0, serious error 0,
이벤트/렌더 버퍼 overflow false다. 종료 시 누수 8줄은 래퍼의 별도 필드에 남아 있다.
실측 전체 프레임의 p50/p95를 사용하며 엔진 delta의 상한 보정을 사용하지 않았다.
Render 합은 다른 CPU 라벨과 중첩될 수 있으므로 합산하여 벽시계를 재구성하지 않는다.

| 소스 상태 | 레그 | 벽시계 s | 프레임 p50 ms | p95 ms | n | render_server_frame 합 s |
|---|---:|---:|---:|---:|---:|---:|
| 수정 전 ON | B1 | 47.518 | 35.024 | 54.693 | 1705 | 33.808 |
| 수정 전 ON | B2 | 46.672 | 35.124 | 54.075 | 1691 | 33.263 |
| 수정 전 ON | B3 | 94.254 | 36.296 | 145.786 | 1552 | 79.234 |
| 수정 후 제거 | A1 | 57.046 | 13.891 | 35.463 | 2990 | 0.787 |
| 수정 후 제거 | A2 | 49.908 | 13.890 | 34.324 | 2831 | 0.719 |
| 수정 후 제거 | A3 | 29.506 | 13.891 | 30.292 | 1756 | 0.628 |
| 원본 코드 복원 ON | R1 | 99.756 | 44.207 | 74.879 | 2352 | 65.240 |

벽시계 평균은 62.815 → 45.487초, 27.6% 감소했다. 다만 B3의 큰 편차가 평균에
영향을 주며, A1은 B1보다 느리다. 평균 개선을 3/3 절대선 수락으로 대체하지 않는다.
R1은 실제 셸/인트로/프레임 흐름과 컨트롤러를 원본으로 복원한 새 프로세스다.
p50 ≥36ms 조건을 44.207ms로 충족했다. 그 뒤 제거본을 다시 적용하고 스모크를 통과했다.

원시 디렉터리(앞에 게이트의 `godot/.godot/codex_captures/`를 붙인다):

| 레그 | 디렉터리 |
|---|---|
| B1 | `stutter_g_44648_20260905025010327` |
| B2 | `stutter_g_38132_20260905025136756` |
| B3 | `stutter_g_30732_20260905025232786` |
| A1 | `stutter_g_42164_20260905025457585` |
| A2 | `stutter_g_33480_20260905025609715` |
| A3 | `stutter_g_5256_20260905030321665` |
| R1 | `stutter_g_44584_20260905025954555` |

각 디렉터리는 `loading.json`, `run.json`, `events.tsv`,
`render_breakdown.tsv`, `rd_timestamps.json`, `wall_frames.tsv`,
`wrapper_output.log`, `probe_boundary.png`를 포함한다.
정리본: 증거 폴더의 `comparison_run_manifest.json`, `comparison.json`,
`summarize.py`. 스크린샷은 로딩 완료 뒤 실제 시작 카드 화면을 확인했다.
실제 캡처는 3072×1670이며, 명령행 760×750만으로 실제 창 크기를 단정하지 않는다.
760×750 해상도 전용 비주얼 수락이나 전체 플레이 완료는 이 캡처로 증명하지 않는다.

정본을 포함하는 매트릭스의 최종 라인은 모두 다음 형식이며 프로세스 exit 0이다:
`STUTTER_G_MATRIX_COLLECTED exit=0 matrix=attribution legs=N acceptance=diagnostic_only output=...`

| 매트릭스 디렉터리 | N | 정본 레그 |
|---|---:|---|
| `stutter_g_matrix_40772_20260905024647994` | 3 | 세 번째 B1 |
| `stutter_g_matrix_2508_20260905025133225` | 2 | B2, B3 |
| `stutter_g_matrix_12940_20260905025450441` | 3 | A1, A2 |
| `stutter_g_matrix_26140_20260905025950802` | 1 | R1 |
| `stutter_g_matrix_49864_20260905030317846` | 1 | A3 |

이 다섯 매트릭스의 `imported_before.tsv` SHA-256은 모두
`81ced0b78b87574b9e66f19ffb71c2134b9d196818858019e74bdb8e860de9c9`로 동일하다.
각 레그 뒤 매니페스트 불변 검사도 통과했다. 셰이더 시드는 동일 지정 디렉터리에서
매 레그 복원했다.

### E2-2 분리 라벨: R1 ON 대 A1 OFF

| 라벨 | R1 ON | A1 제거 | 해석 |
|---|---:|---:|---|
| render_server_frame p50 / 합 | 36.685ms / 65.240s | 0.150ms / 0.787s | 기존 프레임 구간 |
| 뷰포트 CPU p50 / p95 | 0.019 / 0.181ms | 0.022 / 0.178ms | 지연 완료 샘플 |
| 뷰포트 GPU p50 / p95 | 0.051 / 0.055ms | 0.031 / 0.056ms | 관측 뷰포트 범위 |
| RD GPU marker span p50 / p95 | 0.052832 / 0.059040ms | 0.031232 / 0.056672ms | RD frame 중복 제거 |
| RD 유효 frame 수 | 672 | 2988 | 중복 지연 샘플은 합계에서 제외 |
| CPU 텍스처 캐시 커밋 수 / CPU 합 | 179 / 0.885ms | 187 / 0.702ms | 실제 오너 `store_texture` 호출 |
| 커밋 텍스처 RGBA8 base 추정 bytes | 6,547,277,328 | 6,648,429,072 | GPU 전송량 아님 |
| 텍스처 생성 제출 수 / CPU 합 | 301 / 45.258ms | 296 / 34.367ms | 기존 생성 제출 라벨 |
| pre_draw→post_draw 안의 CPU 캐시 커밋 | 0 | 0 | 비동기 GPU 업로드 0을 뜻하지 않음 |
| acquire/present 대기 | 미관측(null) | 미관측(null) | 직접 타이머 미노출 |
| 실제 GPU 업로드 커밋 수/bytes | 미관측(null) | 미관측(null) | 추정량으로 대체하지 않음 |

**결론은 미확정이다.** 관측된 `vp_begin_...` → `vp_end_...` GPU 작업 시간은
36ms를 설명하지 못하지만, 이 범위는 장치 전체/전송 큐/스왑체인 대기를 포괄하지
않는다. present 대기, GPU 포화, 업로드 중 하나로 확정할 증거는 없다.
확정 가능한 GRT 후보 근거는 이 환경에서 로딩 캡 상승이 렌더 프레임 구간을
악화시키고, 제거 및 재활성화로 효과가 반전된다는 점이다.

### 표준 게이트

로그는 `D:\tmp\stutter_audit_0902\e_rev2_20260905`에 있다.

| 검증 | wrapper exit | 최종 증거 |
|---|---:|---|
| game_audio_stage_bgm_audio_owner_smoke | 0 | `All Godot smoke tests passed.` |
| battle_boot_resource_prewarm_smoke | 1 | `Smoke summary: PASS=0 FAIL=1 TOTAL=1`, 아래 기준선 2단언 |
| venom_mist_boot_prewarm_smoke | 0 | `All Godot smoke tests passed.` |
| stutter_b_boot_warmup_smoke | 0 | `All Godot smoke tests passed.` |
| stutter_e_loading_wallclock_smoke | 0 | `All Godot smoke tests passed.` |
| stutter_e_rev1_loading_pacing_smoke | 0 | 최종 새 프로세스 3회 연속 `ok` |
| stutter_g_loading_diagnostics_smoke | 0 | `stutter_g_loading_diagnostics_smoke: ok` |
| battle_frame_flow_perf_labels_smoke | 0 | `battle_frame_flow_perf_labels_smoke: ok` |
| render_fps_cap_settings_smoke | 0 | `render_fps_cap_settings_smoke: ok` |
| project_resource_loader_import_preference_smoke | 1 | 기준선과 동일한 sidecar 누락 28건 |
| 수정 경로 경고 스캔 | 0 | `gd_warning_scan: checked 10/10`, `Godot warning scan passed with no GDScript warnings.` |
| 헤드리스 로드 | 0 | `[ApplicationQuitCoordinator] graceful headless shutdown complete`, `Godot headless load check passed.` |
| 하네스/락스텝 | 0 | `agent harness verification: ok` |
| diff --check | 0 | 공백 오류 없음 |

E 계열은 **5/6 GREEN**, 추가 형제를 포함한 고유 스모크는 **8/10 GREEN**이다.
전체 nightly나 전체 CI를 실행했다는 뜻은 아니다.
최종 복원 확인은 `final_focused_green.log`의
`Smoke summary: PASS=5 FAIL=0 TOTAL=5` / `All Godot smoke tests passed.`다
(페이싱 스모크 3회 + G 진단 + 프레임 라벨).
역검증은 `reverse_final_smoke.log`에서 wrapper exit 1,
실제 셸의 캡 변경·2.5ms 예산·종료 시 스냅샷 복원이 보존 단언을 깨뜨렸다.

기준선과 후보에 동일하게 남는 부트 단언:

- `loading-screen textures should use the staged threaded path instead of freezing step zero`
- `the shared impact burst cache must not repeat an 18-ray search for every boot-time pixel`

`baseline_battle_boot_resource_prewarm_smoke.log`와 후보 로그의 ERROR 두 줄은 동일하다.
임포트 선호 스모크의 sidecar 누락 28건도 원본 loader/진단/페이싱 코드를 복원한
`baseline_project_resource_loader_import_preference_smoke.log`에서 동일하게 재현했다.
이 범위의 자산이나 오너 코드는 수정하지 않았다.

초기 복원 GREEN 재검사에서 테스트의 GradientTexture 작업을 남긴 채 종료하여
DummyTexture 초기화/누수 오류가 한 번 발생했다. 테스트가 요청한 lookahead 작업을
끝까지 수확하고 deferred 초기화가 끝난 뒤 정리하도록 픽스처를 보완했다.
오류를 래퍼에서 무시하지 않았으며 보완 뒤 세 번의 새 프로세스가 모두 통과했다.

### 제외/보조 레그

최초 `stutter_g_40396_20260905021152461`은 구 래퍼의 종료 누수 분류로 exit 1.
`stutter_g_matrix_44084_20260905021736510`의 첫 두 레그는 companion 116/28건,
세 번째는 companion 0이지만 렌더 분리 계측/경계 종료 옵션 전의 보조 자료다.
`stutter_g_matrix_48652_20260905023118370`은 companion 2/4/60건으로 전부 제외했다.
`stutter_g_matrix_40772_20260905024647994`의 첫 두 레그는 10/122건으로 제외했다.
`stutter_g_matrix_12940_20260905025450441`의 세 번째 41.130초 레그는
companion 42건이므로 수락 표에서 제외하고 A3로 대체했다.
45초를 넘은 깨끗한 A1/A2는 버리지 않았다.

### 파일 및 상태 구분

- 삭제: `battle_loading_frame_pacing_controller.gd`와 해당 UID.
- 변경: 셸, 인트로 프레임, 전투 프레임의 페이싱 연결; 기존 E/G/프레임 라벨 스모크;
  G 프로브/러너/매트릭스와 진단 버퍼; loader의 진단 전용 커밋 메타데이터; 오너 문서.
- 추가: `tools/stutter_g_render_breakdown.gd`와 UID, 이 보고서.
- 유지: `battle_boot_warmup_controller.gd`, `battle_boot_resource_prewarm_controller.gd`,
  `battle_perf_probe_pacing.gd`, CI/pre-push 목록. loader의 수확/선요청 동작도 유지.
- **확정/수정**: 로딩 FPS/VSync 오버라이드 제거, p50 복구, 재활성화 RED.
- **수락 차단**: ≤45초 3/3 미달 및 기존 스모크 2종 RED.
- **미확정**: 렌더 서버 대기 내부 메커니즘과 남은 벽시계 편차 원인.
- **유예/미검증**: 관제탑 착지 및 사용자 실플레이 LiveGate 40초/25초 판정.
