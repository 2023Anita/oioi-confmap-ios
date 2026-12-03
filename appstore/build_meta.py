#!/usr/bin/env python3
"""Writes appstore/metadata.json (App Store text for OiOi ConfMap 1.0.0) and checks Apple's length limits."""
import json, os

EN = dict(
    name="OiOi ConfMap",
    subtitle="Conference Deadlines Map",
    promotionalText="Every academic conference deadline on one 3D globe: 973 conferences in 61 countries, from AI and computer science to medicine and life sciences. Free, no account.",
    keywords="conference,deadline,call for papers,CFP,abstract,submission,academic,research,AI,medicine,countdown",
    description="""OiOi ConfMap puts academic conferences and their submission deadlines on a 3D globe, so you can see at a glance what is coming up, where, and how much time is left.

It covers all academic fields, not just computer science: Computer Science & AI, Medicine (anesthesiology, critical care, pain medicine, medical AI & informatics, general medicine and specialties), Life Sciences, Physics & Astronomy, Mathematics, Earth & Environment, Engineering and Social Sciences. The current data set lists 973 conference editions in 61 countries and regions.

3D globe
· Every conference is a glowing marker on a night-side Earth; drag to spin, pinch to zoom, or switch to a flat map
· Filter by discipline and tap a conference to open its holographic card: dates, city, official website and every deadline

Deadlines that make sense
· Deadlines are stored in the organiser's own time zone (including AoE) and shown converted to your local time
· Live countdowns, grouped by day, with search and discipline filters

Never miss one
· Save a conference with one tap; reminders 7 days, 1 day and 3 hours before (your choice)
· Live Activity: within 24 hours of a saved deadline, the countdown appears on the Lock Screen and in the Dynamic Island
· Home Screen and Lock Screen widgets for the next deadlines
· Add a deadline to your calendar, or subscribe to a discipline's calendar feed
· Siri and Shortcuts: ask for the next deadline
· Saved conferences sync through your own iCloud

Six languages
English, 简体中文, 日本語, 한국어, Español and Français, switchable inside the app.

Privacy
No account, no sign-in, no ads, no analytics, no tracking. The app only downloads the public conference list; your saved conferences and settings stay on your device and in your own iCloud. The built-in data keeps the app working offline.

Data sources
The list is compiled from public sources, including the open-source ccf-deadlines project (MIT licence) and the conferences' official websites; licences are listed in the app under Settings. Conference names belong to their organisers. OiOi ConfMap is an independent tool and is not affiliated with, or endorsed by, any conference or organiser.

Please note
Deadlines change and extensions happen. Always confirm dates on the official conference website before you submit. Spotted an error? Settings → Report a data error, or email ylx3020129@gmail.com.""",
)

ZH = dict(
    name="OiOi 会议地图",
    subtitle="学术会议截稿日期地图",
    promotionalText="把全学科学术会议的截稿日期放在一个 3D 地球上：61 个国家和地区、973 场会议，从人工智能、计算机到医学、生命科学等。免费，无需账号。",
    keywords="学术会议,截稿,会议截止日期,投稿,征稿,CCF,论文,摘要,倒计时,医学会议,人工智能,科研,ddl",
    description="""OiOi 会议地图把学术会议和它们的截稿日期放在一个 3D 地球上：接下来有哪些会、在哪里、还剩多少时间，一眼就能看清。

覆盖全学科，而不只是计算机：计算机与人工智能、医学（麻醉学、重症医学、疼痛医学、医学人工智能与信息学、综合医学与各专科）、生命科学、物理与天文、数学、地球与环境、工程、社会科学。当前数据共收录 61 个国家和地区的 973 场会议。

3D 地球
· 每场会议都是夜景地球上的一个光点；拖动旋转、双指缩放，也可切换为平面地图
· 按学科筛选，点开会议即弹出全息卡片：会期、城市、官网和全部截稿节点

看得懂的截稿时间
· 截稿时间按主办方公布的时区（含 AoE）保存，并自动换算为你所在地的本地时间
· 实时倒计时，按日期分组，可搜索、可按学科筛选

不再错过
· 一键收藏；可在截稿前 7 天、1 天、3 小时提醒（自选）
· 实时活动：收藏的截稿进入最后 24 小时，倒计时会出现在锁屏和灵动岛
· 主屏幕与锁屏小组件，显示接下来的截稿
· 把截稿加入日历，或订阅某个学科的日历
· Siri 与快捷指令：问一句“下一个截稿”
· 收藏通过你自己的 iCloud 在设备间同步

六种语言
简体中文、English、日本語、한국어、Español、Français，可在 App 内切换。

隐私
无账号、无登录、无广告、无统计、不追踪。App 只下载公开的会议列表；收藏和设置只保存在你的设备和你自己的 iCloud 中。内置数据，离线也能用。

数据来源
数据整理自公开来源，包括 MIT 许可的开源项目 ccf-deadlines 和各会议官网；许可信息见 App 内“设置”。会议名称归各主办方所有。OiOi 会议地图是独立工具，与任何会议或主办方均无隶属或背书关系。

请注意
截稿日期可能调整或延期，投稿前请务必以会议官网为准。发现错误？请在“设置 → 报告数据错误”告诉我们，或发邮件至 ylx3020129@gmail.com。""",
)

