"""What's New for 2.2.1: the code fix first, then what 2.2 brought a few days ago."""
import copy_220

FIX = {
    "en": ("What's new in 2.2.1", "Codes open Plus right away\n• Redeem a code and BabyMeter Plus is on at once. If your code didn't work before, open the app and Plus is active.\n• Restore purchases now tells you what it found.", "Also new in 2.2"),
    "ar": ("الجديد في 2.2.1", "الرمز يفعّل بلس فورًا\n• استخدم الرمز ويتفعّل بيبي ميتر بلس في الحال. وإن لم يعمل رمزك من قبل، افتح التطبيق وستجد بلس مفعّلًا.\n• زر استعادة المشتريات يخبرك الآن بالنتيجة.", "والجديد أيضًا في 2.2"),
    "es": ("Novedades de la 2.2.1", "Los códigos activan Plus al instante\n• Canjea un código y BabyMeter Plus se activa enseguida. Si el tuyo no funcionó antes, abre la app y Plus estará activo.\n• Restaurar compras ahora te dice qué encontró.", "También nuevo en la 2.2"),
    "pt": ("Novidades da 2.2.1", "Códigos ativam o Plus na hora\n• Resgate um código e o BabyMeter Plus é ativado na hora. Se o seu não funcionou antes, abra o app e o Plus estará ativo.\n• Restaurar compras agora mostra o resultado.", "Também novo na 2.2"),
    "fr": ("Nouveautés de la 2.2.1", "Les codes activent Plus aussitôt\n• Utilisez un code et BabyMeter Plus s'active tout de suite. Si le vôtre n'avait pas marché, ouvrez l'app : Plus est actif.\n• Restaurer les achats vous indique maintenant le résultat.", "Aussi nouveau dans la 2.2"),
    "de": ("Neu in 2.2.1", "Codes schalten Plus sofort frei\n• Löse einen Code ein und BabyMeter Plus ist sofort aktiv. Hat deiner vorher nicht funktioniert, öffne die App und Plus ist aktiv.\n• „Käufe wiederherstellen“ zeigt dir jetzt das Ergebnis.", "Ebenfalls neu seit 2.2"),
    "tr": ("2.2.1'deki yenilikler", "Kodlar Plus'ı hemen açar\n• Kodu kullan, BabyMeter Plus anında açılsın. Kodun daha önce çalışmadıysa uygulamayı aç, Plus etkin olacak.\n• Satın alımları geri yükle artık sonucu gösteriyor.", "2.2 ile gelen diğer yenilikler"),
}
WHATS_NEW = {}
for loc, text in copy_220.WHATS_NEW.items():
    title, fix, also = FIX[loc.split("-")[0]]
    WHATS_NEW[loc] = "\n\n".join([title, fix, also] + text.split("\n\n")[1:])
    assert len(WHATS_NEW[loc]) <= 4000, loc
