import 'dart:ui' show Offset;

import 'package:kam_core/kam_core.dart';
import 'package:kam_engine/kam_engine.dart';

import '../../sandbox/battle_screen.dart';
import '../../sandbox/battle_tutorial.dart';
import '../audio/music.dart';
import '../l10n/tx.dart';

/// Hikaye savaşları: bölüm dosyasındaki `battle:` satırı buradan kurulur.
///
/// Kimin savaşacağını sahne belirler; ekiptekiler oyuncunun geliştirdiği
/// kahramanlardır (kurulumu sunucu yapar, bkz. kam_core story_battles.dart).
class StoryBattle {
  const StoryBattle({
    this.id = '',
    required this.setup,
    required this.botName,
    this.difficulty = BotDifficulty.acemi,
    this.coach,
    this.scriptedLoss = false,
    this.music,
    this.target = const StoryTarget(1, 0),
  });

  /// Sunucudaki kimlik (storyBattleDefs anahtarı).
  final String id;
  final BattleSetup Function() setup;
  final String botName;
  final BotDifficulty difficulty;
  final BattleCoach? coach;

  /// Senaryo gereği yenilgi: sonuç ne olursa olsun hikaye devam eder.
  final bool scriptedLoss;

  /// Rakibin ayarlandığı ekip gelişimi.
  final StoryTarget target;

  /// Savaşta çalan müzik.
  final MusicTrack? music;
}

/// Babanın öğretici sözleri (Murat onayı, 18 Ara): elementler, roller,
/// Uluma ve zehir. Zehir sözü, düşman ilk kez zehirlendiği Önsöz savaşında
/// çıkar.
String get _ulumaLine => tx(
  'Kurdun uluması dostunun kanını kızdırır. Başının üstündeki işareti '
      'gördün mü? Sönene dek dişi daha derin girer.',
  'The wolf\'s howl heats its friends\' blood. See the sign above its head? '
      'Until it fades, its fangs bite deeper.',
);

/// Kurt (a0) bu sıra evrimleşemiyorsa evrim adımları atlanır.
bool _noEvolve(BattleState s) {
  final u = s.unitById('a0');
  return u == null ||
      !u.onField ||
      u.tier >= u.ownedTier ||
      s.sideOf(Side.a).kut < Rules.evolveCostTier2;
}

bool _noRound2Wolf(BattleState s) => _noEvolve(s) && _noToz2(s);

bool _wolfGone(BattleState s) => !(s.unitById('a0')?.onField ?? false);

bool _iyeGone(BattleState s) => !(s.unitById('a1')?.onField ?? false);