JA = dict(
    name="OiOi 学会マップ",
    subtitle="学会の締切を3D地球儀で",
    promotionalText="あらゆる分野の学術会議の締切を 3D 地球儀に。61 の国と地域、973 件の学会を収録。AI・情報科学から医学、生命科学まで。無料、アカウント不要。",
    keywords="学会,締切,国際会議,論文投稿,演題,抄録,CFP,カウントダウン,研究,医学,AI,学術",
    description="""OiOi 学会マップは、学術会議とその投稿締切を 3D の地球儀に表示します。これからどんな学会があり、どこで開かれ、締切まであとどれくらいかがひと目でわかります。

情報科学だけでなく全分野をカバー：情報科学・AI、医学（麻酔科学、集中治療医学、疼痛医学、医療 AI・医療情報学、総合医学と各専門分野）、生命科学、物理・天文、数学、地球・環境、工学、社会科学。現在のデータには 61 の国と地域の 973 件の学会が含まれます。

3D 地球儀
· 夜の地球に学会が光の点として並びます。ドラッグで回転、ピンチでズーム、平面地図にも切り替え可能
· 分野で絞り込み、学会をタップするとホログラムカードで会期・都市・公式サイト・すべての締切を表示

わかりやすい締切
· 締切は主催者が公表したタイムゾーン（AoE を含む）で保存し、あなたの現地時刻に換算して表示
· リアルタイムのカウントダウン、日付ごとの一覧、検索と分野フィルター

見逃さない
· ワンタップでお気に入り。締切の 7 日前・1 日前・3 時間前にリマインダー（選択可）
· ライブアクティビティ：お気に入りの締切まで 24 時間を切ると、ロック画面と Dynamic Island にカウントダウン
· ホーム画面とロック画面のウィジェット
· 締切をカレンダーに追加、または分野ごとのカレンダーを購読
· Siri とショートカットで「次の締切」を確認
· お気に入りはあなた自身の iCloud で同期

6 言語
日本語、English、简体中文、한국어、Español、Français。アプリ内で切り替えられます。

プライバシー
アカウント、ログイン、広告、解析、トラッキングはありません。アプリは公開の学会リストをダウンロードするだけで、お気に入りと設定は端末とあなた自身の iCloud にのみ保存されます。内蔵データでオフラインでも使えます。

データについて
データは公開情報（MIT ライセンスのオープンソース ccf-deadlines を含む）と各学会の公式サイトから整理しています。ライセンスはアプリの「設定」に記載しています。学会名は各主催者に帰属します。OiOi 学会マップは独立したツールで、いかなる学会・主催者とも提携・推薦の関係はありません。

ご注意
締切は変更・延長されることがあります。投稿前に必ず公式サイトでご確認ください。誤りを見つけたら「設定 → データの誤りを報告」または ylx3020129@gmail.com まで。""",
)

