"""The "Share to BabyMeter" part of the What's New, for the version whose build carries the extension."""

EN = """What's new in 2.3

Share to BabyMeter
• In Photos, WhatsApp or any app, tap Share and choose BabyMeter.
• Save it as a moment or as a first, without leaving the app you're in.
• It's dated the day the photo was taken, and the likely firsts for your baby's age come first.
• Several photos and videos at once are part of BabyMeter Plus.

New moments added in the app now start on the day the photo was taken, too.

And small fixes, on the way to the perfect experience."""

SHARE = {
    "en-US": EN, "en-CA": EN, "en-AU": EN, "en-GB": EN,
    "ar-SA": """الجديد في 2.3

شارك إلى بيبي ميتر
• من الصور أو واتساب أو أي تطبيق، اضغط مشاركة واختر بيبي ميتر.
• احفظها كلحظة أو أول مرة، دون أن تغادر التطبيق الذي أنت فيه.
• تُحفظ بتاريخ يوم التقاطها، وتظهر أولًا الأوائل الأقرب لعمر طفلك.
• إضافة عدة صور وفيديوهات معًا ضمن بيبي ميتر بلس.

واللحظات التي تضيفها من داخل التطبيق تبدأ أيضًا بتاريخ يوم التقاط الصورة.

وإصلاحات صغيرة نحو تجربة مثالية.""",
    "es-MX": """Novedades de la 2.3

Comparte con BabyMeter
• En Fotos, WhatsApp o cualquier app, toca Compartir y elige BabyMeter.
• Guárdalo como momento o como primera vez, sin salir de la app en la que estás.
• Lleva la fecha en que se tomó la foto, y aparecen primero las primeras veces más probables para la edad de tu bebé.
• Agregar varias fotos y videos a la vez es parte de BabyMeter Plus.

Los momentos que agregas dentro de la app también empiezan con la fecha de la foto.

Y pequeños arreglos, camino a la experiencia perfecta.""",
    "pt-BR": """Novidades da 2.3

Compartilhe com o BabyMeter
• No Fotos, WhatsApp ou em qualquer app, toque em Compartilhar e escolha o BabyMeter.
• Salve como momento ou como primeira vez, sem sair do app em que você está.
• Fica com a data em que a foto foi tirada, e as primeiras vezes mais prováveis para a idade do bebê aparecem primeiro.
• Adicionar várias fotos e vídeos de uma vez faz parte do BabyMeter Plus.

Os momentos adicionados dentro do app também começam com a data da foto.

E pequenas correções, rumo à experiência perfeita.""",
    "fr-FR": """Nouveautés de la 2.3

Partagez vers BabyMeter
• Dans Photos, WhatsApp ou n'importe quelle app, touchez Partager et choisissez BabyMeter.
• Enregistrez-la comme moment ou comme première fois, sans quitter l'app où vous êtes.
• Elle porte la date de la prise de vue, et les premières fois les plus probables à l'âge de votre bébé s'affichent en premier.
• L'ajout de plusieurs photos et vidéos à la fois fait partie de BabyMeter Plus.

Les moments ajoutés dans l'app commencent eux aussi à la date de la photo.

Et de petites corrections, vers une expérience parfaite.""",
    "de-DE": """Neu in 2.3

An BabyMeter teilen
• Tippe in Fotos, WhatsApp oder jeder anderen App auf „Teilen“ und wähle BabyMeter.
• Speichere es als Moment oder als erstes Mal, ohne die App zu verlassen, in der du gerade bist.
• Es bekommt das Datum der Aufnahme, und die ersten Male, die zum Alter deines Babys passen, stehen oben.
• Mehrere Fotos und Videos auf einmal gehören zu BabyMeter Plus.

Auch Momente, die du in der App hinzufügst, beginnen jetzt mit dem Aufnahmedatum.

Dazu kleine Verbesserungen für das perfekte Erlebnis.""",
    "tr": """2.3'teki yenilikler

BabyMeter'a paylaş
• Fotoğraflar, WhatsApp ya da herhangi bir uygulamada Paylaş'a dokun ve BabyMeter'ı seç.
• Bulunduğun uygulamadan çıkmadan an ya da ilk olarak kaydet.
• Fotoğrafın çekildiği günün tarihini alır; bebeğinin yaşına en uygun ilkler önce gelir.
• Aynı anda birden çok fotoğraf ve video eklemek BabyMeter Plus'a dahildir.

Uygulama içinde eklediğin anlar da artık fotoğrafın çekildiği günle başlar.

Ve kusursuz deneyim için küçük düzeltmeler.""",
}
for loc, t in SHARE.items():
    assert len(t) <= 4000, loc