/// Ö1 adım adım öğreticisi (Murat 18 Ara): telefonu ilk kez eline alan
/// birine bile savaşın her düğmesini sırayla gösterir. Metinler bizim
/// (Murat Ö1 metnini bize bıraktı).
List<TutStep> get _p1Tutorial => [
  TutStep(
    tx(
      'Bağı tutmayı savaşta öğreneceksin. Her şeyi sırayla göstereceğim; '
          'sözüm bitince DEVAM\'a dokun.',
      'You will learn to hold the bond in battle. I will show you everything in turn; '
          'when I finish speaking, tap NEXT.',
    ),
  ),
  TutStep(
    tx(
      'En üstte düşman: adı, sahadaki toplam canı ve sağda Kut\'u. Bu can '
          'bitince savaşı kazanırsın.',
      'At the top is the enemy: its name, its total health on the field, and its Kut on the right. '
          'When that health runs out, you win.',
    ),
    anchor: TutAnchor.opponentBar,
  ),
  TutStep(
    tx(
      'Burası savaş alanı. Sol altta bizimkiler, sağ üstte itbaraklar. Her birinin '
          'başında can çubuğu var; canı biten düşer.',
      'This is the battlefield. Ours are at the bottom left, the itbaraks at the top right. Each has '
          'a health bar over its head; whoever runs out of health falls.',
    ),
    anchor: TutAnchor.arena,
  ),
  TutStep(
    tx(
      'Her canlının bir özü var: od, sub, ağaç, temür, toprak, yel. Su ateşi '
          'söndürür, ateş demiri eritir. Kimi kime sürdüğüne bak.',
      'Every living thing has an essence: fire, water, wood, iron, soil, wind. Water quenches '
          'fire, fire melts iron. Watch whom you send against whom.',
    ),
  ),
  TutStep(
    tx(
      'Kurt dişler, dağ iyesi göğsünü siper eder. Herkes kendi işini yaparsa '
          'kimse yorulmaz.',
      'The wolf bites, the mountain spirit shields with its chest. If everyone does their own work, '
          'nobody tires.',
    ),
  ),
  TutStep(
    tx('Önce kurdu seç: üstüne dokun.', 'First pick the wolf: tap it.'),
    unitId: 'a0',
    wait: TutSelect('a0'),
  ),
  TutStep(
    tx(
      'Seçtiğin kahraman burada görünür: adı, özü, canı ve gücü.',
      'The hero you pick shows here: its name, essence, health and strength.',
    ),
    anchor: TutAnchor.selectedCard,
  ),
  TutStep(
    tx(
      'Bu yuvarlak senin Kut\'un. Her sıra bir Kut gelir, düşman düşürünce '
          'iki. Töz\'ler ve evrim Kut harcar.',
      'This circle is your Kut. You gain one Kut each turn, two when you fell '
          'an enemy. Töz and evolution spend Kut.',
    ),
    anchor: TutAnchor.kut,
  ),
  TutStep(
    tx(
      'Töz, kahramanın kendine has gücüdür ve saldırı hakkını yemez. Kurdun '
          'ilk Töz\'ü Uluma; üstünde Kut bedeli yazar. Dokun.',
      'Töz is a hero\'s own power and does not use up its attack. The wolf\'s '
          'first Töz is Howl; its Kut cost is written on it. Tap it.',
    ),
    anchor: TutAnchor.toz1,
    wait: TutAction(_isUluma),
    skipIf: _wolfGone,
  ),
  TutStep(_ulumaLine, unitId: 'a0', skipIf: _wolfGone),
  TutStep(
    tx(
      'Şimdi şu itbaraka dokun; hedefin o olur.',
      'Now tap that itbarak; it becomes your target.',
    ),
    unitId: 'b0',
    wait: TutTarget(),
    skipIf: _wolfGone,
  ),
  TutStep(
    tx(
      'Alttaki şerit kimi vuracağını, tahmini hasarı ve öz üstünlüğünü '
          'gösterir. Kurt od, itbarak temür: ateş demiri eritir. SALDIR\'a dokun.',
      'The strip below shows whom you will hit, the expected damage and essence advantage. '
          'The wolf is fire, the itbarak is iron: fire melts iron. Tap ATTACK.',
    ),
    anchor: TutAnchor.targetStrip,
    wait: TutAction(_wolfAttacks),
    skipIf: _wolfGone,
  ),
  TutStep(
    tx(
      'Her kahraman sırasında bir kez saldırır. Şimdi dağ iyesini seç.',
      'Each hero attacks once per turn. Now pick the mountain spirit.',
    ),
    unitId: 'a1',
    wait: TutSelect('a1'),
    skipIf: _iyeGone,
  ),
  TutStep(
    tx('Öbür itbaraka dokun.', 'Tap the other itbarak.'),
    unitId: 'b1',
    wait: TutTarget(),
    skipIf: _iyeGone,
  ),
  TutStep(
    tx(
      'Dağ iyesi toprak, itbarak temür: üstünlük yok ama ağır vurur. SALDIR.',
      'The mountain spirit is soil, the itbarak is iron: no advantage, but it hits hard. ATTACK.',
    ),
    anchor: TutAnchor.targetStrip,
    wait: TutAction(_iyeAttacks),
    skipIf: _iyeGone,
  ),
  TutStep(
    tx(
      'Bu sıra yapacağın kalmadı. SIRAYI BİTİR\'e dokun; sıra itbaraklara '
          'geçer, onlar da vurur.',
      'There is nothing left to do this turn. Tap END TURN; the turn passes to the itbaraks '
          'and they strike too.',
    ),
    anchor: TutAnchor.endTurn,
    wait: TutAction(_isPass),
  ),
  TutStep(
    tx('Sıra yine bizde. Kurdu seç.', 'Our turn again. Pick the wolf.'),
    unitId: 'a0',
    wait: TutSelect('a0'),
    skipIf: _noRound2Wolf,
  ),
  TutStep(
    tx(
      'Evrim: kahraman savaşta bir üst kademesine büyür, canı ve gücü artar. '
          'Üç Kut ister. Kurdu Bozkurt\'a büyüt.',
      'Evolution: in battle a hero grows into its next tier, and its health and strength rise. '
          'It costs three Kut. Grow the wolf into the Grey Wolf.',
    ),
    anchor: TutAnchor.evolve,
    wait: TutAction(_isEvolve),
    skipIf: _noEvolve,
  ),
  TutStep(
    tx(
      'Töz\'ler kahramanın sahip olduğun kademesiyle açılır, sahada kaçıncı '
          'kademede olduğuyla değil. Yaşlı kurdun üç kademesi de bizde, ikinci '
          'Töz\'ü Börü Yüreği açık. Dokun.',
      'Töz unlock with the tiers of the hero you own, not the tier it is at '
          'on the field. We own all three tiers of the old wolf, so its second '
          'Töz, Wolf Heart, is open. Tap it.',
    ),
    anchor: TutAnchor.toz2,
    wait: TutAction(_isBoruYuregi),
    skipIf: _noToz2,
  ),
  TutStep(
    tx(
      'Takas: sahadaki kahramanı yedektekiyle değiştirir. Yedekler sahanın '
          'altında durur. Bu gece yedeğimiz yok.',
      'Swap: trades a hero on the field for one on the bench. The bench waits below '
          'the field. Tonight we have no reserves.',
    ),
    anchor: TutAnchor.swap,
  ),
  TutStep(
    tx(
      'Çek: yorgun kahramanı dinlenmeye yollar. Birkaç sıra sonra biraz '
          'iyileşip geri gelir; o arada yeri boş kalır.',
      'Withdraw: sends a tired hero to rest. After a few turns it comes back a little '
          'healed; meanwhile its place stays empty.',
    ),
    anchor: TutAnchor.withdraw,
  ),
  TutStep(
    tx(
      'Günlük: savaşta olan her şey burada yazar. İşaretlerin anlamı da '
          'orada.',
      'Log: everything that happens in battle is written here. The meaning of the signs is '
          'there too.',
    ),
    anchor: TutAnchor.log,
  ),
  TutStep(
    tx(
      'Bununla savaşı kartlar hâlinde görürsün; canlar ve işaretler daha açık '
          'okunur. Bir daha dokununca arenaya dönersin.',
      'With this you see the battle as cards; health and signs are easier '
          'to read. Tap again to return to the arena.',
    ),
    anchor: TutAnchor.viewToggle,
  ),
  TutStep(
    tx(
      'Bayrak savaştan çekilmektir. Çekilen yenilmiş sayılır; bu gece '
          'çekilmek yok.',
      'The flag is retreat. Whoever retreats is counted as defeated; tonight '
          'there is no retreat.',
    ),
    anchor: TutAnchor.retreat,
  ),
  TutStep(
    tx(
      'Ne yapacağını unutursan en alttaki yazıya bak; sıradaki adımı söyler.',
      'If you forget what to do, look at the text at the very bottom; it tells you the next step.',
    ),
    anchor: TutAnchor.hint,
  ),
  TutStep(
    tx('Gerisi sende: sürüyü dağıt.', 'The rest is yours: scatter the pack.'),
  ),
];

bool _isUluma(BattleAction a) =>
    a is UseToz && a.unitId == 'a0' && a.index == 1;

bool _wolfAttacks(BattleAction a) => a is Attack && a.attackerId == 'a0';

bool _iyeAttacks(BattleAction a) => a is Attack && a.attackerId == 'a1';

bool _isPass(BattleAction a) => a is Pass;

bool _isEvolve(BattleAction a) => a is Evolve && a.unitId == 'a0';

bool _isBoruYuregi(BattleAction a) =>
    a is UseToz && a.unitId == 'a0' && a.index == 2;

bool _noToz2(BattleState s) =>
    _wolfGone(s) || s.sideOf(Side.a).kut < Roster.bozkurt.toz2!.kutCost;

BattleCoach get _babaCoach => BattleCoach(
  name: tx('Baba', 'Father'),
  portrait: 'assets/story/portrait_baba_2.webp',
  faceCenter: Offset(0.555, 0.145),
  faceSize: 0.38,
  tutorial: _p1Tutorial,
  statusLines: {
    StatusKind.attackBuff: _ulumaLine,
    StatusKind.poison: tx(
      'Düşmanın başına da bak. Yeşil olan zehirdir, her soluğunda biraz '
          'daha eritir. Sabret, zehir senin yerine vurur.',
      'Look above the enemy\'s head too. The green one is poison; with every breath it melts it a little '
          'more. Be patient, the poison strikes for you.',
    ),
  },
);

