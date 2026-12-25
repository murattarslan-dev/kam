import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../credit_supporters.dart';
import '../l10n/tx.dart';
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';
import 'settings_screen.dart' show KamPage;

/// Emeği geçenler (Ayarlar > Hakkında). Sıra Murat'ın (25 Ara): önce
/// kullanılan model ve platformlar, sonra kişiler, en sonda geliştirici.
/// Listeye yalnız gerçekten kullanılan araçlar yazılır; yalnız fragmanlarda
/// kullanılanlar kendi başlığında durur.
///
/// Film jeneriği gibi kendiliğinden yukarı akar; dokununca durur, parmak
/// kalktıktan biraz sonra kaldığı yerden sürer.
class CreditsScreen extends StatefulWidget {
  const CreditsScreen({
    super.key,
    this.supporters = creditSupporters,
    this.fetchNames = _playerNames,
  });

  final List<CreditSupporter> supporters;

  /// Oyuncu kimliklerinden güncel adlar.
  final Future<Map<String, String>> Function(List<String> ids) fetchNames;

  static Future<Map<String, String>> _playerNames(List<String> ids) async {
    final rows = await Supabase.instance.client
        .from('profiles')
        .select('id, display_name')
        .inFilter('id', ids);
    return {
      for (final r in rows)
        if (r['display_name'] case final String name when name.isNotEmpty)
          r['id'] as String: name,
    };
  }

  @override
  State<CreditsScreen> createState() => _CreditsScreenState();
}

