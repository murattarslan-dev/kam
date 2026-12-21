/// Kahramanlara özel savaş sözleri (Murat 17 Ara): takım sözü yok, her
/// kahramanın kendi efsanesinden çıkan sözleri var. Karşılaşma sözleri yalnız
/// söyleyenindir (karşılık yok).
///
/// Kurallar ([SpeechDirector]): ekranda tek balon; karşılaşma sözü o rakibe
/// ilk saldırıda ve savaşta bir kez; kahraman en fazla 3 sırada bir konuşur,
/// ölüm sözü bunun dışında.
library;

/// Bir söz, Türkçe ve İngilizce.
class Line {
  const Line(this.tr, this.en);

  final String tr;
  final String en;

  String of(String languageCode) => languageCode == 'tr' ? tr : en;
}

class HeroLines {
  const HeroLines({
    this.entry,
    this.critDealt,
    this.critTaken,
    this.death,
    this.encounters = const {},
  });

  /// Sahaya sürülünce.
  final Line? entry;

  /// Kritik vurunca.
  final Line? critDealt;

  /// Kritik yiyince.
  final Line? critTaken;

  /// Ölünce.
  final Line? death;

  /// Karşı takımdaki kahramana ilk saldırısında (kahraman kimliğine göre).
  final Map<String, Line> encounters;
}