/// Koç sözleri ve öğretici (yalnız istemcide).
Map<String, BattleCoach> get _coaches => {
  'p1_yilki': _babaCoach,
  'p2_sahmeran': _babaP2Coach,
  'y_bayanay': _delikanliCoach(
    [
      tx(
        'Dağ iyesi yerinden sökülmesin. Sekiz tur dayanırsa Bayanay\'ın '
            'okları tükenir; düşerse sınır da düşer.',
        'Mountain Spirit must hold its ground. If it stands for eight rounds, '
            'Bayanay will run out of arrows; if it falls, so does the border.',
      ),
    ],
    ruleLines: {
      (BattleRule.defenseAura, Side.a): tx(
        'Cebimdeki taş ağırlaştı. Dağ iyesi sahada durdukça oklar hepimizi daha az yaralar.',
        'The stone in my pocket grew heavy. While Mountain Spirit is on the field, the arrows wound us all less.',
      ),
    },
  ),
  'y_tulpar': _delikanliCoach(
    [
      tx(
        'Bu bizim Tulpar\'ımız. Yalnız yavaşlatın; gücü yarıya inince durur.',
        'This is our own Tulpar. Just slow him down; once half his strength is '
            'gone, he will stop.',
      ),
    ],
    ruleLines: {
      (BattleRule.evade, Side.b): tx(
        'Değdi sanmıştım, boşa gitti. Yanında göremediğimiz bir şey var.',
        'I thought we had touched him, but it hit nothing. There is something beside him we cannot see.',
      ),
    },
  ),
  'y_talay': _delikanliCoach(
    [
      tx(
        'Denizi yenemeyiz, ama yorabiliriz. Hanın gücü yarıya inerse dalga '
            'çekilir.',
        'We cannot defeat the sea, but we can wear it down. Once half the '
            'khan\'s strength is gone, the wave will draw back.',
      ),
    ],
    ruleLines: {
      (BattleRule.guardLowest, Side.a): tx(
        'Kambar en yaralımızı arkasına aldı. Rakibin sırasında o daha az hasar alacak.',
        'Kambar has put our most wounded behind him. That one will take less damage on the rival\'s turn.',
      ),
    },
  ),
  'y_bey': _delikanliCoach(
    [
      tx(
        'Hepsi Hüma\'nın peşinde. O düşerse gölge beşiğe varmaz; önce onu '
            'koruyun.',
        'They are all after Hüma. If it falls, the shadow will never reach the '
            'cradle; protect it first.',
      ),
    ],
    ruleLines: {
      (BattleRule.critAura, Side.a): tx(
        'Hüma\'nın gölgesi en sert vuranımızın üstüne düştü. Bu sıra onun vuruşu daha ağır inebilir.',
        'Hüma\'s shadow fell on our hardest hitter. This turn, that blow may land heavier.',
      ),
    },
  ),
  'y_yutpa': _delikanliCoach(
    [
      tx(
        'Acele etmeyin. Yutpa yorulunca yuttuğu suyu tutamaz; o zamana dek Abra dayansın.',
        'No need to hurry. When Yutpa tires, it cannot hold the water it swallowed; until then, let Abra hold.',
      ),
    ],
    ruleLines: {
      (BattleRule.regenLost, Side.a): tx(
        'Yarası kapanıyor. Derin su, Abra\'nın yitirdiği canın bir kısmını her sıra geri veriyor.',
        'The wound is closing. Every turn, the deep water gives back part of the health Abra lost.',
      ),
    },
  ),
  'y_merkut': _delikanliCoach(
    [
      tx(
        'Merküt yalnız Semruk\'u istiyor. Dayanabildiğimiz kadar dayanalım.',
        'Merküt wants only Semruk. Let\'s hold out as long as we can.',
      ),
    ],
    ruleLines: {
      (BattleRule.emberLeft, Side.a): tx(
        'Yavrular sustu... Durun. Külün içinde bir köz var. Sıramız gelince kalkacak.',
        'The chicks have gone quiet... Wait. There is an ember in the ash. It will rise when our turn comes.',
      ),
      (BattleRule.reborn, Side.a): tx(
        'Küllerinden doğdu! Ama o köz bir kez yanar. Bir daha düşerse kalkamaz, onu koruyun.',
        'Semruk rose from the ashes! But that ember burns only once. If Semruk falls again, it cannot rise. Protect it.',
      ),
    },
  ),
  'y_oguz': _delikanliCoach(
    [
      tx(
        'Hepsi Tepegöz\'ün üstüne geliyor. O düşerse oğlana varırlar; onu ayakta tutun.',
        'They are all coming for Tepegöz. If he falls, they will reach the boy; keep him standing.',
      ),
    ],
    ruleLines: {
      (BattleRule.firstHit, Side.a): tx(
        'Yüzük ilk darbeyi tuttu. Sıra dönene dek bir daha tutmaz; ötekileri biz karşılayalım.',
        'The ring stopped the first blow. It will not hold again until the turn comes round; let us meet the others.',
      ),
    },
  ),
  // Delikanlı orada değil: sözler Şahmeran'ın.
  'y_iz': BattleCoach(
    name: tx('Şahmeran', 'Shahmaran'),
    portrait: 'assets/ui/heroes/hero_sahmeran_3.webp',
    portraitAspect: 1200 / 905,
    faceCenter: const Offset(0.5, 0.165),
    faceSize: 0.32,
    opening: [
      tx(
        'Taşın yarısı hâlâ kara. O düşerse avcı bana varır; ayakta kalsın. '
            'Avcının gücü yarıya inerse yayını indirir.',
        'Half the stone is still black. If it falls, the hunter reaches me; '
            'keep it standing. Once half her strength is gone, the hunter '
            'will lower her bow.',
      ),
    ],
    ruleLines: {
      (BattleRule.healLowest, Side.a): tx(
        'Otlar en ağır yaralıyı söyledi. Her sıramızın başında onun yarası biraz kapanır.',
        'The herbs have named the most wounded. At the start of each of our turns, that wound will close a little.',
      ),
    },
  ),
  'y_kardes': _delikanliCoach(
    [
      tx(
        'Önce bir dostunla vur. Ardından aynı düşmana Itbarak\'la vur.',
        'Strike first with an ally. Then strike the same enemy with Itbarak.',
      ),
    ],
    ruleLines: {
      (BattleRule.packHunt, Side.a): tx(
        'İşte sürü bu. Dostunun vurduğu ava Itbarak daha sert vuruyor.',
        'That is what a pack is. Itbarak strikes harder at prey an ally has already struck.',
      ),
    },
  ),
  'y_yanki': _delikanliCoach(
    [
      tx(
        'Biri yalnızca yankı. Asıl Küçük Arçura\'yı durdurursak o da dağılır.',
        'One of them is only an echo. Stop the real Little Archura and it will '
            'fade as well.',
      ),
    ],
    ruleLines: {
      (BattleRule.barkSkin, Side.b): tx(
        'Ot boyuna indi. Artık vurmak daha zor, ama o da eskisi kadar sert vuramıyor.',
        'It shrank to the height of the grass. It is harder to hurt now, but it can no longer strike as hard.',
      ),
    },
  ),
  // Bölümün kahramanı kendi pasifini ya da Töz'ünü kendisi anlatır.
  'y_pay': _heroCoach(
    'bayanay',
    tx('Bayanay', 'Bayanay'),
    [
      tx(
        'Üçü önümde, biri arkada bekliyor. İkisi düşerse kalanı kaçar.',
        'Three in front of me, one waiting behind. If two fall, the rest will run.',
      ),
    ],
    ruleLines: {
      (BattleRule.killReward, Side.a): tx(
        'Orman payını geri verdi. Düşürdüğüm her av bana Kut bırakır.',
        'The forest has given back my share. Every kill leaves me Kut.',
      ),
    },
  ),
  'y_cig': _heroCoach('dagHani', tx('Dağ iyesi', 'Mountain Spirit'), [
    tx(
      'Bu dağın sahibi var. Yelbeğen\'in gücünün yarısını kırarsam geri döner.',
      'This mountain has an owner. If I break half of Yelbegen\'s strength, it will turn back.',
    ),
    tx(
      'Kar kimseyi seçmez. Çığ\'ı salınca karşımda kim varsa hepsinin üstüne iner.',
      'Snow does not choose. When I loose the Avalanche, it comes down on everyone in front of me.',
    ),
  ]),
  'y_ev': _heroCoach('arcura', tx('Arçura', 'Archura'), [
    tx(
      'Kapıya varmasınlar. İkisi de düşünce iş biter.',
      'Keep them from the door. Once both are down, it is over.',
    ),
    tx(
      'Yol Şaşırtma\'yı yanında dostu olan düşmana yap: yolunu şaşırınca ilk vuruşunu kendi dostuna indirir.',
      'Lead Astray works on an enemy with a friend beside it: once it loses its way, its first blow lands on its own friend.',
    ),
  ]),
  'y_davul': _heroCoach(
    'merkut',
    tx('Merküt', 'Merküt'),
    [
      tx(
        'Dokuzuncu vuruşa dek tepeyi tutun. Ben düşersem davul da susar.',
        'Hold the hill until the ninth beat. If I fall, the drum falls silent too.',
      ),
    ],
    ruleLines: {
      (BattleRule.attackAura, Side.a): tx(
        'Ben üstünüzdeyken eliniz ağırlaşır. Sahada durduğum sürece dostlarım daha sert vurur.',
        'While I am above you, your hands grow heavy. As long as I am on the field, my friends strike harder.',
      ),
    },
  ),
  'y_lokma': _heroCoach('semruk', tx('Semruk', 'Semruk'), [
    tx(
      'Yavrulara varmasın. Gücünün dörtte biri kalınca kaçar. Benim közüm bir kez yanar, iki kere düşürmeyin beni.',
      'Keep it from the chicks. When only a quarter of its strength is left, it will flee. My ember burns only once; do not let me fall twice.',
    ),
    tx(
      'Alev Kanat bir kere vurur, ateşi iki sıra daha yakar. Bırak, içinde yansın.',
      'Flame Wing strikes once, and its fire burns for two more turns. Let it burn inside.',
    ),
  ]),
  'y_orgu': _heroCoach('tulpar', tx('Tulpar', 'Tulpar'), [
    tx(
      'Onlara kıymayın. Gücü yarıya inenin örgüsü çözülür, savaşı bırakır.',
      'Do not kill them. When half its strength is gone, a horse\'s braids come loose and it leaves the fight.',
    ),
    tx(
      'Karanlıkta Kanat\'la bir sıra kaybolurum, kimse beni vuramaz. İndiğimde ilk vuruşum daha serttir.',
      'With Wings in the Dark I vanish for a turn and no one can strike me. When I land, my first blow is harder.',
    ),
  ]),
  'y_kemend': _heroCoach('kambar', tx('Kambar', 'Kambar'), [
    tx(
      'Ben ayakta kaldıkça tay güvende. Gücünün dörtte biri kalınca geri çekilir.',
      'While I stand, the colt is safe. When only a quarter of its strength is left, it will back away.',
    ),
    tx(
      'Kuruk kime inerse gözü benden ayrılmaz: sırası gelince yalnız bana vurur.',
      'Whoever the Kuruk Lasso catches cannot look away from me: on its turn it can strike only me.',
    ),
  ]),
  'y_kisrak': _heroCoach(
    'talayHan',
    tx('Talay Han', 'Talay Khan'),
    [
      tx(
        'Ona kıymayın, yalnız yorun. Ben düşersem dalgayı tutan kalmaz.',
        'Do not kill her, only tire her. If I fall, there is no one to hold the wave.',
      ),
    ],
    ruleLines: {
      (BattleRule.critDampen, Side.a): tx(
        'En büyük dalga bile yanımda alçalır. Ben sahadayken kritik vuruşlar dostlarımı daha az yaralar.',
        'Even the greatest wave sinks beside me. While I am on the field, critical hits wound my friends less.',
      ),
    },
  ),
  'y_igne': _heroCoach(
    'alKarisi',
    tx('Al Karısı', 'Al Karısı'),
    [
      tx(
        'Gücünün dörtte biri kalınca gider. Ben düşersem başlarını kapatan kalmaz.',
        'When only a quarter of its strength is left, it will go. If I fall, no one is left to close its wounds.',
      ),
    ],
    ruleLines: {
      (BattleRule.healCut, Side.a): tx(
        'Bitme, küçük baş. Ben sahadayken karşımdakiler eskisi kadar iyileşemez.',
        'Do not grow, little head. While I am on the field, those before me cannot heal as they used to.',
      ),
    },
  ),
  'y_kirk': _heroCoach('huma', tx('Hüma', 'Hüma'), [
    tx(
      'Kartalların suçu yok, kimse onları geri çağırmadı. İkisini de yorun. Ben düşersem av biter.',
      'The eagles are not to blame; no one called them back. Tire them both. If I fall, their hunt is over.',
    ),
    tx(
      'Kırk Gün\'ü açınca bana vuranın eli zayıflar. Bırakın bana gelsinler.',
      'Once I call down Forty Days, whoever strikes me grows weaker. Let them come to me.',
    ),
  ]),
  'y_dolunay': _heroCoach(
    'yalcuk',
    tx('Yalçuk', 'Yalchuk'),
    [
      tx(
        'Dördüncü turda dolarım. Beni o vakte dek ayakta tutun.',
        'On the fourth round I will be full. Keep me standing until then.',
      ),
    ],
    ruleLines: {
      (BattleRule.fullMoon, Side.a): tx(
        'Doldum. Dolunay turunda ışığım üstünüzdedir: hepimiz daha az yara alırız.',
        'I am full. On the full-moon round my light is over you: we all take less harm.',
      ),
    },
  ),
  'y_bogaz': _heroCoach(
    'yutpa',
    tx('Yutpa', 'Yutpa'),
    [
      tx(
        'Kaçmayan yemek! Son vuruşları bana bırak. Ben düşersem bu ışık boğazımda kalır.',
        'Food that does not run! Leave the last blows to me. If I fall, this light stays in my throat.',
      ),
    ],
    ruleLines: {
      (BattleRule.killStack, Side.a): tx(
        'Bir tane daha! Düşürdüğüm her düşmanda daha sert vururum.',
        'One more! With every enemy I bring down, I strike harder.',
      ),
    },
  ),
  'y_zincir': _heroCoach('itbarak', tx('Itbarak', 'Itbarak'), [
    tx(
      'Ötekiler emir kulu. Kardeşim yıkılınca hepsi durur.',
      'The others only follow orders. Once my brother is down, they will all stop.',
    ),
    tx(
      'Diş Geçirme\'yle ısırdığımı bırakmam: iki sıra yerinden kıpırdayamaz.',
      'With Sink the Teeth I do not let go of what I bite: it cannot move for two turns.',
    ),
  ]),
  'y_harac': _heroCoach('tepegoz', tx('Tepegöz', 'Tepegöz'), [
    tx(
      'Boyu yalan, kabuğu yalan. Boyası akana dek vurun.',
      'Its height is a lie, its bark is a lie. Strike until the paint runs.',
    ),
    tx(
      'Haraç alınca Kut\'unun ikisi bana geçer. Verecek Kut\'u yoksa canıyla öder.',
      'When I take Tribute, two of its Kut pass to me. If it has no Kut to give, it pays with its flesh.',
    ),
  ]),
  'y_bas': _heroCoach(
    'yelbegen',
    tx('Yelbeğen', 'Yelbegen'),
    [
      tx(
        'Önce bizim başlarımızı kessin. Hepsi düşerse yol kapanır.',
        'Let it cut our heads first. If they all fall, the road is closed.',
      ),
    ],
    ruleLines: {
      (BattleRule.headLost, Side.a): tx(
        'Bir baş gitti! Kaybettiğim her başta yanımdakiler savaşın sonuna dek daha sert vurur.',
        'One head gone! With every head I lose, those beside me strike harder until the battle ends.',
      ),
    },
  ),
  'y_kaf': _heroCoach(
    'bozkurt',
    tx('Kurt', 'The Wolf'),
    [
      tx(
        'Kuş önlerini kesiyor. Arkaları bana kaldı. Ben düşersem yuva düşer.',
        'The bird holds their front. Their rear is mine. If I fall, the nest falls.',
      ),
    ],
    ruleLines: {
      (BattleRule.bloodFang, Side.a): tx(
        'Kan durdurmuyor, sürüyor. Birini düşürünce hemen bir daha vururum.',
        'The blood does not stop me, it drives me. When I bring one down, I strike again at once.',
      ),
    },
  ),
  'y_isik': _heroCoach('merkut', tx('Merküt', 'Merküt'), [
    tx(
      'Işığı fener sanıyorlar. Yıkmak yok, bırakana dek yorun.',
      'They think the light is a lantern. No need to destroy them; tire them until they let go.',
    ),
    tx(
      'Kut Taşıyan\'ı Töz\'ünü harcamış bir dostuma veririm: bütün bekleme süreleri silinir, hemen yeniden kullanır.',
      'I give Kut Bearer to a friend who has spent its Töz: every cooldown is wiped away and it can act again at once.',
    ),
  ]),
  'y_ilksu': _heroCoach('sahmeran', tx('Şahmeran', 'Shahmaran'), [
    tx(
      'Kartallar yılan için eğitilmiş, bana inecekler. Ben düşersem ikinci suyu yapacak kimse kalmaz.',
      'The eagles are trained for snakes; they will come for me. If I fall, no one is left to make the second water.',
    ),
    tx(
      'İlk Su\'yu içen üç sıra boyunca her sıra canından yitirir. Ver ve bekle.',
      'Whoever drinks the First Broth loses some of its life every turn for three turns. Give it, and wait.',
    ),
  ]),
  'y_yarim': _heroCoach('bayanay', tx('Bayanay', 'Bayanay'), [
    tx(
      'Öldürmek yok. Demir çıkınca kendine gelir.',
      'No killing. Once the iron is out, it will come to itself.',
    ),
    tx(
      'Av İzi\'ni koyduğum yere iki sıra boyunca kim vurursa daha derine işler. Önce iz, sonra vuruş.',
      'Where I set the Hunter\'s Mark, every blow lands deeper for two turns. The mark first, then the strike.',
    ),
  ]),
  'y_hilal': _heroCoach('yalcuk', tx('Yalçuk', 'Yalchuk'), [
    tx(
      'Kabuğu kalın, vuruşlarınız kayar. Dörtte biri kalınca yarılır.',
      'Its shell is thick and your blows will slide off. When only a quarter is left, it will split.',
    ),
    tx(
      'Hilal Boynuz\'la kabuğunu inceltirim: iki sıra boyunca hepinizin vuruşu daha derine girer.',
      'With Crescent Horn I thin its shell: for two turns every blow of yours goes deeper.',
    ),
  ]),
  'y_gomlek': _heroCoach('abra', tx('Abra', 'Abra'), [
    tx(
      'Benim derim, benim gücüm. İçindeki denizi boşaltın, yeter.',
      'My skin, my strength. Empty the sea out of it, that is enough.',
    ),
    tx(
      'Girdap\'a tutulan sırası gelince vuramaz. En ağır vuruşunun önüne koy.',
      'Whoever is caught in the Whirlpool cannot strike on its turn. Use it just before its heaviest blow.',
    ),
  ]),
  'y_med': _heroCoach('talayHan', tx('Talay Han', 'Talay Khan'), [
    tx(
      'Kambar yaralı. Onu ayakta tutacağım, siz de beni. Ben düşersem deniz geri gelmez.',
      'Kambar is wounded. I will keep him standing, and you keep me. If I fall, the sea does not return.',
    ),
    tx(
      'Gelgit\'le kendi canımdan veririm; verdiğim, dostuma daha çok olarak varır.',
      'With Tide I give of my own life; what I give reaches my friend as more.',
    ),
  ]),
  'y_muska': _heroCoach('yutpa', tx('Yutpa', 'Yutpa'), [
    tx(
      'Muskalar her iki turda bir parlar: hem sert vurur hem az yaralanır. Benim için sofra kurulmuş gibi.',
      'The charms flare every other round: it strikes harder and is hurt less. As if someone had laid the table for me.',
    ),
    tx(
      'Bir Lokma\'yla üstünde ne güç varsa yerim. Muskalar parlayınca bana bırak.',
      'With One Bite I eat whatever power it wears. When the charms flare, leave it to me.',
    ),
  ]),
  'y_ciger': _heroCoach('alKarisi', tx('Al Karısı', 'Al Karısı'), [
    tx(
      'O benden eski, benden aç. Ben düşersem ciğer suya değer.',
      'She is older than I am, and hungrier. If I fall, the liver touches the water.',
    ),
    tx(
      'Ciğer Çalma\'yla onun canından alırım, aldığım bana kalır. Yaralanınca kullan.',
      'With Liver Theft I take from her life, and what I take is mine. Use it when I am wounded.',
    ),
  ]),
  'y_nobet': _heroCoach('yelbegen', tx('Obur baş', 'The Greedy Head'), [
    tx(
      'Kuzular sayılı! Hepimiz düşersek sabah ne derim?',
      'The lambs are counted! If we all fall, what do I say in the morning?',
    ),
    tx(
      'Yedi Ağız açıkken bize vuran ısırılır. Bırak insinler.',
      'While the Seven Maws are open, whoever strikes us gets bitten. Let them come down.',
    ),
  ]),
  'y_uluma': _heroCoach('bozkurt', tx('Kurt', 'The Wolf'), [
    tx(
      'Odun kanamaz, ama yorulur. Ben düşersem çukur kapanır.',
      'Wood does not bleed, but it tires. If I fall, the pit closes.',
    ),
    tx(
      'Uluma\'yla yaralarım kapanır, yanımdakiler iki sıra daha sert vurur.',
      'When I use Howl my wounds close, and those beside me strike harder for two turns.',
    ),
  ]),
  'y_cati': _heroCoach('dagHani', tx('Dağ Hanı', 'Dağ Hanı'), [
    tx(
      'Altımda kırk kişi var. Ben çökersem çatı çöker.',
      'There are forty people beneath me. If I give way, the roof comes down.',
    ),
    tx(
      'Dağın Sığınağı\'nı açınca iki sıra boyunca hepiniz daha az yara alırsınız, benim yaram da kapanır. Ağır taş kalkarken aç.',
      'When I raise Mountain\'s Shelter, you all take less harm for two turns and my own wounds close. Raise it as the heavy stone goes up.',
    ),
  ]),
  'y_agiz': _heroCoach('tepegoz', tx('Tepegöz', 'Tepegöz'), [
    tx(
      'Arkamda anam var, oğlan var. Ben düşersem ağız açılır.',
      'My mother is behind me, and the boy. If I fall, the mouth is open.',
    ),
    tx(
      'Mağara Ağzı\'na oturunca size gelen her vuruşun yarısını ben alırım, derim de kalınlaşır.',
      'When I sit in the Cave Mouth I take half of every blow meant for you, and my hide grows thicker.',
    ),
  ]),
  'y_kurultay': _heroCoach('huma', tx('Hüma', 'Hüma'), [
    tx(
      'İkisi de keçeyi ister, ikisi de kovayı. İkisi de yere oturana dek bırakmayın.',
      'Both want the felt and both want the bucket. Don\'t let up until both are sitting on the ground.',
    ),
    tx(
      'Başa Konan Gölge\'yi en sert vuran dostuna ver: sonraki iki vuruşu kesin kritik olur.',
      'Give Shadow on the Head to the friend who strikes hardest: its next two blows are certain criticals.',
    ),
  ]),
  'y_dalis': _heroCoach('merkut', tx('Merküt', 'Merküt'), [
    tx(
      'Pulları kalın, vuruşlarınız kayar. Işık yere varmadan yarın onu.',
      'Its scales are thick and your blows will slide off. Split it before the light reaches the ground.',
    ),
    tx(
      'Gökten Dalış pul tanımaz. En kalın savunmayı bile yok sayarım.',
      'Sky Dive knows no scales. I pass through even the thickest defense as if it were not there.',
    ),
  ]),
  'y_ikincisu': _heroCoach('sahmeran', tx('Şahmeran', 'Shahmaran'), [
    tx(
      'Pehlivan kötü değil, korkmuş. Yorulana dek dayanın. Ben düşersem kâse dökülür.',
      'The champion is not evil, only frightened. Hold until he tires. If I fall, the bowl spills.',
    ),
    tx(
      'İkinci Su\'yu canı en az olana ver. Yarasını kapatır, iki sıra da korur.',
      'Give the Second Broth to whoever is worst hurt. It closes the wound and shields them for two turns.',
    ),
  ]),
  'y_sonok': _heroCoach('bayanay', tx('Bayanay', 'Bayanay'), [
    tx(
      'Kolay olmasın istedi. Olmayacak.',
      'It asked me not to make it easy. I won\'t.',
    ),
    tx(
      'Son Ok\'u en sona sakla: canı üçte birin altına inene üç kat vurur, acıtmadan bitirir.',
      'Save the Last Arrow for the end: against one with less than a third of its life left it strikes threefold, and ends it without pain.',
    ),
  ]),
  'y_binici': _heroCoach('tulpar', tx('Tulpar', 'Tulpar'), [
    tx(
      'Kız sırtımda. Ben düşersem o da düşer.',
      'The girl is on my back. If I fall, so does she.',
    ),
    tx(
      'Binicisini Kurtarır\'ı kime verirsem iki sıra boyunca ölmez; en ağır vuruşta bile ayakta kalır.',
      'Whoever I give Saves Its Rider to cannot die for two turns; even the heaviest blow leaves them standing.',
    ),
  ]),
  'y_dip': _heroCoach('abra', tx('Abra', 'Abra'), [
    tx(
      'Öndekiler oyalıyor. Oğlan arkadakilerde.',
      'The ones in front are stalling. The ones behind have the boy.',
    ),
    tx(
      'Dip Akıntısı kenarda dinleneni yakalar, öne sürükler. Kaçacak kıyı bırakmam.',
      'Undertow catches whoever is resting at the back and drags it to the front. I leave no shore to flee to.',
    ),
  ]),
  'y_tasima': _heroCoach('semruk', tx('Semruk', 'Semruk'), [
    tx(
      'Buradan yalnız bir yol çıkar, o da benim. Beni iki kere düşürmeyin.',
      'There is only one way out of here, and it is me. Don\'t let me fall twice.',
    ),
    tx(
      'Yeraltından Taşıma\'yla yaralı dostumu kanadıma alırım: bir sıra kimse ona dokunamaz, yarası da kapanır.',
      'With Out of the Underworld I take a wounded friend under my wing: for one turn no one can touch them, and their wounds close.',
    ),
  ]),
  'y_kirbac': _heroCoach('talayHan', tx('Talay Han', 'Talay Khan'), [
    tx(
      'Çocuk arkamda. Ben düşersem açıkta kalır.',
      'The boy is behind me. If I fall, he lies in the open.',
    ),
    tx(
      'Kabaran Deniz\'i açınca iki sıra boyunca size vuran, vurduğunun beşte birini kendi sırtında bulur.',
      'When I raise the Swelling Sea, for two turns whoever strikes you finds a fifth of the blow on their own back.',
    ),
  ]),
  'y_tutulma': _heroCoach('yutpa', tx('Yutpa', 'Yutpa'), [
    tx('Ağzım dolu. Çabuk olun!', 'My mouth ith full. Hurry!'),
    tx(
      'Gün Tutulması\'nda rakiplerin hepsi bir sıra boyunca karanlıkta kalır; her üç vuruştan biri boşa gider.',
      'In an Eclipse every enemy is in the dark for a turn; one blow in three hits nothing.',
    ),
  ]),
  'y_ayisigi': _heroCoach('yalcuk', tx('Yalçuk', 'Yalchuk'), [
    tx(
      'Dostların yaralı. Hepsi sabahı görecek.',
      'Your friends are wounded. They will all see the morning.',
    ),
    tx(
      'Ay Işığı herkesin üstüne birden düşer: üç sıra boyunca yaraları azar azar kapanır. Erken aç.',
      'Moonlight falls on everyone at once: for three turns their wounds close little by little. Open it early.',
    ),
  ]),
  'y_binis': _heroCoach('alKarisi', tx('Al Karısı', 'Al Karısı'), [
    tx(
      'Üçü uyanık. Uyutmayacağım, yoracağım.',
      'Three are awake. I won\'t put them to sleep. I\'ll tire them out.',
    ),
    tx(
      'Gece Binişi\'nde sırtına bindiğimin yetenekleri iki sıra gecikir, vuruşu da iki sıra hafifler. En sert vurana bineyim.',
      'With Night Ride, whoever I ride has its skills set back two turns and strikes more weakly for two. Let me ride the one that hits hardest.',
    ),
  ]),
  'y_baslik': _heroCoach('yelbegen', tx('Yelbeğen', 'Yelbegen'), [
    tx(
      'En sevdiğimiz başı kesti. Çok ayıp.',
      'He cut off our favorite head. Very rude.',
    ),
    tx(
      'Yeniden Biten Baş hem yaramızı kapatır hem hepinize iki sıra güç verir. Yaralanınca kullan.',
      'Regrown Head closes our wound and gives all of you strength for two turns. Use it when we are hurt.',
    ),
  ]),
  'y_yilki': _heroCoach('kambar', tx('Kambar', 'Kambar'), [
    tx(
      'Zincir üç gölge oldu. Dağılmasınlar, hepsine birden basın.',
      'The chain has become three shades. Hit them all at once.',
    ),
    tx(
      'Yılkı Akını\'yla sürü hepsinin üstünden geçer; ezilenler bir sıra zayıf vurur.',
      'In a Stampede of the Herd the horses run over every one of them; those trampled strike weakly for a turn.',
    ),
  ]),
  'y_gidik': _heroCoach('arcura', tx('Arçura', 'Archura'), [
    tx(
      'Kökü çok, öfkesi eski. Gülene kadar uğraşacağız.',
      'It has many roots and an old anger. We keep at it until it laughs.',
    ),
    tx(
      'Gıdıklama üç kez üst üste değer. Üç küçük vuruş, kocaman bir ağacı oturtur.',
      'Tickle lands three times in a row. Three small touches can sit a great tree down.',
    ),
  ]),
  'y_suru': _heroCoach('itbarak', tx('Itbarak', 'Itbarak'), [
    tx(
      'Kardeşim direkte. Zinciri tutanlar bunlar.',
      'My brother is at the post. These are the ones holding the chain.',
    ),
    tx(
      'Sürü Saldırısı\'nda yalnız ben ısırmam: sahadaki herkes aynı hedefe birlikte vurur.',
      'In a Pack Assault I don\'t bite alone: everyone on the field strikes the same target together.',
    ),
  ]),
  'y_boru': _heroCoach('bozkurt', tx('Gökbörü', 'Gökbörü'), [
    tx(
      'Arkamda bir çocuk vardı. Hepsi bana gelsin istedim.',
      'There was a child behind me. I wanted all of them to come at me.',
    ),
    tx(
      'Börü Yüreği\'ni açınca iki sıra herkes bana vurur; vuruşun yarısı bana değmeden söner, yarısı da vurana döner.',
      'When I bare my Wolf Heart everyone strikes at me for two turns; half of each blow dies before it reaches me, and half goes back to the one who struck.',
    ),
  ]),
  'b1_tepegoz': _delikanliCoach([
    tx(
      'Yüzüğü ilk vuruşu yutuyor. Önce küçük vuruşlarla yüzüğünü yor, ağır '
          'vuruşu sonra indir.',
      'The ring swallows the first blow. Wear it down with small strikes '
          'first, then bring down the heavy one.',
    ),
    tx(
      'Yedeğe biri gelirse ona dokun, sonra boş bir yuvaya sür.',
      'If someone arrives on the bench, tap them, then send them to an '
          'empty slot.',
    ),
  ]),
  'b1_yutpa': _delikanliCoach([
    tx(
      'Pulları kalın, ama yavrular bekliyor. Yorulanı çek, yedektekini '
          'çağır.',
      'Its scales are thick, but the chicks are waiting. Pull back whoever '
          'tires and call in the bench.',
    ),
  ]),
  'b2_huma': _delikanliCoach([
    tx(
      'Hüma yaralı. Düşerse her şey biter; gerekirse onu yedeğe çek, '
          'yerine bir başkasını sür.',
      'Hüma is wounded. If it falls, all is lost; if you must, pull it to '
          'the bench and send someone else in its place.',
    ),
  ]),
  'b3_vadi': _delikanliCoach([
    tx(
      'Halk arkamda. Dayanmalıyım; ama ona zarar vermeden.',
      'The people are behind me. I must hold; but without harming him.',
    ),
  ]),
  'b3_erlik': _delikanliCoach([
    tx(
      'Tarkan yerde, kımıldamıyor. Artık aramızda kimse yok, Erlik.',
      'Tarkan lies on the ground, not moving. Nothing stands between us now, '
          'Erlik.',
    ),
  ]),
  'b2_albasti': _delikanliCoach([
    tx(
      'Aybüke hâlâ orada, içeride. Al Karısı zayıfladıkça o da direnecek.',
      'Aybüke is still in there. As Al Karısı weakens, she will fight back '
          'too.',
    ),
  ]),
};