class _CreditsScreenState extends State<CreditsScreen>
    with SingleTickerProviderStateMixin {
  /// Saniyede kaç nokta akar.
  static const _speed = 30.0;

  /// Açılışta ve dokunuştan sonra beklenen süre.
  static const _rest = Duration(seconds: 3);

  final _scroll = ScrollController();
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;
  Duration _resumeAt = _rest;
  bool _touching = false;
  Map<String, String> _names = const {};

  @override
  void initState() {
    super.initState();
    _loadNames();
  }

  /// Okunamazsa listedeki kayıtlı adlar kalır.
  Future<void> _loadNames() async {
    final ids = [for (final s in widget.supporters) ?s.playerId];
    if (ids.isEmpty) return;
    try {
      final names = await widget.fetchNames(ids);
      if (mounted) setState(() => _names = names);
    } catch (e) {
      debugPrint('Emeği geçenler: adlar okunamadı: $e');
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Hareketi azalt açıksa sayfa durur, elle kaydırılır.
    if (MediaQuery.disableAnimationsOf(context)) {
      _ticker.stop();
    } else if (!_ticker.isActive) {
      _last = Duration.zero;
      _resumeAt = _rest;
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _tick(Duration now) {
    final dt = (now - _last).inMicroseconds / 1e6;
    _last = now;
    if (_touching || now < _resumeAt || !_scroll.hasClients) return;
    final pos = _scroll.position;
    // Fırlatılan liste kendi durana kadar karışma.
    if (pos.isScrollingNotifier.value) return;
    if (pos.pixels >= pos.maxScrollExtent) return;
    _scroll.jumpTo((pos.pixels + _speed * dt).clamp(0.0, pos.maxScrollExtent));
  }

  void _hold(bool touching) {
    _touching = touching;
    _resumeAt = _last + _rest;
  }

  static String _logo(String name) => 'assets/ui/credits/$name.webp';

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _hold(true),
      onPointerUp: (_) => _hold(false),
      onPointerCancel: (_) => _hold(false),
      child: _page(context),
    );
  }

  Widget _page(BuildContext context) {
    return KamPage(
      controller: _scroll,
      title: tx('Emeği geçenler', 'Credits'),
      children: [
        Text(
          tx(
            'Bir kam davulunu tek başına yapmaz.\nBu oyunun davuluna vuranlar:',
            'No kam builds a drum alone.\nThese are the hands behind ours:',
          ),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: KamFonts.title,
            fontWeight: FontWeight.w700,
            fontSize: 16,
            height: 1.5,
            color: KamColors.bone,
          ),
        ),
        const SizedBox(height: 18),
        _Group(tx('Görüntü', 'Visuals'), [
          _Credit(
            _logo('nanobanana'),
            'Gemini Nano Banana',
            tx(
              'Hayalimizdeki yaratıkları bizden önce gördüğü için '
                  'teşekkürler. Tepegöz\'e tek göz çizmesi biraz sürdü.',
              'Thank you for seeing the creatures we imagined before we did. '
                  'Giving Tepegöz just one eye took a few tries.',
            ),
          ),
          _Credit(
            _logo('flux'),
            'FLUX',
            tx(
              'Sohbet çıkartmalarındaki abartılı suratlar için teşekkürler. '
                  'Üç kollu çıkanları aramızda kaldı.',
              'Thank you for the wildly expressive chat stickers. '
                  'The three-armed ones stay between us.',
            ),
          ),
          _Credit(
            _logo('microsoft'),
            'Microsoft TRELLIS',
            tx(
              'Düz resimlere can verip kahramanları üç boyutlu ayağa '
                  'kaldırdığı için teşekkürler.',
              'Thank you for lifting our heroes off the page and into '
                  'three dimensions.',
            ),
          ),
          _Credit(
            _logo('huggingface'),
            'Hugging Face',
            tx(
              'Bunca modele çadırını açıp hepsini bize ulaştırdığı için '
                  'teşekkürler.',
              'Thank you for giving all those models a tent and bringing '
                  'them to us.',
            ),
          ),
          _Credit(
            _logo('blender'),
            'Blender',
            tx(
              'Kahramanlara kemik takıp yürümeyi, vurmayı ve düşmeyi '
                  'öğrettiği için teşekkürler.',
              'Thank you for giving the heroes bones and teaching them to '
                  'walk, strike and fall.',
            ),
          ),
        ]),
        _Group(tx('Ses', 'Sound'), [
          _Credit(
            _logo('gemini'),
            'Gemini',
            tx(
              'Bozkırın ezgilerini çaldığı için teşekkürler.',
              'Thank you for playing the songs of the steppe.',
            ),
          ),
          _Credit(
            UiAsset.iconMusic.path,
            'ACE-Step',
            tx(
              'Savaşın dombrasını çaldığı için teşekkürler.',
              'Thank you for playing the dombra of war.',
            ),
            logo: false,
          ),
          _Credit(
            UiAsset.iconSfx.path,
            'Freesound',
            tx(
              'Kayıtlarını herkese armağan eden gönüllülere teşekkürler. '
                  'Bozkurt\'un uluması gerçek bir kurdun sesi.',
              'Thank you to the volunteers who gave their recordings to '
                  'everyone. Bozkurt\'s howl belongs to a real wolf.',
            ),
            logo: false,
          ),
        ]),
        _Group(tx('Oyunun temeli', 'Foundations'), [
          _Credit(
            _logo('flutter'),
            'Flutter',
            tx(
              'Oyunu telefonda, 3D arenayı da oyunun içinde koşturduğu '
                  'için teşekkürler.',
              'Thank you for carrying the game on your phone and the 3D '
                  'arena inside it.',
            ),
          ),
          _Credit(
            _logo('supabase'),
            'Supabase',
            tx(
              'Kahramanlarını, akçeni ve obanı Şahmeran\'ın sırrı gibi '
                  'sakladığı için teşekkürler.',
              'Thank you for guarding your heroes, coins and clan like '
                  'Şahmeran guards a secret.',
            ),
          ),
          _Credit(
            UiAsset.iconSettings.path,
            'Lorc, game-icons.net',
            tx(
              'Çark, tüy kalem, pençe ve birkaç ikon daha Lorc\'un eseri. '
                  'CC BY 3.0 lisanslı, renkleri değiştirildi.\n'
                  'creativecommons.org/licenses/by/3.0',
              'The cog, quill, paw and a few more icons are by Lorc. '
                  'Licensed under CC BY 3.0, recolored.\n'
                  'creativecommons.org/licenses/by/3.0',
            ),
            logo: false,
          ),
          _Credit(
            UiAsset.iconAbout.path,
            'Cinzel, Noto Sans',
            tx(
              'Altın başlıklardan Orhun harflerine, oyundaki bütün yazılar '
                  'için teşekkürler. SIL Open Font License 1.1.',
              'Thank you for every letter, from golden titles to Orkhon '
                  'runes. SIL Open Font License 1.1.',
            ),
            logo: false,
          ),
        ]),
        _Group(tx('Perde arkası', 'Behind the scenes'), [
          _Logos({
            'Dart': _logo('dart'),
            'GitHub': _logo('github'),
            'Google Play': _logo('googleplay'),
            'App Store': _logo('appstore'),
            'Google Cloud': _logo('googlecloud'),
            'Firebase': _logo('firebase'),
            'AdMob': _logo('admob'),
            'Python': _logo('python'),
            'NumPy': _logo('numpy'),
            'SciPy': _logo('scipy'),
            'FFmpeg': _logo('ffmpeg'),
            'glTF Transform': _logo('gltf'),
            'Notion': _logo('notion'),
          }),
          _Also(
            tx(
              'Ayrıca: flutter_scene, rembg, BiRefNet, Pillow, SimpleITK, '
                  'Playwright',
              'Also: flutter_scene, rembg, BiRefNet, Pillow, SimpleITK, '
                  'Playwright',
            ),
          ),
        ]),
        _Group(tx('Fragmanlar', 'Trailers'), [
          _Logos({
            'Wan': _logo('wan'),
            'VoxCPM': _logo('voxcpm'),
            'OpenCV': _logo('opencv'),
            'Whisper': _logo('openai'),
          }),
          _Also(
            tx(
              'Ayrıca: Google Flow, Real-ESRGAN',
              'Also: Google Flow, Real-ESRGAN',
            ),
          ),
        ]),
        if (widget.supporters.isNotEmpty)
          _Group(tx('Davulu akort edenler', 'The drum tuners'), [
            _Also(
              tx(
                'Davul nerede aksadıysa onlar duydu.',
                'Wherever the drum fell off beat, they heard it.',
              ),
            ),
            for (final s in widget.supporters)
              _Supporter(_names[s.playerId] ?? s.name, tx(s.tr, s.en)),
          ]),
        _Person(
          role: tx('Yol gösteren', 'Trailblazer'),
          name: 'Mehmet Ali Börekçi',
          text: tx(
            'Bu yola çıkarken verdiği destek ve cesaret için teşekkürler.',
            'Thank you for the support and courage you gave us as we set out.',
          ),
        ),
        const SizedBox(height: 16),
        _Person(
          role: tx('Onay makamı', 'Office of approvals'),
          name: 'Murat Arslan',
          text: tx(
            // Murat'ın sohbetlerde en sık kullandığı onay sözleri.
            'Verdiği bütün onaylar için teşekkürler. O "uygun", "evet", '
                '"tamam", "harika" ya da "onaylıyorum" demeden bu bozkırda '
                'ot bile bitmedi.',
            'Thank you for every approval. Not a blade of grass grew on this '
                'steppe without an "okay", a "yes", an "all right", a "great" '
                'or an "approved".',
          ),
        ),
        const SizedBox(height: 16),
        _Person(
          role: tx('Geliştirici', 'Developer'),
          logo: _logo('claude'),
          name: 'Claude',
          text: 'claude.ai',
        ),
        const SizedBox(height: 28),
        Text(
          tx(
            'Ve sen, kam.\nEn çok da sana teşekkürler.',
            'And you, kam.\nThank you most of all.',
          ),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: KamFonts.title,
            fontWeight: FontWeight.w700,
            fontSize: 20,
            height: 1.5,
            color: KamColors.gold,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          tx(
            'Bu davul sen çaldıkça ses verir. Kut\'un bol olsun.',
            'This drum only sounds when you play it. '
                'May your Kut be plenty.',
          ),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 14,
            height: 1.5,
            color: KamColors.bone,
          ),
        ),
        const SizedBox(height: 20),
        const KilimBand(),
      ],
    );
  }
}

