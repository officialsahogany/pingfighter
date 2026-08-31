# 지시문 — 스테이지 2~7 BGM 제거 (BGM-2, 신곡 교체 선행 정리)

발행: 2026-08-31 관제탑. 기준선: `abcdb665c` 이후 최신 HEAD. 격리 브랜치.
본 트리 편집·통합·푸시 금지. BGM-1(노드 지도 BGM)과 같은 세션이 이어서
처리해도 좋다(별도 커밋 단위 유지).

## 배경

사용자 결정: 스테이지 2~7의 현행 BGM을 삭제한다. 신곡을 새로 추가할
예정이므로 **재생 인프라(트리거·시임)는 보존**하고 자산·등록만 걷어낸다.
스테이지 1·메인메뉴·조선의 달북·캐릭터 음성은 유지.

## 제거 대상 자산 (`godot/assets/bgm/`, `.import` 사이드카 동반)

- stage2bgm.mp3 / stage2bgm.ogg / stage2bgm.wav / stage2bgm2.mp3
- stage3bgm.ogg / stage3bgm.wav
- stage4bgm.ogg / stage4bgm.wav / stage4bgm-phase2.mp3
- stage5_hongryun_bgm.ogg / stage5_hongryun_bgm.wav
- stage6_tetriser_bgm.ogg
- stage7_akamu_bgm.ogg
- 유지: stage1_*, main_menu_*, joseon_dalbuk_bgm.wav, character/

## 소비처 정리 (관제탑 사전 재고 — 전수 감사로 보완하라)

- 정본 등록: `scripts/audio/stage_bgm_audio.gd`(스트림 레지스트리),
  `stage_bgm_playback_controller.gd`, `game_audio.gd:3862 play_bgm`.
  스테이지 2~7 항목을 레지스트리에서 제거하고, **미등록 키 재생 요청은
  경고 없는 우아한 no-op**으로(트리거마다 경고 스팸 금지, GRT-004
  부재-경로 재stat 금지 — 예약 경로를 로더에 남기지 말 것).
- 부팅 워밍업: `battle_boot_warmup_sample_labels.gd`의
  `bgm_01_stage2`~`bgm_06_stage5` 라벨과 `09_bgm_prime` 스텝이 삭제
  스트림을 프라임하지 않게 정리(스텝 수 변경 시 관련 씰 락스텝).
- 트리거 시임 보존: `stage4_map_state.gd`의 phase2 BGM 트리거
  (`_play_phase2_bgm`, 90행)와 상태 키 `stage4_phase2_bgm_started`,
  `stage7_akamu_prebattle_presentation.gd:249 _stop_battle_bgm` 등은
  **구조를 남기고** no-op 안전화한다 — 신곡 재추가 시 키 등록만으로
  복원 가능해야 함(라운드 재시작 인프라 제거금지 전례와 동일 원칙).
- 씰 8건 정리: stage2_bgm_smoke, stage4_bgm_prime_smoke,
  stage5_hongryun_mvp_runtime_smoke, project_resource_loader_import_
  preference_smoke, stage3_map_port_smoke, stage4_map_port_smoke,
  game_audio_stage_bgm_audio_owner_smoke — 각 씰이 삭제 스트림을 어떻게
  소비하는지 판정해 "무음 계약"(등록 0·no-op·경고 0)을 봉인하는 형태로
  갱신하거나 은퇴시키고, CI·pre-push 락스텝 동반. grep 0건 단정 금지 —
  동의어·간접 경로(스펙 스토어·프리웜 목록·사운드 설정 UI) 추적.

## 무음 기간 계약

- 삭제 후 스테이지 2~7은 BGM 무음이 정상이다: 진입/페이즈 전환/재시작
  전 구간에서 오류·경고 0, 볼륨 설정 UI와 음소거 토글도 무해 동작.
- 스테이지 1은 기존 BGM 그대로 재생됨을 대조군으로 봉인.

## 완료 기준

1. 씰: 스테이지 2~7 진입·stage4 phase2 전환·stage7 프리배틀 경로 무음
   +경고 0 / 스테이지1 대조군 재생 유지 / 미등록 키 no-op — 부정 레그
   포함, production 경로 관통.
2. CI·pre-push 락스텝(현 298). 표준 게이트 전부(경고 스캔 포함 —
   삭제로 인한 로드 경고가 러너를 RED로 만들지 않는지가 핵심).
3. 격리 후보 커밋 제출. 보고에 씰별 처리 판정표(갱신/은퇴)와 시임 보존
   지점 목록 명시.