const Map<String, HeroLines> heroLines = {
  'bozkurt': HeroLines(
    entry: Line(
      'Yolu ben gösteririm, ardımdan gelin!',
      'I lead the way. Follow me!',
    ),
    critDealt: Line(
      'Demir dağı eriten diş, seni mi eritmeyecek?',
      'The fang that melted an iron mountain, and you think you\'ll stand?',
    ),
    death: Line(
      'Kam... yolu artık sen bul.',
      'Kam... find the way yourself now.',
    ),
    encounters: {
      'itbarak': Line(
        'O gece ağıldan kaçtın, korkak. Kam kardeşine acıdı; ben sana '
            'acımam.',
        'You fled the fold that night, coward. The kam spared your brother; '
            'I will not spare you.',
      ),
      'sahmeran': Line(
        'O gece kanımı toprağa sen akıttın. Bu gece borcunu ödeyeceksin.',
        'That night you spilled my blood on the earth. Tonight you pay the debt.',
      ),
    },
  ),
  'tepegoz': HeroLines(
    entry: Line(
      'Günde iki adam, beş yüz koyun... Bugün haracı sizden alırım.',
      'Two men and five hundred sheep a day... Today you pay the tribute.',
    ),
    critTaken: Line(
      'Bu gözü bir kez oydular! İkincisine izin yok!',
      'They put out this eye once! There will be no second time!',
    ),
    death: Line('Gözüm... yine gözüm...', 'My eye... my eye again...'),
    encounters: {
      'huma': Line(
        'Ak kanatlı... Anam da böyle ak kanatlarla inerdi Uzun Pınar\'a.',
        'White wings... My mother came down to the Long Spring on wings like these.',
      ),
      'itbarak': Line(
        'Sen de mi insan eti seversin, it oğlu? Sıraya gir.',
        'You like man-flesh too, dog-son? Wait your turn.',
      ),
    },
  ),
  'dagHani': HeroLines(
    entry: Line(
      'Adımı anmadan izin iste, yolcu.',
      'Ask leave without speaking my name, traveller.',
    ),
    critDealt: Line(
      'Dağ sabreder... ama bir gün çığ olur.',
      'The mountain is patient... until it becomes an avalanche.',
    ),
    death: Line('Taşımı yerine koyun...', 'Put my stone back in its place...'),
    encounters: {
      'bayanay': Line(
        'Ormanın avı senin, dağın avı benim. Sınırı unuttun mu?',
        'The forest\'s game is yours, the mountain\'s is mine. Forgot the border?',
      ),
      'merkut': Line(
        'Zirvemde yuva kuran kuş, kanadını bana mı açıyorsun?',
        'Bird that nests on my peak, you spread your wings against me?',
      ),
    },
  ),
  'sahmeran': HeroLines(
    entry: Line(
      'Sırrımı bilen çok, saklayan az.',
      'Many know my secret. Few keep it.',
    ),
    critDealt: Line(
      'Zehir de şifa da benim dilimde.',
      'Poison and cure both live on my tongue.',
    ),
    death: Line(
      'Kaynatın beni... ama ilk suyu kimse içmesin...',
      'Boil me... but let no one drink the first broth...',
    ),
    encounters: {
      'bozkurt': Line(
        'Yaşlı kurt, o gece seni öldürmedim. Bu gece merhamet yok.',
        'Old wolf, that night I spared you. Tonight there is no mercy.',
      ),
      'yelbegen': Line(
        'Yedi başın var, bir aklın yok.',
        'Seven heads, and not one mind among them.',
      ),
    },
  ),
  'arcura': HeroLines(
    entry: Line(
      'Orman benim, yol da benim. Kaybolmak istemiyorsan geri dön.',
      'The forest is mine, and so is the path. Turn back if you want to be found.',
    ),
    critDealt: Line('Gül bakalım! Gül, gül!', 'Laugh now! Laugh, laugh!'),
    death: Line(
      'Bir ağaç devrildi... orman yine de durur.',
      'One tree has fallen... the forest still stands.',
    ),
    encounters: {
      'semruk': Line(
        'Ateş kuşu! Ormanımda kanadını bile yakma!',
        'Fire bird! Don\'t so much as singe a wing in my forest!',
      ),
      'kambar': Line(
        'Kökü çürümüş ağaç, ormanımdan çık!',
        'Rotten-rooted tree, get out of my forest!',
      ),
    },
  ),
  'bayanay': HeroLines(
    entry: Line(
      'Ormanın payını verdin mi, avcı?',
      'Did you give the forest its share, hunter?',
    ),
    critDealt: Line(
      'Tek ok, tek av. Fazlası açgözlülük.',
      'One arrow, one kill. More is greed.',
    ),
    death: Line(
      'Ateşe yağ atın... beni unutmayın...',
      'Feed fat to the fire... do not forget me...',
    ),
    encounters: {
      'dagHani': Line(
        'Dağın avı senin olsun. Ormana adım atarsan av sensin.',
        'Keep the mountain\'s game. Step into my forest and you are the prey.',
      ),
      'itbarak': Line(
        'Köpek sürüsü ormanı kirletir. Avım sensin.',
        'A dog pack fouls the forest. You are my prey.',
      ),
    },
  ),
  'merkut': HeroLines(
    entry: Line('Ülgen\'in gözü üstünüzde!', 'Ülgen\'s eye is upon you!'),
    critDealt: Line(
      'Gökten bakan, kaçanı görür.',
      'Who watches from the sky sees those who flee.',
    ),
    death: Line(
      'Kanadım kırıldı... kutu göğe kim taşıyacak...',
      'My wing is broken... who will carry the kut now...',
    ),
    encounters: {
      'semruk': Line(
        'Kül kuşu! Gök senin değil.',
        'Ash bird! The sky is not yours.',
      ),
      'yelbegen': Line(
        'Yedi başına yedi pençe yeter.',
        'Seven heads, seven talons. Enough.',
      ),
    },
  ),
  'tulpar': HeroLines(
    entry: Line(
      'Kanadımı göremezsin, ama rüzgârını duyarsın!',
      'You can\'t see my wings, but you\'ll hear their wind!',
    ),
    critDealt: Line(
      'Rüzgârı yakalayan beni de yakalar!',
      'Catch the wind, and then you might catch me!',
    ),
    death: Line(
      'Kanadım... artık görünüyor...',
      'My wings... they can be seen now...',
    ),
    encounters: {
      'itbarak': Line(
        'Havla bakalım it oğlu, rüzgârı ısırabilirsen.',
        'Bark away, son of a hound, if you can bite the wind.',
      ),
      'kambar': Line(
        'Yılkının iyesi misin? Ben göğün atıyım.',
        'Master of the herds, are you? I am the horse of the sky.',
      ),
    },
  ),
  'huma': HeroLines(
    entry: Line(
      'Gölgem kimin üstüne düşerse, bugün onun günü.',
      'Whoever my shadow falls upon, today is their day.',
    ),
    critDealt: Line(
      'Taht da kanat da gökten iner!',
      'Thrones and wings alike come down from the sky!',
    ),
    death: Line(
      'Kanatlarım yoruldu... Baht sizinle olsun.',
      'My wings are weary... May fortune be with you.',
    ),
    encounters: {
      'alKarisi': Line(
        'Anaların ve yavruların üstünde benim kanadım var, sana yer yok.',
        'My wing is over the mothers and their young; there is no room for you.',
      ),
      'yalcuk': Line(
        'Sen Ay\'ı kararttın, ben sabahı getiririm.',
        'You darkened the Moon; I bring the morning.',
      ),
    },
  ),
  'abra': HeroLines(
    entry: Line(
      'Bu sulardan izinsiz kimse geçmez.',
      'No one crosses these waters without leave.',
    ),
    critDealt: Line('Derin su affetmez!', 'Deep water does not forgive!'),
    death: Line(
      'Deniz... beni geri çağırıyor...',
      'The sea... is calling me back...',
    ),
    encounters: {
      'sahmeran': Line(
        'Denize düşen yılana sarılır mı gerçekten?',
        'Does one who falls into the sea really cling to a serpent?',
      ),
      'bozkurt': Line(
        'Kurt suya girmez derler. Bir ilke ne dersin ufaklık?',
        'They say a wolf won\'t go into the water. How about a first, little one?',
      ),
    },
  ),
  'talayHan': HeroLines(
    entry: Line(
      'On dokuz denizin hanı geldi; dalgalar, susun!',
      'The khan of nineteen seas has come; waves, be still!',
    ),
    critDealt: Line(
      'Deniz kızınca gemi batar!',
      'When the sea rages, ships go down!',
    ),
    death: Line('Dalgalar... yatışıyor...', 'The waves... are calming...'),
    encounters: {
      'tepegoz': Line(
        'Tek gözünle denizin dibini göremezsin.',
        'With one eye you will never see the bottom of the sea.',
      ),
      'dagHani': Line(
        'Dağ da olsan ayağın ıslanır, kardeş.',
        'Mountain or not, your feet get wet, brother.',
      ),
    },
  ),
  'yutpa': HeroLines(
    entry: Line(
      'Karnım aç, gün daha yüksekte.',
      'I\'m hungry, and the sun is still high.',
    ),
    critDealt: Line('Bir lokmada!', 'In one bite!'),
    death: Line(
      'Güneş... boğazımda kaldı...',
      'The sun... is stuck in my throat...',
    ),
    encounters: {
      'arcura': Line(
        'Ağaç boyu olsan da bir lokmasın.',
        'Tall as a tree or not, you are one bite.',
      ),
      'bayanay': Line(
        'Avcı mısın, av mı? Ona midem karar verir.',
        'Hunter or prey? My stomach will decide.',
      ),
    },
  ),
  'yelbegen': HeroLines(
    entry: Line(
      'Yedi başım var, yedisi de aç!',
      'I have seven heads, and all seven are hungry!',
    ),
    critDealt: Line(
      'Bir baş ısırır, altısı güler!',
      'One head bites, the other six laugh!',
    ),
    death: Line(
      'Başlarım... birer birer... söndü...',
      'My heads... one by one... gone dark...',
    ),
    encounters: {
      'merkut': Line(
        'Kanadın yedi başıma yetmez, kartal.',
        'Your wings are not enough for my seven heads, eagle.',
      ),
      'talayHan': Line(
        'Denizini içerim de susuzluğum geçmez, han.',
        'I could drink your sea and still be thirsty, khan.',
      ),
    },
  ),
  'semruk': HeroLines(
    entry: Line(
      'Kaf Dağı\'ndan indim, ateşim yanımda!',
      'I came down from Mount Kaf, and my fire is with me!',
    ),
    critDealt: Line('Kanadım değen yanar!', 'Whatever my wing touches burns!'),
    death: Line(
      'Küllerim soğumadan dönerim.',
      'I will return before my ashes cool.',
    ),
    encounters: {
      'huma': Line(
        'Ak kuş, senin gölgen bana düşmez; ben ateşin kuşuyum.',
        'White bird, your shadow cannot fall on me; I am the bird of fire.',
      ),
      'tulpar': Line(
        'Akbuzat bizim yuvadan uçtu, tay. Kanadını kime borçlu olduğunu unutma.',
        'Akbuzat flew from our nest, foal. Don\'t forget who you owe your wings to.',
      ),
    },
  ),
  'yalcuk': HeroLines(
    entry: Line(
      'Ay karardı, ben doğdum.',
      'The moon went dark, and I was born.',
    ),
    critDealt: Line('Hilal keser!', 'The crescent cuts!'),
    death: Line(
      'Ay... yine karanlığa gömülüyor...',
      'The moon... sinks into darkness again...',
    ),
    encounters: {
      'yutpa': Line(
        'Ay\'ı yutacak boğaz daha doğmadı.',
        'The throat that can swallow the Moon has not been born.',
      ),
      'abra': Line(
        'Gelgiti ben çekerim, ejder; denizin bana bakar.',
        'I pull the tides, dragon; your sea answers to me.',
      ),
    },
  ),
  'alKarisi': HeroLines(
    entry: Line(
      'Gece benim, sessizlik benim.',
      'The night is mine, the silence is mine.',
    ),
    critDealt: Line('Nefesini aldım!', 'I took your breath!'),
    death: Line('Demir... kokusu geliyor...', 'I smell... iron...'),
    encounters: {
      'tulpar': Line(
        'Ne güzel bir at! Benim olsun mu?',
        'What a beautiful horse! Shall it be mine?',
      ),
      'huma': Line(
        'Kanadın her beşiğe yetmez, ak kuş.',
        'Your wing cannot cover every cradle, white bird.',
      ),
    },
  ),
  'itbarak': HeroLines(
    entry: Line(
      'Sürü geldi, kaçan kurtulmaz!',
      'The pack is here; no one who runs gets away!',
    ),
    critDealt: Line('Demir diş, demir pençe!', 'Iron fang, iron claw!'),
    death: Line('Sürü... beni bırakma...', 'Pack... don\'t leave me...'),
    encounters: {
      'bozkurt': Line(
        'Kurt, it sürüsünden kaçamaz; dişini dişime değdir.',
        'A wolf can\'t outrun the pack; set your fangs against mine.',
      ),
      'merkut': Line(
        'Neden yere inmiyorsun, korkuyor musun?',
        'Why won\'t you come down? Are you afraid?',
      ),
    },
  ),
  'kambar': HeroLines(
    entry: Line(
      'Yılkı benim sürüm, bozkır benim yurdum!',
      'The wild herd is my flock, the steppe my homeland!',
    ),
    critDealt: Line('Toynağın altında kal!', 'Stay under the hoof!'),
    death: Line('Yılkı... dağılmasın...', 'The herd... must not scatter...'),
    encounters: {
      'tulpar': Line(
        'Göğün atı da olsan yılkıdan doğdun, tay.',
        'Sky horse or not, you were born of the herd, foal.',
      ),
      'bayanay': Line(
        'Orman senin olsun, bozkır benim; avcını yılkımdan uzak tut.',
        'Keep the forest, the steppe is mine; keep your hunters from my herd.',
      ),
    },
  ),
};