KO = dict(
    name="OiOi ConfMap",
    subtitle="학술대회 마감일 지도",
    promotionalText="모든 분야 학술대회의 마감일을 하나의 3D 지구본에. 61개 국가·지역, 973개 학술대회 수록. AI·컴퓨터과학부터 의학, 생명과학까지. 무료, 계정 불필요.",
    keywords="학술대회,학회,마감일,논문,투고,초록,CFP,카운트다운,연구,의학,AI,컨퍼런스",
    description="""OiOi ConfMap은 학술대회와 논문 제출 마감일을 3D 지구본 위에 보여 줍니다. 어떤 학회가 언제, 어디서 열리고 마감까지 얼마나 남았는지 한눈에 확인하세요.

컴퓨터과학뿐 아니라 모든 학문 분야를 다룹니다: 컴퓨터과학·AI, 의학(마취통증의학, 중환자의학, 통증의학, 의료 AI·의료정보학, 일반의학 및 각 전문 분야), 생명과학, 물리·천문학, 수학, 지구·환경, 공학, 사회과학. 현재 데이터에는 61개 국가·지역의 학술대회 973개가 포함되어 있습니다.

3D 지구본
· 밤의 지구 위에 학술대회가 빛나는 점으로 표시됩니다. 드래그로 회전, 핀치로 확대하거나 평면 지도로 전환하세요
· 분야별로 필터링하고 학회를 탭하면 홀로그램 카드에 일정, 도시, 공식 웹사이트, 모든 마감일이 표시됩니다

이해하기 쉬운 마감 시간
· 마감일은 주최 측이 발표한 시간대(AoE 포함)로 저장되고 사용자의 현지 시간으로 변환되어 표시됩니다
· 실시간 카운트다운, 날짜별 목록, 검색 및 분야 필터

놓치지 마세요
· 한 번의 탭으로 저장, 마감 7일 전·1일 전·3시간 전 알림(선택 가능)
· 실시간 현황: 저장한 마감이 24시간 이내로 다가오면 잠금 화면과 Dynamic Island에 카운트다운 표시
· 홈 화면 및 잠금 화면 위젯
· 마감일을 캘린더에 추가하거나 분야별 캘린더 구독
· Siri와 단축어로 다음 마감 확인
· 저장한 학회는 사용자 본인의 iCloud로 동기화

6개 언어
한국어, English, 简体中文, 日本語, Español, Français — 앱 안에서 전환할 수 있습니다.

개인정보 보호
계정, 로그인, 광고, 분석, 추적이 없습니다. 앱은 공개된 학술대회 목록만 내려받으며, 저장한 학회와 설정은 기기와 사용자 본인의 iCloud에만 보관됩니다. 내장 데이터로 오프라인에서도 사용할 수 있습니다.

데이터 출처
데이터는 공개 자료(MIT 라이선스의 오픈소스 프로젝트 ccf-deadlines 포함)와 각 학술대회 공식 웹사이트에서 정리했습니다. 라이선스는 앱의 설정에서 확인할 수 있습니다. 학술대회 이름의 권리는 각 주최 측에 있습니다. OiOi ConfMap은 독립적인 도구이며 어떤 학술대회나 주최 측과도 제휴하거나 보증받지 않았습니다.

참고
마감일은 변경되거나 연장될 수 있습니다. 제출 전에 반드시 공식 웹사이트에서 날짜를 확인하세요. 오류를 발견하셨나요? 설정 → 데이터 오류 신고 또는 ylx3020129@gmail.com으로 알려 주세요.""",
)