/// S1 savaşlarında delikanlının kendi kendine söyledikleri.
BattleCoach _delikanliCoach(
  List<String> opening, {
  Map<(BattleRule, Side), String> ruleLines = const {},
}) => BattleCoach(
  name: tx('Delikanlı', 'The Youth'),
  portrait: 'assets/story/portrait_delikanli_1.webp',
  portraitAspect: 900 / 712,
  faceCenter: const Offset(0.48, 0.27),
  faceSize: 0.36,
  opening: opening,
  ruleLines: ruleLines,
);

/// Yan bölümün kahramanı konuşur (kare yüz portresiyle).
BattleCoach _heroCoach(
  String id,
  String name,
  List<String> opening, {
  Map<(BattleRule, Side), String> ruleLines = const {},
}) => BattleCoach(
  name: name,
  portrait: 'assets/ui/heroes/portrait_${id}_1.webp',
  portraitAspect: 1,
  faceCenter: const Offset(0.5, 0.5),
  faceSize: 1,
  opening: opening,
  ruleLines: ruleLines,
);

/// Kadrolar sunucuyla ortak (package:kam_core story_battles.dart).
/// Sunucudaki Türkçe rakip adının uygulama dilindeki karşılığı.
String _botName(String tr) => appIsTurkish
    ? tr
    : switch (tr) {
        'Itbarak sürüsü' => 'Itbarak pack',
        'Şahmeran' => 'Shahmaran',
        'Arçura' => 'Archura',
        'Kara kamın Kambar\'ı' => 'The Black Shaman\'s Kambar',
        'Eşik bekçileri' => 'Threshold Guards',
        'Al Karısı' => 'Al Karısı',
        'Yelbeğen' => 'Yelbegen',
        'Yalçuk' => 'Yalchuk',
        'Yağmacılar' => 'Raiders',
        'Küçük Arçura' => 'Little Archura',
        'Kardeş' => 'The Brother',
        'Talay Han' => 'Talay Khan',
        'Itbaraklar' => 'Itbaraks',
        'Örgülü atlar' => 'The Braided Horses',
        'Avcı kartallar' => 'Hunting Eagles',
        'Boyalı göz' => 'The Painted Eye',
        'Dağın devi' => 'The Giant in the Mountain',
        'Yanık arçuralar' => 'The Scorched Archuras',
        'Yılan kartalları' => 'Snake-Eagles',
        'Kör arçura' => 'The Blind Archura',
        'Küsen dağ' => 'The Sulking Mountain',
        'Boş gömlek' => 'The Empty Skin',
        'Fener devi' => 'The Lantern Giant',
        'Muskalı aygır' => 'The Charmed Stallion',
        'Kara albastı' => 'The Black Albasti',
        'Kuzgunlar' => 'Ravens',
        'Arçuralar' => 'Archuras',
        'Boran devi' => 'The Blizzard Giant',
        'Kuğu avcıları' => 'Swan Hunters',
        'İki kardeş' => 'The Two Brothers',
        'Bulut ejderi' => 'The Cloud Dragon',
        'Beyin pehlivanı' => 'The Bey\'s Champion',
        'Kocamış kurt' => 'The Old Wolf',
        'Bozkır yangını' => 'The Steppe Fire',
        'Eşik itleri' => 'The Threshold Hounds',
        'Kör ejder' => 'The Blind Dragon',
        'Kırbaççılar' => 'The Floggers',
        'Akıncı okçular' => 'Raider Archers',
        'Kara humma' => 'The Black Fever',
        'Gece nöbetçileri' => 'The Night Guards',
        'Boynuzlu bekçi' => 'The Horned Guard',
        'Demir gölgeler' => 'The Iron Shades',
        'Yaşlı arçura' => 'The Old Archura',
        'Yek' => 'The Yek',
        'Göl kısrağı' => 'The Lake Mare',
        'Beyin itbarakları' => 'The Bey\'s Itbaraks',
        _ => tr,
      };

