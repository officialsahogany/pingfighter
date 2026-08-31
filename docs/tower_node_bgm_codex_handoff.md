# 지시문 — 탑 노드 지도·NPC BGM 3곡 편입/배선 (BGM-1)

발행: 2026-08-31 관제탑. 기준선: `44d20a3cb` 이후 최신 HEAD. 격리 브랜치.
본 트리 편집·통합·푸시 금지. 음원 정본: `D:\tmp\fb_bgm_node\` 3파일
(Celestial Bell Sanctuary / Ancient Bell Ascension / Ancient Chime
Ascension). 관제탑 사전 검사: 3곡 모두 RIFF 무결(GRT-036 트레일링 없음),
48kHz 스테레오 PCM, 곡당 46~51MB.

## 자산 편입

- 원본 WAV를 그대로 넣지 말 것 — 기존 BGM 관행(`godot/assets/bgm/`의
  mp3/ogg)대로 **OGG Vorbis로 변환**(대략 q6, 총 146MB→수 MB대)해
  `godot/assets/bgm/`에 편입. 파일명은 호환 규격 스네이크로:
  `tower_node_celestial_bell_sanctuary.ogg` /
  `tower_node_ancient_bell_ascension.ogg` /
  `tower_node_ancient_chime_ascension.ogg`.
- 루프 플래그: 캐시된 AudioStream은 경로 공유이므로 **duplicate 후**
  루프 설정(AGENTS 계약). 루프 경계 클릭 잡음이 들리면 보고.
- `.import` 사이드카는 착지 후 관제탑이 에디터 포커스 재임포트로 처리 —
  격리 워크트리에서 headless `--import` 금지.

## 재생 계약 (BGM-1)

1. **선곡**: 전투 노드 → 노드 지도 전환 시 3곡 중 랜덤 1곡 재생 시작.
   선곡 랜덤은 **프레젠테이션 RNG**(독립 RandomNumberGenerator) —
   게임플레이 RNG 비전진, 차분 시드 씰 필수.
2. **연속성**: 노드 지도 ↔ NPC 노드(수련장·샘터·상점·파계승·모닥불·
   물음표/태극노인 등) 사이를 오가도 **같은 곡이 끊김 없이 계속** 재생.
   재진입 시 재시작·재선곡 금지.
3. **종료**: 전투 노드 진입 시 정지. 탑 런 이탈(광장 복귀·런 종료·패배/
   클리어 결과)에서도 정지 — 다른 화면 BGM과 이중 재생 금지.
4. **재개**: 전투 종료 후 노드 지도로 돌아오면 다시 랜덤 선곡해 재생
   (직전 곡 유지가 아니라 새로 굴림 — 단 같은 곡이 나와도 무방).
5. 볼륨은 기존 메뉴/스테이지 BGM 체감 기준으로 정합(조선의 달북 BGM
   배선 참조), 버스 라우팅도 기존 BGM 버스 재사용.

## 수명주기·함정

- 소유자는 탑 플로우(수직슬라이스) 쪽 단일 오너로 — scenes/main.gd에
  로직 추가 금지, 오너 이동은 원장 기록.
- 노드 모달 개폐(GRT-058)·물리차단 게이트(GRT-034)가 BGM을 끊거나
  이중 재생시키지 않는지 확인. 루프 정지 메서드는
  `gameplay_loop_audio_cleanup` 등록 대상인지 판정해 기록(BGM 버스라면
  사유와 함께 제외 명시).
- 프리웜: 첫 재생 프레임 스톨 금지(GRT-003) — 스트림 로드는 지도 진입
  로딩 구간에서.

## 완료 기준

1. 씰: 전투→지도 재생 시작 / 지도↔NPC 연속(스트림 인스턴스 동일성) /
   전투 진입 정지 / 런 이탈 정지 / 재개 시 재선곡 / RNG 차분 — 부정
   레그 포함, production 전환 경로 관통.
2. 신규 씰 CI·pre-push 락스텝(현 297). 표준 게이트 전부.
3. 오디오 재청취 QA(3곡 각 1회 실재생·루프 경계 확인) 결과 명시.
4. 격리 후보 커밋 제출(OGG 포함). 보고에 변환 파라미터·최종 용량 명시.
