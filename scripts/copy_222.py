"""What's New for 2.2.2: family news sooner, then what 2.2.1 and 2.2 brought."""
import copy_221

NEW = {
    "en": ("What's new in 2.2.2", "Family news, sooner\n• Photos and videos keep sending after you leave the app.\n• iCloud can alert you to new memories even when BabyMeter is closed.\n• Check the sync in Family & settings: compare this phone with iCloud."),
    "ar": ("الجديد في 2.2.2", "جديد العائلة يصلك أسرع\n• الصور والفيديوهات تكمل إرسالها بعد خروجك من التطبيق.\n• ينبّهك iCloud إلى الذكريات الجديدة حتى والتطبيق مغلق.\n• افحص المزامنة من العائلة والإعدادات: قارن هذا الجوال مع iCloud."),
    "es": ("Novedades de la 2.2.2", "Las novedades de la familia, antes\n• Las fotos y los videos se siguen enviando al salir de la app.\n• iCloud puede avisarte de nuevos recuerdos aunque BabyMeter esté cerrada.\n• Comprueba la sincronización en Familia y ajustes: compara este teléfono con iCloud."),
    "pt": ("Novidades da 2.2.2", "Novidades da família, mais cedo\n• Fotos e vídeos continuam sendo enviados depois que você sai do app.\n• O iCloud pode avisar sobre novas memórias mesmo com o BabyMeter fechado.\n• Verifique a sincronização em Família e ajustes: compare este telefone com o iCloud."),
    "fr": ("Nouveautés de la 2.2.2", "Les nouvelles de la famille, plus vite\n• Les photos et vidéos continuent de s'envoyer quand vous quittez l'app.\n• iCloud peut vous signaler les nouveaux souvenirs même si BabyMeter est fermée.\n• Vérifiez la synchronisation dans Famille et réglages : comparez ce téléphone avec iCloud."),
    "de": ("Neu in 2.2.2", "Neues aus der Familie, schneller\n• Fotos und Videos werden weiter gesendet, wenn du die App verlässt.\n• iCloud kann dich auf neue Erinnerungen hinweisen, auch wenn BabyMeter geschlossen ist.\n• Prüfe die Synchronisierung unter „Familie & Einstellungen“: Vergleiche dieses iPhone mit iCloud."),
    "tr": ("2.2.2'deki yenilikler", "Aileden haberler daha erken\n• Fotoğraf ve videolar uygulamadan çıktıktan sonra da gönderilmeye devam eder.\n• BabyMeter kapalıyken bile iCloud yeni anıları haber verebilir.\n• Aile ve ayarlar bölümünde eşzamanlamayı kontrol et: bu telefonu iCloud ile karşılaştır."),
}
WHATS_NEW = {}
for loc, text in copy_221.WHATS_NEW.items():
    title, new = NEW[loc.split("-")[0]]
    WHATS_NEW[loc] = "\n\n".join([title, new] + text.split("\n\n")[1:])
    assert len(WHATS_NEW[loc]) <= 4000, loc
