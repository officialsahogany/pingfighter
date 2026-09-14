# RS-10 검기파 보스 적중 사운드 후보

상태: `review_pending`. 격리 브랜치 `codex/viper-ricochet-slash-rs10-20260914`.
기준선 `317652f90eeceebddf7a9ccf17072b17307bb15b`는 요청한 `cf9c53410` 이후 최신
HEAD를 작업 시작 시 고정한 것이다. 본 트리 편집·통합·푸시 없음. 착지는 관제탑.
지시대로 `E:/codex_tmp/bosspong_ricochet_rs6_20260914`를 재사용했다.
철회된 RS-9 브랜치와 후보 `2a475c8c17f5c8d956ffc461f46eaaec6064d07f`는 보존했고,
RS-9 발사음 변경이나 되돌리기 커밋은 포함하지 않았다.

## 구현

- `knifehit.wav`를 `viper_ricochet_boss_hit.wav`로 편입했다. 보스 적중 판정의
  `boss_hit` 래치와 같은 프레임에 `has_method` 가드로 검기당 한 번 재생한다.
- `viper_skill_audio`의 생성·프리웜·SFX 버스 표면에 `ricochet_boss_hit`를 추가했다.
  `GameAudio` 프로퍼티와 재생 메서드는 전용 오디오 RNG의 pitch `0.97~1.03`을 쓴다.
- 기존 발사음 `venomattack.wav`, 반사, 월담야습 경로는 유지했다.
  런타임 변경은 보스 적중 분기의 오디오 호출 3줄뿐이며 물리·FX·수명·정리는 동일하다.

## WAV 인테이크

원본: `C:/Users/woduq/Downloads/knifehit.wav`.
SHA256 `f71e47b4623b15eebda3ab1ea772b0a23b45f9a2f78561746631bd35a99e8bae`.

| 항목 | 원본 | 편입본 |
|---|---:|---:|
| PCM | 44100 Hz / 16bit / 2ch | 동일, 리샘플 없음 |
| 길이 | 0.612222초 | 0.562857초 |
| 파일 크기 | 108076 B | 99332 B |
| RIFF 선언 크기 | 108068 B | 99324 B = 실제 크기 − 8 |
| 청크 | JUNK / fmt / data | fmt / data |

`ffmpeg -map_metadata -1 -c:a pcm_s16le`로 컨테이너를 재작성하고,
−60dBFS 미만의 바깥 무음만 앞 52·뒤 2125프레임 잘랐다. 정규화본 SHA256:
`95fbb58237eb3ed5862308b54b74c565ca30d24ff2c2e1e46591dcc8c4aa58fc`.
편입본의 피크 정규화는 하지 않았다.

비교 기준은 실제 `_play_blast_sound` → `play_grenade_explosion` → `grenade.wav`
경로의 RMS −12.327745dBFS와 gain −4.0dB다. 새 파일 RMS −14.839589dBFS에
gain **−1.5dB**를 적용하면 기준 대비 **−0.011844dB**, 최종 피크 −2.768667dBFS다.
`.import`는 실제 Windows 에디터 포커스 재임포트로 생성했다. 헤드리스 import 없음.
전환 에셋은 LFS 대상이며, 캐시는 커밋 대상이 아니다.

## 오디오 예산 기준선 차이

지시문의 225 → 226은 `cf9c53410`의 노드 접촉·불씨 픽업음 2종 추가 전 수치다.
수정 전 필수 스모크 3종 GREEN에서 고유 스트림 **227**을 실측했다.
최신 콘텐츠를 보존하고 RS-10 1종만 추가한 실제 **228**로 두 씰을 맞췄다.
스크립트 상한 358·텍스처 상한 61은 동일하다. 이 차이를 작업 중 사용자에게 알렸다.

## 검증

| 분류 | 결과 |
|---|---|
| 기준선 | 필수 스모크 3/3, wrapper 0, 검기파 1998/0, 오디오 227 |
| 최종 기능 GREEN | `viper_ricochet_slash_smoke` 2059/0, `loading_i_budget_tripwire_smoke` 358/228/61, `wall_leap_blast_status_smoke`; 합계 3/3, wrapper 0 |
| 실제 오디오 GREEN | Vulkan 창 실행 2060/0, wrapper 0, `natural_finish=true`; 검증 재생은 −80dB로 음소거 |
| 인테이크 GREEN | Windows 에디터 포커스 import, wrapper 0, 44100/stereo/one-shot |
| GDScript GREEN | 접촉 파일 6개 warning scan, 경고 0, wrapper 0 |
| 의도적 RED 1 | 보스 적중 호출 제거: 레그 9 실패 16건, wrapper 1, SCRIPT ERROR 0 |
| 의도적 RED 2 | 두 씰 상한을 225로 축소: 두 스모크 모두 예산 실패, wrapper 1, SCRIPT ERROR 0 |
| 원복 | 반증 전 파일 3개의 SHA256와 일치, 이후 필수 3종 모두 재통과 |
| 환경 RED | 전체 headless wrapper 1 / engine 0, graceful shutdown 확인. 기존 누락 에셋 ERROR 22814 / SCRIPT ERROR 22; 이전 RS-9 환경 실행과 SCRIPT ERROR 다중집합 일치 |
| WAV 경고 | headless 로그의 WAV / RIFF / load-sound WARNING **0** |

전체 프로젝트 GREEN·nightly 완료를 주장하지 않는다. 최종 청감은 사용자 실플레이다.
예전 경량 캐시는 보존했고, 이번에는 기준선의 노드·불씨 음원 2종만 해시 일치 확인 후
격리 트리에 준비했다(6파일 / 734992 B). 본 트리는 읽기 전용 donor로만 사용했다.

## 증거

- [인테이크 수치와 변환 명령](rs10_intake.json)
- [기능·에디터·경고·오디오 로그](rs10_validation.txt)
- [반증과 원복 해시](rs10_reverse.txt)
- [환경 오류 분류와 WAV 경고 0](rs10_environment.txt)
- [변경 범위 검증](rs10_scope.txt)
- [소스·원본 로그 해시 및 wrapper exit](rs10_provenance.json)

커밋 전 HEAD·index·범위 diff를 재확인하고 정확한 경로만 스테이징한다.
`git diff --check`와 `git diff --cached --check`, LFS 포인터·소스 해시 일치를 확인한
후 후보 SHA를 보고한다. 착지·통합·푸시는 관제탑 권한이다.
