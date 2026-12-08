# 월담야습 폭발 대기(FUSE) 효과음 (2026-12-09)

세린 월담야습에서 우클릭으로 폭발을 고르면 0.70초 동안 몸이 붉게, 이어 백열로 달아오른 뒤 터진다
(`viper_skill_wall_leap_runtime.gd`의 `FUSE_SECONDS := 0.70`). 이 구간에는 소리가 없었고 폭발 순간에만
`grenade.wav`가 났다. 이 구간에 커지다가 폭발 순간에 끝나는 0.70초 큐를 넣었다.

## 사용자 결정

- 2026-12-09: 일레븐랩스 후보 10개를 실제 게임 녹화에 합친 영상으로 비교한 뒤, 사용자가 영상 번호 02
  `c 백열 금속 울림(뒤집음)`을 골랐다("2번이 젤좋네", 재생 확인 뒤 "응 이거 맞아 게임에 넣어줘").

## 자산

| 항목 | 값 |
|---|---|
| 런타임 파일 | `godot/assets/sounds/viper_wall_leap_fuse_v1.wav` (LFS) |
| SHA-256 | `BFCCAF58311800B7D29225EAF7286091C0BA688CF7A5E90740721F1F6098FA30` |
| 형식 | PCM 16비트, 44.1 kHz, 스테레오, 0.700초, 정점 -1.0 dBFS |
| 임포트 | 에디터 임포트(열린 에디터가 가져옴), `compress/mode=2`, `edit/trim=false`(길이 유지) |
| 큐 음량 | `viper_skill_audio.gd` `wall_leap_fuse` `gain_db=-7.4`: 정점이 폭발음(`grenade`, -4.0 dB, 정점 0 dBFS) 정점의 0.6배 |

출처(원본은 git 제외 폴더 `generated_audio/elevenlabs/serin_wall_leap_fuse/20261209_052847/`, `manifest.json`에 전 후보 기록):

- ElevenLabs `POST /v1/sound-generation`, `model_id=eleven_text_to_sound_v2`, `duration_seconds=0.7`,
  `prompt_influence=0.6`, `output_format=mp3_44100_192`.
- 요청 문장: "Body heating up to white hot, crackling sizzle with a rising high-pitched metallic ringing tone,
  fast crescendo that cuts off abruptly at its loudest point, no explosion, no boom, game sound effect"
- 원본 `raw/serin_wall_leap_fuse_c_white_hot.mp3` SHA-256 `3142D14ED2BED71DC3FD629D72B6F68202A0A33985B7E57DF873DE8894D37F6A`.
  받은 소리는 처음이 가장 크고 줄어드는 모양이었다.
- 후처리: 44.1 kHz 스테레오로 풀고 시간을 뒤집은 뒤, 0.68초 원본 앞에 무음을 붙여 0.70초로 맞추고(끝이 폭발에 닿게),
  앞 10 ms·끝 6 ms 페이드, 정점 -1 dBFS. 결과 0.1초 단위 RMS: -59.2, -51.7, -39.1, -27.6, -17.3, -11.7, -11.0 dB
  (끝에서 가장 큼).

## 런타임 배선

- `godot/scripts/audio/viper_skill_audio.gd`: `wall_leap_fuse` 큐(CUE_IDS, PREWARM_CUE_IDS 끝에 추가, 기존 순서 유지).
- `godot/scripts/audio/game_audio.gd`: `viper_wall_leap_fuse_sfx` 접근자, `play_viper_wall_leap_fuse()`(피치 1.0 고정:
  길이가 폭발 시점과 맞물리므로 흔들지 않고 RNG 도 쓰지 않음), `stop_viper_wall_leap_fuse()`.
- `godot/scripts/audio/gameplay_loop_audio_cleanup.gd`: `stop_viper_wall_leap_fuse` 등록(점수·리셋·취소 일괄 정리).
- `godot/scripts/characters/viper_skill_wall_leap_runtime.gd`:
  - INFILTRATING 에서 우클릭으로 FUSE 를 걸 때 한 번 재생하고 `_fuse_sound_active` 로 소유를 기록한다.
  - FUSE 가 폭발로 끝나면 소유만 해제하고 멈추지 않는다(큐가 폭발 순간에 끝난다).
  - 폭발 없이 귀환(`force_return`: 공 사용 불가, 정지·히트스톱, 서브 대기 등)하면 `_begin_return` 에서 멈춘다.
  - `reset()`(라운드 리셋)은 deps 가 없으므로 소유만 해제하고, 소리는 위 일괄 정리가 멈춘다.

## 검증

| 검사 | 결과 |
|---|---|
| `wall_leap_fuse_audio_smoke.gd`(신규) | PASS. 폭발 경로(1회 재생, 41~43틱, 정지 0), 강제 귀환(정지 1회, 폭발 없음), 관측자 `force_return`, 참격 경로(재생·정지 0), 리셋, 큐 등록·실제 자산 길이 0.70±0.01초, 실제 플레이어 재생·정지·피치 1.0 |
| 반증(RED) | `_begin_return` 의 정지 호출을 임시로 빼면 신규 스모크가 3건 실패(종료 1). 되돌린 뒤 파일 SHA-256 일치 확인 |
| 기존 스모크 | `wall_leap_blast_status`, `wall_leap_forced_return`, `wall_leap_modal_pause`, `wall_leap_entry_gate`, `wall_leap_blast_vfx`, `wall_leap_facing`, `gameplay_loop_audio_cleanup`, `viper_dual_glitch_port`, `viper_blade_rush_port`, `viper_emp_strike_port`, `viper_ignition_aura_port`, `gravity_accel_cast_no_loop_bleed`, `viper_ricochet_slash`, `wall_leap_perk_acquisition`: 모두 PASS |
| `run_warning_scan.ps1 -Paths`(수정 6파일) | 경고 0, 종료 0 |
| `run_headless_load_check.ps1` | 통과, 소리 누락·스크립트 오류 없음 |
| `git diff --check`(수정 파일) | 출력 없음, 종료 0 |
| `run_entry_loading_budget.ps1`(헤드리스 3회) | 판정 불가(INCOMPLETE, 0/3): 세 회차 모두 측정 CPU 지정 확인에서 버려짐(`Applied_measurement_affinity_differs_from_requested/inherited_mask`, 코어 수 미검출). 이 변경과 무관한 측정 환경 문제로 보이며 미검증으로 남긴다. 추가 읽기는 임포트 샘플 25,375 B + `.import` 541 B(약 0.025 MiB) |
| 실제 게임 녹화(무비 메이커, 스테이지 1, 실제 입력 주입) | 대기 구간 녹음과 큐의 정규화 상호상관 0.622(적용 전 0.007), 큐 시작이 폭발음 시작 0.714초 전(기대 0.70초, 차이 14 ms), 대기 후반부 RMS -28.0 → -16.9 dB |

## 남은 한계

- 강화 선택 같은 모달이 FUSE 도중 열리면 FUSE 시계는 멈추지만(취소 아님) 큐는 계속 재생된다. 기존 예비 동작 큐
  (`dual_glitch_windup`, `chaos_spear_windup`)와 같은 동작이다. 0.70초 창 안에서 모달이 열리는 경우만 해당한다.