/// Başlıklı araç grubu.
class _Group extends StatelessWidget {
  const _Group(this.title, this.children);

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: KamPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(title),
          for (final (i, c) in children.indexed) ...[
            if (i > 0) const SizedBox(height: 16),
            c,
          ],
        ],
      ),
    ),
  );
}

/// Aracın kendi simgesi, kemik rengi yuvarlak zeminde (koyu simgeler de
/// panelde seçilsin diye).
class _LogoDisc extends StatelessWidget {
  const _LogoDisc(this.image, {this.size = 52});

  final String image;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    padding: EdgeInsets.all(size * 0.2),
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: KamColors.bone,
      border: Border.all(color: KamColors.gold, width: 1.5),
    ),
    child: Image.asset(image),
  );
}

/// Bir araç: solda simgesi, sağda adı ve teşekkürü. Simgesi olmayanlarda
/// oyunun kendi ikonu durur ([logo] false).
class _Credit extends StatelessWidget {
  const _Credit(this.image, this.name, this.text, {this.logo = true});

  final String image;
  final String name;
  final String text;
  final bool logo;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox.square(
        dimension: 56,
        child: Center(
          child: logo
              ? _LogoDisc(image)
              : Image.asset(image, width: 42, height: 42),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              name,
              style: const TextStyle(
                fontFamily: KamFonts.title,
                fontWeight: FontWeight.w700,
                fontSize: 15,
                color: KamColors.gold,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              text,
              style: const TextStyle(
                fontSize: 13,
                height: 1.4,
                color: KamColors.bone,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

/// Geri bildirim veren bir oyuncu: adı ve neyi düzelttirdiği.
class _Supporter extends StatelessWidget {
  const _Supporter(this.name, this.text);

  final String name;
  final String text;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        name,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontFamily: KamFonts.title,
          fontWeight: FontWeight.w700,
          fontSize: 15,
          color: KamColors.gold,
        ),
      ),
      const SizedBox(height: 3),
      Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 13,
          height: 1.4,
          color: KamColors.bone,
        ),
      ),
    ],
  );
}