ES = dict(
    name="OiOi ConfMap",
    subtitle="Mapa de plazos de congresos",
    promotionalText="Plazos de congresos académicos de todas las áreas en un globo 3D: 973 congresos en 61 países, de IA e informática a medicina y biología. Gratis y sin cuenta.",
    keywords="congreso,conferencia,plazo,fecha límite,call for papers,resumen,académico,investigación,IA,medicina",
    description="""OiOi ConfMap muestra los congresos académicos y sus plazos de envío en un globo terráqueo 3D, para que veas de un vistazo qué viene, dónde y cuánto tiempo queda.

Cubre todas las áreas académicas, no solo la informática: Informática e IA, Medicina (anestesiología, medicina intensiva, medicina del dolor, IA médica e informática médica, medicina general y especialidades), Ciencias de la vida, Física y astronomía, Matemáticas, Tierra y medio ambiente, Ingeniería y Ciencias sociales. Los datos actuales incluyen 973 ediciones de congresos en 61 países y regiones.

Globo 3D
· Cada congreso es un punto de luz sobre la Tierra de noche; arrastra para girar, pellizca para acercar o cambia a un mapa plano
· Filtra por disciplina y toca un congreso para abrir su tarjeta holográfica: fechas, ciudad, sitio oficial y todos los plazos

Plazos claros
· Los plazos se guardan en la zona horaria del organizador (incluida AoE) y se muestran en tu hora local
· Cuentas atrás en tiempo real, agrupadas por día, con búsqueda y filtros por disciplina

No te pierdas ninguno
· Guarda un congreso con un toque; recordatorios 7 días, 1 día y 3 horas antes (a tu elección)
· Actividad en vivo: en las últimas 24 horas antes de un plazo guardado, la cuenta atrás aparece en la pantalla bloqueada y en la Dynamic Island
· Widgets para la pantalla de inicio y la pantalla bloqueada
· Añade un plazo a tu calendario o suscríbete al calendario de una disciplina
· Siri y Atajos: pregunta por el próximo plazo
· Los congresos guardados se sincronizan con tu propio iCloud

Seis idiomas
Español, English, 简体中文, 日本語, 한국어 y Français, seleccionables dentro de la app.

Privacidad
Sin cuenta, sin inicio de sesión, sin anuncios, sin analítica y sin rastreo. La app solo descarga la lista pública de congresos; tus congresos guardados y tus ajustes se quedan en tu dispositivo y en tu propio iCloud. Los datos integrados permiten usarla sin conexión.

Fuentes de datos
La lista se elabora a partir de fuentes públicas, incluido el proyecto de código abierto ccf-deadlines (licencia MIT) y los sitios oficiales de los congresos; las licencias figuran en Ajustes dentro de la app. Los nombres de los congresos pertenecen a sus organizadores. OiOi ConfMap es una herramienta independiente y no está afiliada ni respaldada por ningún congreso u organizador.

Ten en cuenta
Los plazos cambian y a veces se amplían. Confirma siempre las fechas en el sitio oficial del congreso antes de enviar tu trabajo. ¿Has visto un error? Ajustes → Informar de un error en los datos, o escribe a ylx3020129@gmail.com.""",
)

FR = dict(
    name="OiOi ConfMap",
    subtitle="Dates limites de conférences",
    promotionalText="Les dates limites des conférences académiques sur un globe 3D : 973 conférences dans 61 pays, de l'IA à la médecine et aux sciences de la vie. Gratuit, sans compte.",
    keywords="conférence,congrès,date limite,appel à communications,soumission,résumé,recherche,IA,médecine",
    description="""OiOi ConfMap place les conférences académiques et leurs dates limites de soumission sur un globe 3D : vous voyez d'un coup d'œil ce qui arrive, où, et combien de temps il reste.

Toutes les disciplines sont couvertes, pas seulement l'informatique : informatique et IA, médecine (anesthésiologie, médecine intensive, médecine de la douleur, IA médicale et informatique médicale, médecine générale et spécialités), sciences de la vie, physique et astronomie, mathématiques, Terre et environnement, ingénierie et sciences sociales. Les données actuelles recensent 973 éditions de conférences dans 61 pays et régions.

Globe 3D
· Chaque conférence est un point lumineux sur la Terre de nuit ; faites glisser pour tourner, pincez pour zoomer, ou passez à une carte plane
· Filtrez par discipline et touchez une conférence pour ouvrir sa carte holographique : dates, ville, site officiel et toutes les échéances

Des échéances claires
· Les dates limites sont enregistrées dans le fuseau horaire de l'organisateur (AoE compris) et affichées à votre heure locale
· Comptes à rebours en temps réel, regroupés par jour, avec recherche et filtres par discipline

Ne ratez plus rien
· Enregistrez une conférence d'un toucher ; rappels 7 jours, 1 jour et 3 heures avant (au choix)
· Activité en direct : dans les dernières 24 heures avant une échéance enregistrée, le compte à rebours s'affiche sur l'écran verrouillé et dans la Dynamic Island
· Widgets pour l'écran d'accueil et l'écran verrouillé
· Ajoutez une échéance à votre calendrier ou abonnez-vous au calendrier d'une discipline
· Siri et Raccourcis : demandez la prochaine échéance
· Vos conférences enregistrées se synchronisent via votre propre iCloud

Six langues
Français, English, 简体中文, 日本語, 한국어 et Español, au choix dans l'app.

Confidentialité
Pas de compte, pas de connexion, pas de publicité, pas d'analyse, pas de suivi. L'app télécharge uniquement la liste publique des conférences ; vos favoris et réglages restent sur votre appareil et dans votre propre iCloud. Les données intégrées permettent de l'utiliser hors ligne.

Sources des données
La liste est établie à partir de sources publiques, dont le projet open source ccf-deadlines (licence MIT) et les sites officiels des conférences ; les licences sont indiquées dans Réglages, dans l'app. Les noms des conférences appartiennent à leurs organisateurs. OiOi ConfMap est un outil indépendant, sans affiliation ni approbation d'aucune conférence ni d'aucun organisateur.

À noter
Les dates limites changent et sont parfois prolongées. Vérifiez toujours les dates sur le site officiel de la conférence avant de soumettre. Une erreur ? Réglages → Signaler une erreur de données, ou écrivez à ylx3020129@gmail.com.""",
)

