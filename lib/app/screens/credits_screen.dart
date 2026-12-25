import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../l10n/tx.dart';
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';
import 'settings_screen.dart' show KamPage;

/// Emeği geçenler (Ayarlar > Hakkında). Sıra Murat'ın (25 Ara): önce
/// kullanılan model ve platformlar, sonra kişiler, en sonda geliştirici.
/// Listeye yalnız oyunda gerçekten kullanılan araçlar yazılır.
///
/// Film jeneriği gibi kendiliğinden yukarı akar; dokununca durur, parmak
/// kalktıktan biraz sonra kaldığı yerden sürer.
class CreditsScreen extends StatefulWidget {
  const CreditsScreen({super.key});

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

  static String _face(String hero, int tier) =>
      'assets/ui/heroes/portrait_${hero}_$tier.webp';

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
            _face('yalcuk', 3),
            'Gemini Nano Banana',
            tx(
              'Hayalimizdeki yaratıkları bizden önce gördüğü için '
                  'teşekkürler. Tepegöz\'e tek göz çizmesi biraz sürdü.',
              'Thank you for seeing the creatures we imagined before we did. '
                  'Giving Tepegöz just one eye took a few tries.',
            ),
          ),
          _Credit(
            _face('arcura', 2),
            'FLUX',
            tx(
              'Sohbet çıkartmalarındaki abartılı suratlar için teşekkürler. '
                  'Üç kollu çıkanları aramızda kaldı.',
              'Thank you for the wildly expressive chat stickers. '
                  'The three-armed ones stay between us.',
            ),
          ),
          _Credit(
            _face('dagHani', 3),
            'TRELLIS, Hugging Face',
            tx(
              'Düz resimlere can verip kahramanları üç boyutlu ayağa '
                  'kaldırdıkları için teşekkürler.',
              'Thank you for lifting our heroes off the page and into '
                  'three dimensions.',
            ),
          ),
          _Credit(
            _face('kambar', 2),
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
            _face('huma', 3),
            tx('Gemini ve ACE-Step', 'Gemini and ACE-Step'),
            tx(
              'Bozkırın ezgilerini ve savaşın dombrasını çaldıkları için '
                  'teşekkürler.',
              'Thank you for the songs of the steppe and the dombra of war.',
            ),
          ),
          _Credit(
            _face('bozkurt', 2),
            'Freesound',
            tx(
              'Kayıtlarını herkese armağan eden gönüllülere teşekkürler. '
                  'Bozkurt\'un uluması gerçek bir kurdun sesi.',
              'Thank you to the volunteers who gave their recordings to '
                  'everyone. Bozkurt\'s howl belongs to a real wolf.',
            ),
          ),
        ]),
        _Group(tx('Oyunun temeli', 'Foundations'), [
          _Credit(
            _face('tulpar', 3),
            'Flutter, flutter_scene',
            tx(
              'Oyunu telefonda, 3D arenayı da oyunun içinde koşturdukları '
                  'için teşekkürler.',
              'Thank you for carrying the game on your phone and the 3D '
                  'arena inside it.',
            ),
          ),
          _Credit(
            _face('sahmeran', 2),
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
            framed: false,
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
            framed: false,
          ),
          _Also(
            tx(
              'Ayrıca: GitHub, Firebase, AdMob, rembg, glTF Transform, FFmpeg',
              'Also: GitHub, Firebase, AdMob, rembg, glTF Transform, FFmpeg',
            ),
          ),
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
          name: 'Claude',
          text: 'claude.ai',
        ),
        const SizedBox(height: 28),
        Text(
          tx('Kut\'un bol olsun, kam.', 'May your Kut be plenty, kam.'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: KamFonts.title,
            fontWeight: FontWeight.w700,
            fontSize: 18,
            color: KamColors.gold,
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

/// Bir araç: solda çerçeveli kahraman (ya da ikonun kendisi), sağda adı ve
/// teşekkürü.
class _Credit extends StatelessWidget {
  const _Credit(this.image, this.name, this.text, {this.framed = true});

  final String image;
  final String name;
  final String text;
  final bool framed;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox.square(
        dimension: 64,
        child: framed
            ? Stack(
                alignment: Alignment.center,
                children: [
                  ClipOval(child: Image.asset(image, width: 45, height: 45)),
                  Image.asset(UiAsset.avatarFrame.path),
                ],
              )
            : Center(child: Image.asset(image, width: 42, height: 42)),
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
  const _Person({required this.role, required this.name, required this.text});

  final String role;
  final String name;
  final String text;

  @override
  Widget build(BuildContext context) => KamPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(role),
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