Map<String, StoryBattle> get storyBattles => {
  for (final e in storyBattleDefs.entries)
    e.key: StoryBattle(
      id: e.key,
      setup: e.value.setup,
      botName: _botName(e.value.botName),
      difficulty: e.value.difficulty,
      scriptedLoss: e.value.scriptedLoss,
      target: e.value.target,
      coach: _coaches[e.key],
      music: switch (e.key) {
        'b1_erlik' || 'b3_vadi' || 'b3_erlik' => MusicTrack.erlik,
        'b2_sahmeran' => MusicTrack.tamag,
        'b2_albasti' => MusicTrack.albasti,
        _ => null,
      },
    ),
};

/// Ö2'de baba: öğretici yok, yalnız savaşın başında konuşur (zehir sözü
/// sonraki bölümün habercisi).
BattleCoach get _babaP2Coach => BattleCoach(
  name: tx('Baba', 'Father'),
  portrait: 'assets/story/portrait_baba_3.webp',
  faceCenter: Offset(0.555, 0.145),
  faceSize: 0.38,
  opening: [
    tx(
      'Arkamda dur, evlat! Bu yaşlı bir ruh; Gökbörü bile ona dişini zor '
          'geçirir.',
      'Stay behind me, my son! This is an old spirit; even Gökbörü could barely '
          'sink his teeth into her.',
    ),
    tx(
      'Onu yenemeyiz. Dağ iyesi göğsünü siper etsin, kurt fırsat kollasın; '
          'dayanabildiğin kadar dayan.',
      'We cannot beat her. Let the mountain spirit shield us with its chest and the wolf watch for an opening; '
          'hold on as long as you can.',
    ),
    tx(
      'Zehrine dikkat et. Değdiği yeri yavaş yavaş eritir; uzatmadan '
          'bitirelim.',
      'Beware her poison. It slowly melts whatever it touches; let us end this '
          'quickly.',
    ),
  ],
);