/// Yalnız simgesi ve adıyla anılan araçlar.
class _Logos extends StatelessWidget {
  const _Logos(this.items);

  /// Ad -> simge.
  final Map<String, String> items;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 4,
    runSpacing: 14,
    children: [
      for (final MapEntry(key: name, value: image) in items.entries)
        SizedBox(
          width: 64,
          child: Column(
            children: [
              _LogoDisc(image, size: 44),
              const SizedBox(height: 5),
              Text(
                name,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 11,
                  height: 1.25,
                  color: KamColors.bone,
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

class _Also extends StatelessWidget {
  const _Also(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: TextAlign.center,
    style: const TextStyle(fontSize: 12, height: 1.4, color: KamColors.boneDim),
  );
}

/// Bir kişi (ve en sonda geliştirici): görev, büyük ad, teşekkür.
class _Person extends StatelessWidget {
  const _Person({
    required this.role,
    required this.name,
    required this.text,
    this.logo,
  });

  final String role;
  final String? logo;
  final String name;
  final String text;

  @override
  Widget build(BuildContext context) => KamPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(role),
        if (logo case final logo?) ...[
          Center(child: _LogoDisc(logo)),
          const SizedBox(height: 8),
        ],
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            name,
            style: const TextStyle(
              fontFamily: KamFonts.title,
              fontWeight: FontWeight.w700,
              fontSize: 24,
              color: KamColors.bone,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 14,
            height: 1.5,
            color: KamColors.boneDim,
          ),
        ),
      ],
    ),
  );
}
