"""What's New for 2.1.0, per App Store locale."""

EN = """What's new in 2.1

Doctor visit kit, built by a pediatrician
• Your next check-up, and what usually happens there.
• Questions to ask: write them down as they come up, tick them off at the visit. Add one straight from any guide answer.
• A one-page report for the doctor: growth with WHO percentiles, skills to discuss, teeth, feeds and sleep, sick days and your questions. Share or print it in a tap (BabyMeter Plus).

Sick day log, shared by both parents
• Temperatures, medicines and symptoms in one place, with "last medicine 3 h ago, given by Dad". No more "did you already give it?"
• When to call the doctor about a fever, by age.
• The other parent gets a notification when a medicine is logged.

Plus a reminder three days before each check-up, and small fixes."""

GB = EN.replace("Dad", "Dad").replace("pediatrician", "paediatrician")

WHATS_NEW = {
    "en-US": EN, "en-CA": EN, "en-AU": GB, "en-GB": GB,
    "ar-SA": """الجديد في 2.1

زيارة الطبيب، كما يصممها طبيب أطفال
• فحصك القادم، وما يحدث فيه عادةً.
• أسئلة للطبيب: اكتبها وقت ما تخطر لك، وأشّر عليها في الزيارة. وأضف سؤالًا مباشرة من أي إجابة في الدليل.
• تقرير من صفحة واحدة للطبيب: النمو مع مئينات منظمة الصحة العالمية، المهارات للنقاش، الأسنان، الرضاعة والنوم، أيام المرض وأسئلتك. شاركه أو اطبعه بلمسة (بيبي ميتر بلس).

سجل المرض، مشترك بين الأب والأم
• الحرارة والأدوية والأعراض في مكان واحد، مع «آخر دواء قبل 3 ساعات، أعطاه بابا». لا مزيد من «هل أعطيته الدواء؟»
• متى تتصل بالطبيب بسبب الحرارة، حسب العمر.
• يصل الطرفَ الآخر إشعار عند تسجيل دواء.

وتذكير قبل كل فحص بثلاثة أيام، وتحسينات صغيرة.""",
    "es-MX": """Novedades de la 2.1

Visita al pediatra, diseñada por un pediatra
• Tu próxima revisión y lo que suele pasar en ella.
• Preguntas para el doctor: anótalas cuando surjan y márcalas en la consulta. Agrega una directo desde cualquier respuesta de la guía.
• Un reporte de una página para el doctor: crecimiento con percentiles de la OMS, logros a comentar, dientes, tomas y sueño, días de enfermedad y tus preguntas. Compártelo o imprímelo en un toque (BabyMeter Plus).

Registro de días de enfermedad, compartido por mamá y papá
• Temperatura, medicinas y síntomas en un solo lugar, con «última medicina hace 3 h, la dio papá».
• Cuándo llamar al doctor por fiebre, según la edad.
• El otro papá recibe un aviso cuando se registra una medicina.

Además, un recordatorio tres días antes de cada revisión y pequeños arreglos.""",
    "pt-BR": """Novidades da 2.1

Consulta pediátrica, pensada por um pediatra
• Sua próxima consulta de rotina e o que costuma acontecer nela.
• Perguntas para o médico: anote quando surgirem e marque na consulta. Adicione uma direto de qualquer resposta do guia.
• Um relatório de uma página para o médico: crescimento com percentis da OMS, marcos para conversar, dentes, mamadas e sono, dias de doença e suas perguntas. Compartilhe ou imprima em um toque (BabyMeter Plus).

Registro de dias de doença, compartilhado por mãe e pai
• Febre, remédios e sintomas em um só lugar, com “último remédio há 3 h, dado pelo pai”.
• Quando ligar para o médico por febre, conforme a idade.
• O outro responsável recebe uma notificação quando um remédio é registrado.

E um lembrete três dias antes de cada consulta, além de pequenas correções.""",
    "fr-FR": """Nouveautés de la 2.1

Visite chez le pédiatre, pensée par un pédiatre
• Votre prochain rendez-vous de suivi et ce qui s'y passe en général.
• Questions pour le médecin : notez-les quand elles viennent et cochez-les pendant la visite. Ajoutez-en une depuis n'importe quelle réponse du guide.
• Un compte rendu d'une page pour le médecin : croissance avec percentiles OMS, étapes à aborder, dents, tétées et sommeil, jours de maladie et vos questions. À partager ou imprimer en un geste (BabyMeter Plus).

Journal des jours de maladie, partagé par les deux parents
• Température, médicaments et symptômes au même endroit, avec « dernier médicament il y a 3 h, donné par Papa ».
• Quand appeler le médecin pour une fièvre, selon l'âge.
• L'autre parent reçoit une notification quand un médicament est noté.

Et un rappel trois jours avant chaque rendez-vous, plus de petites corrections.""",
    "de-DE": """Neu in 2.1

Arztbesuch, gestaltet von einem Kinderarzt
• Deine nächste Vorsorgeuntersuchung und was dort meist passiert.
• Fragen an den Arzt: notiere sie, wenn sie dir einfallen, und hake sie beim Termin ab. Füge eine direkt aus jeder Ratgeber-Antwort hinzu.
• Ein einseitiger Bericht für den Arzt: Wachstum mit WHO-Perzentilen, Meilensteine zum Besprechen, Zähne, Mahlzeiten und Schlaf, Krankheitstage und deine Fragen. Teilen oder drucken mit einem Tipp (BabyMeter Plus).

Krankheitstagebuch für beide Eltern
• Fieber, Medikamente und Symptome an einem Ort, mit „letztes Medikament vor 3 Std., gegeben von Papa“.
• Wann du wegen Fieber den Arzt anrufen solltest, je nach Alter.
• Der andere Elternteil wird benachrichtigt, wenn ein Medikament eingetragen wird.

Dazu eine Erinnerung drei Tage vor jeder Untersuchung und kleine Verbesserungen.""",
    "tr": """2.1'deki yenilikler

Bir çocuk doktorunun tasarladığı doktor ziyareti
• Sıradaki kontrolün ve orada genelde neler olduğu.
• Doktora sorular: aklına geldikçe yaz, muayenede işaretle. Rehberdeki herhangi bir yanıttan doğrudan ekle.
• Doktor için tek sayfalık rapor: DSÖ persentilleriyle büyüme, konuşulacak gelişim adımları, dişler, beslenme ve uyku, hasta günler ve soruların. Tek dokunuşla paylaş ya da yazdır (BabyMeter Plus).

Anne ve babanın ortak hastalık günlüğü
• Ateş, ilaçlar ve belirtiler tek yerde: "son ilaç 3 saat önce, babası verdi".
• Ateşte doktoru ne zaman araman gerektiği, yaşa göre.
• Bir ilaç kaydedildiğinde diğer ebeveyne bildirim gelir.

Ayrıca her kontrolden üç gün önce bir hatırlatma ve küçük düzeltmeler.""",
}
for loc, t in WHATS_NEW.items():
    assert len(t) <= 4000, loc
