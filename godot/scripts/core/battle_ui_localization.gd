extends RefCounted

# Fixed battle-flow copy. IDs, snapshots and gameplay values remain in their owners.
const LOCALE_INDEX := {"en": 0, "zh": 1, "ja": 2, "es": 3, "pt-BR": 4, "ru": 5}
const TEXT := {
	"각 키 사이 0.35초 이내": ["At most 0.35s between keys", "相邻按键间隔不超过0.35秒", "各キーの間隔は0.35秒以内", "Máximo 0.35 s entre teclas", "Máximo de 0.35 s entre teclas", "Не более 0,35 с между клавишами"],
	"0.3초 경직 · 뒤로 밀림": ["0.3s recoil · pushed back", "后坐僵直0.3秒 · 向后退", "反動硬直0.3秒・後退", "Retroceso: 0.3 s · hacia atrás", "Recuo: 0.3 s · para trás", "Отдача: 0,3 с · толчок назад"],
	"저장 중..": ["Saving..", "正在保存..", "保存中..", "Guardando..", "Salvando..", "Сохранение.."],
	"저장 실패": ["Save failed", "保存失败", "保存に失敗しました", "Error al guardar", "Falha ao salvar", "Не удалось сохранить"],
	"다시 시도": ["Try again", "重试", "再試行", "Reintentar", "Tentar novamente", "Повторить"],
	"저장 없이 계속": ["Continue without saving", "不保存并继续", "保存せずに続ける", "Continuar sin guardar", "Continuar sem salvar", "Продолжить без сохранения"],
	"저장 없이 계속하면 기록하지 못한 점수와 소모 상태가 강제종료 후 되돌아갈 수 있습니다.": ["If you continue without saving, unsaved scores and consumed resources may be rolled back after a forced exit.", "不保存并继续后，强制退出可能使未保存的比分和资源消耗回退。", "保存せずに続けると、強制終了後に未保存の得点や消費した資源が元に戻る場合があります。", "Si continúas sin guardar, al forzar el cierre pueden revertirse los puntos y recursos consumidos que no se hayan guardado.", "Se continuar sem salvar, pontos e recursos consumidos não salvos podem ser revertidos após um encerramento forçado.", "Если продолжить без сохранения, после принудительного выхода несохранённый счёт и расход ресурсов могут откатиться."],
	"퐁크": ["Ponk", "庞克", "ポンク", "Ponk", "Ponk", "Понк"],
	"폰크": ["Ponk", "庞克", "ポンク", "Ponk", "Ponk", "Понк"],
	"아이템": ["Items", "道具", "アイテム", "Objetos", "Itens", "Предметы"],
	"재시작!": ["Restart!", "重新开始！", "再開！", "¡Reinicio!", "Reinício!", "Начинаем заново!"],
	"연장전!": ["Deuce!", "加赛！", "デュース！", "¡Desempate!", "Desempate!", "Ровно!"],
	"결정전!": ["Match point!", "赛点！", "マッチポイント！", "¡Punto de partido!", "Match point!", "Матчбол!"],
	"승부의 경계가 열렸습니다": ["The match hangs in the balance", "胜负未定，再决高下", "勝負はここから", "El duelo aún no está decidido", "O duelo ainda não foi decidido", "Исход поединка ещё не решён"],
	"화면을 클릭해 계속": ["Click to continue", "点击画面继续", "画面をクリックして続行", "Haz clic para continuar", "Clique na tela para continuar", "Нажмите на экран, чтобы продолжить"],
	"%d : %d  동점": ["%d : %d  Tied", "%d : %d  平分", "%d : %d  同点", "%d : %d  Empate", "%d : %d  Empate", "%d : %d  Ничья"],
	"현재 승리 목표  %d점": ["Current target: %d points", "当前获胜目标：%d分", "現在の勝利目標：%d点", "Objetivo actual: %d puntos", "Meta atual: %d pontos", "Текущая цель: %d очк."],
	"수동 선공 · SPACE / 클릭 / A·X·RT": ["Manual serve · SPACE / click / A·X·RT", "手动发球 · 空格 / 点击 / A·X·RT", "手動サーブ · SPACE / クリック / A・X・RT", "Saque manual · ESPACIO / clic / A·X·RT", "Saque manual · ESPAÇO / clique / A·X·RT", "Ручная подача · ПРОБЕЛ / щелчок / A·X·RT"],
	"%d초 후 자동 선공": ["Auto serve in %ds", "%d秒后自动发球", "%d秒後に自動サーブ", "Saque automático en %d s", "Saque automático em %d s", "Автоподача через %d с"],
	"자동 선공": ["Auto serve", "自动发球", "自動サーブ", "Saque automático", "Saque automático", "Автоподача"],
	"도전 종료": ["Run ended", "挑战结束", "挑戦終了", "Fin del intento", "Fim da tentativa", "Забег завершён"],
	"이번 도전의 기록입니다": ["Your results for this run", "本次挑战记录", "今回の挑戦の記録", "Resultados de este intento", "Resultados desta tentativa", "Результаты этого забега"],
	"획득 골드": ["Gold earned", "获得金币", "獲得ゴールド", "Oro obtenido", "Ouro obtido", "Получено золота"],
	"최종 스코어": ["Final score", "最终比分", "最終スコア", "Puntuación final", "Placar final", "Итоговый счёт"],
	"도달 보스": ["Last boss reached", "挑战至首领", "到達したボス", "Último jefe alcanzado", "Último chefe alcançado", "Последний босс"],
	"알 수 없음": ["Unknown", "未知", "不明", "Desconocido", "Desconhecido", "Неизвестно"],
	"액티브  %s": ["Active: %s", "主动：%s", "アクティブ：%s", "Activos: %s", "Ativos: %s", "Активные: %s"],
	"패시브  %s": ["Passive: %s", "被动：%s", "パッシブ：%s", "Pasivos: %s", "Passivos: %s", "Пассивные: %s"],
	"클리어한 보스  %s": ["Bosses defeated: %s", "已击败首领：%s", "倒したボス：%s", "Jefes derrotados: %s", "Chefes derrotados: %s", "Побеждённые боссы: %s"],
	"광장의 보유 골드 %dG + 이번 도전 골드 %dG": ["Plaza gold: %dG + Run gold: %dG", "广场金币：%dG + 本次挑战金币：%dG", "広場のゴールド：%dG ＋ 今回の獲得分：%dG", "Oro de la plaza: %dG + Del intento: %dG", "Ouro da praça: %dG + Da tentativa: %dG", "Золото на площади: %dG + За забег: %dG"],
	"메인 메뉴로": ["Main menu", "返回主菜单", "メインメニューへ", "Menú principal", "Menu principal", "Главное меню"],
	"없음": ["None", "无", "なし", "Ninguno", "Nenhum", "Нет"],
	"스테이지 %d 보스": ["Stage %d boss", "第%d关首领", "ステージ%dのボス", "Jefe de la fase %d", "Chefe da fase %d", "Босс этапа %d"],
	"스테이지 %d": ["Stage %d", "第%d关", "ステージ%d", "Fase %d", "Fase %d", "Этап %d"],
	"아이템을 버릴까요?": ["Discard this item?", "要丢弃此道具吗？", "このアイテムを捨てますか？", "¿Descartar este objeto?", "Descartar este item?", "Выбросить предмет?"],
	"버리기": ["Discard", "丢弃", "捨てる", "Descartar", "Descartar", "Выбросить"],
	"취소": ["Cancel", "取消", "キャンセル", "Cancelar", "Cancelar", "Отмена"],
	"공명으로 깨어난 수호령 · 동행 시작": ["Awakened by resonance · Your guardian joins you", "共鸣唤醒守护灵 · 结伴同行", "共鳴で目覚めた守護霊 · 旅の仲間に", "Despierta por resonancia · Se une a tu viaje", "Desperto pela ressonância · Um novo companheiro", "Пробуждён резонансом · Ваш новый спутник"],
	"클릭하여 계속": ["Click to continue", "点击继续", "クリックで続行", "Haz clic para continuar", "Clique para continuar", "Нажмите, чтобы продолжить"],
	"수호령 강화": ["Guardian enhancement", "守护灵强化", "守護霊強化", "Mejora del espíritu guardián", "Melhoria do espírito guardião", "Усиление духа-хранителя"],
	"강화 공명 중 %s": ["Resonating %s", "强化共鸣中 %s", "強化共鳴中 %s", "Resonando %s", "Ressonando %s", "Резонанс %s"],
	"강화 획득": ["Enhancement gained", "获得强化", "強化獲得", "Mejora obtenida", "Melhoria obtida", "Усиление получено"],
	"무혼 획득!": ["Martial Soul gained!", "获得武魂！", "武魂獲得！", "¡Alma marcial obtenida!", "Alma marcial obtida!", "Боевой дух получен!"],
	"온라인 1대1 · 한미량 미러전": ["Online 1v1 · Han Miryang mirror match", "在线1对1 · 韩美良镜像对战", "オンライン1対1 · ハン・ミリャン同キャラ対戦", "1 contra 1 en línea · Duelo de Han Miryang", "1 contra 1 online · Duelo de Han Miryang", "Онлайн 1 на 1 · Хан Мирян против Хан Миряна"],
	"양측 155px · 7점제/듀스 · 이동/대시/수동 선공\n스킬·아이템·수호령·퍽 비활성": ["Both paddles: 155px · 7-point game with deuce\nMove, dash and serve manually\nSkills, items, guardian spirits and martial arts disabled", "双方球拍155px · 7分制・平分加赛\n可移动、冲刺及手动发球\n技能、道具、守护灵及武功禁用", "両者のパドル幅155px · 7点先取・デュースあり\n移動・ダッシュ・手動サーブ\nスキル・アイテム・守護霊・武功は無効", "Palas de 155px · Partida a 7 puntos con desempate\nMovimiento, impulso y saque manual\nSin habilidades, objetos, espíritus guardianes ni artes marciales", "Raquetes de 155px · Jogo de 7 pontos com desempate\nMovimento, dash e saque manual\nSem habilidades, itens, espíritos guardiões ou artes marciais", "Обе ракетки: 155px · До 7 очков с продолжением при равенстве\nДвижение, рывок и ручная подача\nУмения, предметы, духи-хранители и боевые искусства отключены"],
	"접속할 호스트 IP (LAN 또는 Tailscale)": ["Host IP address (LAN or Tailscale)", "主机IP地址（局域网或Tailscale）", "ホストのIPアドレス（LANまたはTailscale）", "IP del anfitrión (LAN o Tailscale)", "IP do anfitrião (LAN ou Tailscale)", "IP-адрес хоста (LAN или Tailscale)"],
	"예: 100.x.x.x": ["e.g. 100.x.x.x", "例如：100.x.x.x", "例：100.x.x.x", "Ej.: 100.x.x.x", "Ex.: 100.x.x.x", "Например: 100.x.x.x"],
	"UDP 포트": ["UDP port", "UDP端口", "UDPポート", "Puerto UDP", "Porta UDP", "Порт UDP"],
	"방 만들기": ["Host game", "创建房间", "ルームを作成", "Crear partida", "Criar partida", "Создать игру"],
	"IP로 참가": ["Join via IP", "通过IP加入", "IPで参加", "Unirse por IP", "Entrar por IP", "Войти по IP"],
	"호스트는 선택한 UDP 포트(기본 24777)를 열고, 상대는 호스트 IP로 참가하세요.": ["The host must allow the selected UDP port (default: 24777). The other player joins using the host's IP address.", "主机需开放所选UDP端口（默认24777）。另一位玩家通过主机IP地址加入。", "ホストは選択したUDPポート（初期値24777）を開放してください。相手はホストのIPアドレスで参加します。", "El anfitrión debe abrir el puerto UDP elegido (24777 por defecto). El otro jugador se une mediante la IP del anfitrión.", "O anfitrião deve liberar a porta UDP escolhida (padrão: 24777). O outro jogador entra usando o IP do anfitrião.", "Хосту нужно открыть выбранный UDP-порт (по умолчанию 24777). Второй игрок подключается по IP-адресу хоста."],
	"돌아가기": ["Back", "返回", "戻る", "Volver", "Voltar", "Назад"],
	"접속할 LAN 또는 Tailscale IP를 입력하세요.": ["Enter a valid LAN or Tailscale IP address.", "请输入有效的局域网或Tailscale IP地址。", "有効なLANまたはTailscaleのIPアドレスを入力してください。", "Introduce una dirección IP válida de LAN o Tailscale.", "Digite um endereço IP válido de LAN ou Tailscale.", "Введите корректный IP-адрес LAN или Tailscale."],
	"게임 선택 상태를 찾을 수 없습니다.": ["The game setup is unavailable.", "无法获取游戏设置。", "ゲーム設定を取得できません。", "La configuración de la partida no está disponible.", "A configuração da partida está indisponível.", "Настройки игры недоступны."],
	"온라인 전투를 준비합니다…": ["Preparing online match…", "正在准备在线对战…", "オンライン対戦を準備中…", "Preparando partida en línea…", "Preparando partida online…", "Подготовка сетевого матча…"],
	"전투 씬을 열지 못했습니다. 오류 %d": ["Could not start the match. Error %d", "无法开始对战。错误%d", "対戦を開始できませんでした。エラー%d", "No se pudo iniciar la partida. Error %d", "Não foi possível iniciar a partida. Erro %d", "Не удалось начать матч. Ошибка %d"],
	# 활주구슬 주머니 경고(2026-09-27, hud_dash_pocket_alert_presentation). → ↓ 는 키캡 토큰이라 공백으로 떨어뜨려 둔다.
	"공이 갇혔습니다!": ["Ball trapped!", "球被卡住了！", "球が挟まった！", "¡Pelota atrapada!", "Bola presa!", "Мяч застрял!"],
	"→ + ↓ 활주구슬에 활주하세요": ["→ + ↓ Glide into the Glide Orb", "→ + ↓ 滑步撞向滑步珠", "→ + ↓ 滑走珠へ滑走！", "→ + ↓ ¡Deslízate contra el Orbe!", "→ + ↓ Deslize contra o Orbe!", "→ + ↓ Скользите в Сферу скольжения"],
	"활주!": ["Glide!", "滑步！", "滑走！", "¡Desliza!", "Deslize!", "Скольжение!"],
	# 득점의 손맛 실험(2026-09-29, scoring_feel_presentation): 헬렐레에 빠진 보스를 뚫은 득점. 문구 후보(사용자 승인 전).
	"결정타!": ["Decisive Blow!", "决定一击！", "決定打！", "¡Golpe decisivo!", "Golpe decisivo!", "Решающий удар!"],
}


static func translate_text(source: String, locale: String) -> String:
	var index := int(LOCALE_INDEX.get(locale, -1))
	if index < 0 or not TEXT.has(source):
		return ""
	return str(TEXT[source][index])
