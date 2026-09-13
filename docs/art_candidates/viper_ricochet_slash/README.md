# RS-1 아이콘 v1 — rev1 승인 및 런타임 납품

런타임 id는 `ricochet_slash`, 표시 이름은 `반탄검기(가칭)`이다. 지시문 RS-1 rev1에서 관제탑이 두 v1 후보를 승인했다. 이 폴더의 승인 원본을 보존하고, 코드에 등록된 경로에 256×256 런타임 PNG를 납품한다.

| 후보 | 내용 |
| --- | --- |
| `viper_ricochet_slash_skill_orb_imagegen_v1.png` | 기존 월담야습 오브의 원형 테두리·남색 바탕을 참고한 강철빛 검기와 벽 반사 궤적 |
| `viper_ricochet_slash_manual_icon_imagegen_v1.png` | 기존 세린 비급 책의 각도·금색 장정·빈 표찰을 참고한 같은 검기 문양 |

생성 도구: 내장 imagegen. 승인 원본은 실제 alpha가 있는 RGBA 1254×1254다. `godot/tools/prepare_ricochet_slash_icons.ps1`이 기존 월담야습 manifest의 ffmpeg Lanczos 규격으로 오브를 256×256, 비급을 248×248로 축소해 투명 256×256 캔버스 중앙에 배치한다. 승인된 테두리·그림·alpha를 보존하며 새 그림을 생성하지 않는다. 생성·후처리·해시는 런타임 PNG와 같은 이름의 `_manifest.json`에 기록한다.

오브 프롬프트 요지: 제공된 월담야습 원형 아이콘의 테두리와 남색 바탕을 유지하고, 인물·벽·불꽃 대신 차가운 은백색 초승달 검기 하나와 꺾인 반사 궤적을 그린다. 보라색·글자 없이 바깥은 투명하게 만든다. 최초 RGB 체커보드 출력은 폐기했고, 외부 배경만 실제 투명 alpha로 다시 편집한 결과를 이 폴더에 보관했다.

비급 프롬프트 요지: 제공된 남색·금색 세린 비급 책의 구조와 빈 표찰을 유지하고, 표지 문양만 은백색 검기와 지그재그 반사 궤적으로 바꾼다. 인물·벽·불꽃·글자는 없고 배경은 투명하게 만든다.

납품 목적지:

- `godot/assets/sprites/skills/viper_ricochet_slash_skill_orb_imagegen_v1.png`
- `godot/assets/sprites/perks/viper_ricochet_slash_manual_icon_imagegen_v1.png`

검기·버스트·반사 스파크용 신규 비트맵은 생성하지 않았다. 현재 런타임은 월담야습의 기존 텍스처와 ImpactFlareTextureCache를 재사용한다. 셰이더·파티클 마감은 착지 후 Claude 후속 범위다.
