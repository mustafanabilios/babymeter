"""What's New for 2.3.0, per App Store locale. WITH_SHARE=1 adds the share sheet, if the build has it."""
import os
import copy_share

FOODS = {
    "en": ("What's new in 2.3", """First tastes
• What to offer next: iron first, then variety.
• How to serve more than 40 foods safely, at 6 months and from 9 months.
• The nine common allergens in one place, and a 3-day watch after each new food.
• One tap saves a taste for the whole family, and the doctor's report includes it.
• The guide and safety notes are free. BabyMeter Plus saves unlimited foods.

Growth for babies born early
• Growth curves and percentiles now use the corrected age until 24 months, the way pediatricians read them.""",
           "And small fixes, on the way to the perfect experience."),
    "ar": ("الجديد في 2.3", """أول الأطعمة
• ماذا تقدّم بعدها: الحديد أولًا ثم التنويع.
• كيف تقدّم أكثر من 40 طعامًا بأمان، بعمر 6 أشهر ومن 9 أشهر.
• مسببات الحساسية التسعة الشائعة في مكان واحد، ومتابعة 3 أيام بعد كل طعام جديد.
• ضغطة واحدة تحفظ التجربة لكل العائلة، وتظهر في تقرير الطبيب.
• الدليل وملاحظات السلامة مجانية. ومع بيبي ميتر بلس تحفظ أطعمة بلا حدود.

نمو الأطفال المولودين مبكرًا
• منحنيات النمو والمئينات تستخدم الآن العمر المصحّح حتى 24 شهرًا، كما يقرؤها أطباء الأطفال.""",
           "وإصلاحات صغيرة نحو تجربة مثالية."),
    "es": ("Novedades de la 2.3", """Primeros sabores
• Qué ofrecer después: primero hierro, luego variedad.
• Cómo servir más de 40 alimentos de forma segura, a los 6 meses y desde los 9.
• Los nueve alérgenos comunes en un solo lugar y 3 días de observación tras cada alimento nuevo.
• Un toque guarda la prueba para toda la familia, y aparece en el informe para el pediatra.
• La guía y las notas de seguridad son gratis. BabyMeter Plus guarda alimentos sin límite.

Crecimiento de bebés prematuros
• Las curvas y percentiles usan ahora la edad corregida hasta los 24 meses, como las leen los pediatras.""",
           "Y pequeños arreglos, camino a la experiencia perfecta."),
    "pt": ("Novidades da 2.3", """Primeiros sabores
• O que oferecer depois: primeiro ferro, depois variedade.
• Como servir mais de 40 alimentos com segurança, aos 6 meses e a partir dos 9.
• Os nove alérgenos comuns em um só lugar e 3 dias de observação após cada alimento novo.
• Um toque salva a prova para toda a família, e ela aparece no relatório do pediatra.
• O guia e as notas de segurança são grátis. O BabyMeter Plus salva alimentos sem limite.

Crescimento de bebês prematuros
• As curvas e percentis agora usam a idade corrigida até os 24 meses, como os pediatras leem.""",
           "E pequenas correções, rumo à experiência perfeita."),
    "fr": ("Nouveautés de la 2.3", """Premières saveurs
• Quoi proposer ensuite : le fer d'abord, puis la variété.
• Comment servir plus de 40 aliments sans danger, à 6 mois et à partir de 9 mois.
• Les neuf allergènes courants au même endroit, et 3 jours de surveillance après chaque nouvel aliment.
• Un geste enregistre l'essai pour toute la famille, et il figure dans le rapport pour le pédiatre.
• Le guide et les notes de sécurité sont gratuits. BabyMeter Plus enregistre un nombre illimité d'aliments.

Croissance des bébés prématurés
• Les courbes et percentiles utilisent désormais l'âge corrigé jusqu'à 24 mois, comme les lisent les pédiatres.""",
           "Et de petites corrections, vers une expérience parfaite."),
    "de": ("Neu in 2.3", """Erste Bissen
• Was als Nächstes dran ist: zuerst Eisen, dann Abwechslung.
• Wie du über 40 Lebensmittel sicher servierst, mit 6 Monaten und ab 9 Monaten.
• Die neun häufigen Allergene an einem Ort und 3 Tage Beobachtung nach jedem neuen Lebensmittel.
• Ein Tippen speichert den Versuch für die ganze Familie, und er steht im Bericht für die Kinderarztpraxis.
• Ratgeber und Sicherheitshinweise sind kostenlos. BabyMeter Plus speichert unbegrenzt viele Lebensmittel.

Wachstum von Frühgeborenen
• Wachstumskurven und Perzentilen nutzen jetzt bis 24 Monate das korrigierte Alter, so wie Kinderärzte sie lesen.""",
           "Dazu kleine Verbesserungen für das perfekte Erlebnis."),
    "tr": ("2.3'teki yenilikler", """İlk tatlar
• Sırada ne var: önce demir, sonra çeşit.
• 40'tan fazla besini 6. ayda ve 9. aydan itibaren güvenle nasıl sunacağın.
• Dokuz yaygın alerjen tek yerde ve her yeni besinden sonra 3 günlük izleme.
• Tek dokunuş denemeyi tüm aile için kaydeder ve doktor raporunda görünür.
• Rehber ve güvenlik notları ücretsiz. BabyMeter Plus sınırsız besin kaydeder.

Erken doğan bebeklerde büyüme
• Büyüme eğrileri ve persentiller artık çocuk doktorlarının okuduğu gibi 24 aya kadar düzeltilmiş yaşı kullanır.""",
           "Ve kusursuz deneyim için küçük düzeltmeler."),
}

WHATS_NEW = {}
for loc, share in copy_share.SHARE.items():
    title, body, end = FOODS[loc.split("-")[0]]
    parts = [title, body] + (share.split("\n\n")[1:-1] if os.environ.get("WITH_SHARE") else []) + [end]
    WHATS_NEW[loc] = "\n\n".join(parts)
    assert len(WHATS_NEW[loc]) <= 4000, loc
