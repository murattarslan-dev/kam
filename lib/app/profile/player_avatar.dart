import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kam_engine/kam_engine.dart' show Team;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../heroes/hero_catalog.dart';
import '../heroes/hero_progress.dart';
import '../l10n/gen/app_localizations.dart';
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/parchment.dart';
import 'portrait_crops.dart';
import 'story_avatars.dart';

/// Profil resimleri (Murat 19 Ara): şimdilik sahip olunan kahramanların
/// kademe portreleri; ileride başka özelleştirmeler eklenecek. Değer
/// "kahramanId_kademe" (ör. `bozkurt_2`), `profiles.avatar` sütununda;
/// boşsa varsayılan avatar (delikanlı kam). Bitirilen bölümlerdeki hikaye
/// portreleri de seçilebilir (`hikaye_baba_1`, story_avatars.dart).
/// Şema: 20261219150500_profile_avatar.sql.
class PlayerAvatars {
  PlayerAvatars._();

  static SupabaseClient? _db;
  static String? _me;
  static RealtimeChannel? _live;

  /// Oyuncuların seçili resimleri (kimlik → değer; null = varsayılan).
  /// Bilinmeyen oyuncular haritada yok; [ensure] ile çekilir.
  static final known = ValueNotifier<Map<String, String?>>(const {});
  static final _pending = <String>{};
  static Timer? _batch;

  static String? get myId => _me;
  static String? get mine => _me == null ? null : known.value[_me];

  /// Ana sayfa açılınca: kendi resmini çeker.
  static void start(SupabaseClient db, String? playerId) {
    if (playerId == null) return;
    _db = db;
    _me = playerId;
    ensure([playerId]);
    // Bir oyuncu resmini değiştirince (başka cihazdan da) her yerde anında
    // güncellensin: profiles Realtime yayınında.
    _live ??= db
        .channel('avatars')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'profiles',
          callback: (p) {
            final r = p.newRecord;
            final id = r['id'] as String?;
            if (id == null || !r.containsKey('avatar')) return;
            final key = r['avatar'] as String?;
            final map = known.value;
            if (map.containsKey(id) && map[id] == key) return;
            known.value = {...map, id: key};
          },
        )
        .subscribe((status, _) {
          // Bağlantı koptuysa aradaki değişiklikler kaçmış olabilir.
          if (status == RealtimeSubscribeStatus.subscribed) _refetchKnown();
        });
  }

  static void _refetchKnown() {
    final ids = known.value.keys.toList();
    if (ids.isEmpty) return;
    _pending.addAll(ids);
    _batch ??= Timer(const Duration(milliseconds: 60), _fetch);
  }

  static HeroEntry? _hero(String? key) {
    if (key == null) return null;
    final id = key.split('_').first;
    for (final h in heroCatalog) {
      if (h.id == id) return h;
    }
    return null;
  }

  /// Portrenin arkasındaki zemin: kahraman kartlarındaki takım görseli,
  /// hikaye portresinde sahnenin görseli.
  static String? background(String? key) {
    final story = StoryAvatar.parse(key);
    if (story != null) return story.$1.backgroundPath;
    return switch (_hero(key)?.team) {
      Team.yer => UiAsset.heroDetailBackground.path,
      Team.gok => UiAsset.heroDetailBackgroundGok.path,
      Team.yeralti => UiAsset.heroDetailBackgroundYeralti.path,
      null => null,
    };
  }

  /// Yüzü dairede ortalayan kırpım.
  static (double, double, double) crop(String? key) =>
      StoryAvatar.parse(key)?.$1.crop ??
      portraitCrops[key] ??
      defaultPortraitCrop;

  /// Portrenin yükseklik / genişlik oranı.
  static double aspect(String? key) {
    final story = StoryAvatar.parse(key);
    return story == null ? portraitAspect : story.$1.aspect(story.$2);
  }

  /// Portre dosyası (pakette yoksa null).
  static String? path(String? key) {
    if (key == null || key.isEmpty) return null;
    final story = StoryAvatar.parse(key);
    if (story != null) return story.$1.portrait(story.$2);
    final p = 'assets/ui/heroes/portrait_$key.webp';
    return UiAssets.instance.hasPath(p) ? p : null;
  }

  /// Bilinmeyen oyuncuların resimlerini kısa bir bekleyişle topluca çeker.
  static void ensure(Iterable<String> ids) {
    final map = known.value;
    for (final id in ids) {
      if (!map.containsKey(id)) _pending.add(id);
    }
    if (_pending.isEmpty || _db == null) return;
    _batch ??= Timer(const Duration(milliseconds: 60), _fetch);
  }

  static Future<void> _fetch() async {
    _batch = null;
    final db = _db;
    final ids = _pending.toList();
    _pending.clear();
    if (db == null || ids.isEmpty) return;
    try {
      final rows = await db
          .from('profiles')
          .select('id, avatar')
          .inFilter('id', ids);
      final next = Map<String, String?>.of(known.value);
      for (final id in ids) {
        next[id] = null;
      }
      for (final r in rows) {
        next[r['id'] as String] = r['avatar'] as String?;
      }
      known.value = next;
    } catch (e) {
      debugPrint('Profil resmi alınamadı: $e');
    }
  }

  /// Kendi resmini değiştirir (null = varsayılan); sunucuya hemen yazar.
  static Future<bool> setMine(String? key) async {
    final db = _db, id = _me;
    if (db == null || id == null) return false;
    final before = known.value[id];
    known.value = {...known.value, id: key};
    try {
      await db.from('profiles').update({'avatar': key}).eq('id', id);
      return true;
    } catch (e) {
      debugPrint('Profil resmi yazılamadı: $e');
      known.value = {...known.value, id: before};
      return false;
    }
  }

  /// Seçilebilen hikaye portreleri: bitirilen bölümlerdeki karakterler.
  static List<(StoryAvatar, int)> storyChoices() => [
    for (final a in storyAvatars)
      if (a.unlocked)
        for (var f = 1; f <= StoryAvatar.faces; f++) (a, f),
  ];

  /// Seçilebilen resimler: sahip olunan her kahramanın açtığı kademeler.
  static List<(HeroEntry, int)> choices() => [
    for (final h in heroCatalog)
      if (HeroProgress.owns(h.id))
        for (var t = 1; t <= HeroProgress.ownedTier(h.id); t++)
          if (path('${h.id}_$t') != null) (h, t),
  ];
}