META = {
    "version": "1.0.0",
    "build": "6",
    "copyright": "2026 Lixin Yin",
    "releaseType": "AFTER_APPROVAL",
    "primaryCategory": "REFERENCE",
    "secondaryCategory": "EDUCATION",
    "privacyPolicyUrl": "https://2023anita.github.io/oioi-confmap-ios/privacy.html",
    "supportUrl": "https://2023anita.github.io/oioi-confmap-ios/support.html",
    "fallbackName": "OiOi ConfMap",
    "contentRights": "USES_THIRD_PARTY_CONTENT",
    "healthOrWellnessTopics": False,
    # screenshot folder per store locale (appstore/screenshots/{iphone,ipad}/<folder>/)
    "screenshotFolders": {"en-US": "en", "zh-Hans": "zh-Hans", "ja": "ja", "ko": "ko", "es-MX": "es", "es-ES": "es", "fr-FR": "fr"},
    "review": {
        "contactFirstName": "Lixin",
        "contactLastName": "Yin",
        "contactPhone": "+86 17766380822",
        "contactEmail": "ylx3020129@gmail.com",
        "demoAccountRequired": False,
        "notes": """No login, no account, no in-app purchases, no ads, no analytics.

What the app does: shows public academic conferences (973 editions, 61 countries, all disciplines) and their submission deadlines on a 3D globe, with countdowns converted to the device's local time.

How to review: on first launch pick any disciplines (or skip to follow all). Tab 1 Globe: drag/pinch the globe, tap a marker or a list row to open the holographic conference card (dates, city, official site, deadlines, Save, Add to Calendar, Share). Tab 2 Deadlines: countdown list with search and filters. Tab 3 Saved. Tab 4 Settings: reminders, Live Activity, language (six languages, switches instantly), data source & licences, privacy.

Network: the app only downloads the public conference list (JSON/.ics). Primary source is https://oioi-academy.com/conferences/api/v1/ (the developer's own site; not deployed yet, returns 404), so the app falls back to the developer's public mirror of the same files on GitHub: https://raw.githubusercontent.com/2023Anita/oioi-confmap-ios/main/data/api/v1/all.json. If both fail it uses the copy bundled in the app, so it works offline. No personal data is sent.

Notifications are local (no push). The Live Activity is started locally and only appears when a saved (bookmarked) conference has a deadline within the next 24 hours; widgets show the next deadlines. Calendar uses write-only access when the user taps Add to Calendar. Saved conferences sync via the user's own iCloud key-value store.

Content: conference names, dates and links come from public sources, including the open-source ccf-deadlines and conference-map projects (MIT licence), GeoNames (CC BY 4.0) and the developer's own compilation from official conference websites; map imagery is NASA Black Marble / Natural Earth (public domain), flags from flag-icons (MIT); all licences are shown in Settings > Data sources & licences. The app is independent and not affiliated with any conference; it tells users to confirm dates on official websites.

Contact: Lixin Yin, ylx3020129@gmail.com, +86 17766380822.""",
    },
    "locales": {"en-US": EN, "zh-Hans": ZH, "ja": JA, "ko": KO, "es-MX": ES, "es-ES": ES, "fr-FR": FR},
}

LIMITS = {"name": 30, "subtitle": 30, "promotionalText": 170, "keywords": 100, "description": 4000}

if __name__ == "__main__":
    bad = []
    for loc, d in META["locales"].items():
        for k, lim in LIMITS.items():
            n = len(d[k])
            if n > lim:
                bad.append(f"{loc}.{k} {n}>{lim}")
        print(loc, {k: len(d[k]) for k in LIMITS})
    assert len(META["review"]["notes"]) <= 4000, len(META["review"]["notes"])
    if bad:
        raise SystemExit("Too long: " + ", ".join(bad))
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "metadata.json")
    json.dump(META, open(out, "w"), ensure_ascii=False, indent=1)
    print("wrote", out)