/// Bir oyuncunun avatarı: seçtiği portre ya da varsayılan. Kimlik
/// verilmezse yalnız ad (baş harf) gösterilir.
class PlayerAvatar extends StatefulWidget {
  const PlayerAvatar({
    super.key,
    required this.playerId,
    required this.name,
    this.size = 52,
  });

  final String? playerId;
  final String name;
  final double size;

  @override
  State<PlayerAvatar> createState() => _PlayerAvatarState();
}

class _PlayerAvatarState extends State<PlayerAvatar> {
  @override
  void initState() {
    super.initState();
    _ask();
  }

  @override
  void didUpdateWidget(PlayerAvatar old) {
    super.didUpdateWidget(old);
    if (old.playerId != widget.playerId) _ask();
  }

  void _ask() {
    final id = widget.playerId;
    if (id != null) PlayerAvatars.ensure([id]);
  }

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<Map<String, String?>>(
        valueListenable: PlayerAvatars.known,
        builder: (_, map, _) => KamAvatar(
          name: widget.name,
          size: widget.size,
          portrait: PlayerAvatars.path(map[widget.playerId]),
          crop: PlayerAvatars.crop(map[widget.playerId]),
          portraitAspect: PlayerAvatars.aspect(map[widget.playerId]),
          background: PlayerAvatars.background(map[widget.playerId]),
        ),
      );
}

/// Kendi profil resmini seçme penceresi.
Future<void> showAvatarPicker(BuildContext context, String name) {
  final l = L.of(context);
  return showParchmentSheet<void>(
    context,
    title: l.avatarPick,
    builder: (ctx) => ValueListenableBuilder<Map<String, String?>>(
      valueListenable: PlayerAvatars.known,
      builder: (ctx, _, _) {
        final current = PlayerAvatars.mine;
        final choices = PlayerAvatars.choices();
        final stories = PlayerAvatars.storyChoices();
        final lang = Localizations.localeOf(ctx).languageCode;
        Future<void> pick(String? key) async {
          final ok = await PlayerAvatars.setMine(key);
          if (!ctx.mounted) return;
          if (ok) {
            Navigator.of(ctx).pop();
          } else {
            showParchmentNote(ctx, l.avatarFailed);
          }
        }

        Widget tile(String? key, String label) {
          final selected = key == current;
          return Semantics(
            button: true,
            selected: selected,
            label: label,
            child: GestureDetector(
              onTap: () => pick(key),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selected ? KamColors.ember : Colors.transparent,
                        width: 3,
                      ),
                    ),
                    child: KamAvatar(
                      name: name,
                      size: 80,
                      portrait: PlayerAvatars.path(key),
                      crop: PlayerAvatars.crop(key),
                      portraitAspect: PlayerAvatars.aspect(key),
                      background: PlayerAvatars.background(key),
                    ),
                  ),
                  const SizedBox(height: 2),
                  SizedBox(
                    width: 88,
                    child: Text(
                      label,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11, height: 1.15),
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l.avatarHint,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 10,
                children: [
                  tile(null, l.avatarDefault),
                  for (final (h, t) in choices)
                    tile('${h.id}_$t', h.tierNames?[t - 1] ?? h.name(l)),
                  for (final (a, f) in stories) tile(a.key(f), a.name(lang)),
                ],
              ),
            ],
          ),
        );
      },
    ),
  );
}
