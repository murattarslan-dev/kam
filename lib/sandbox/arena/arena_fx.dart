/// Savaş alanının görsel durumu ve motor olaylarından üretilen "vuruşlar".
///
/// Motor hamleyi anında hesaplar; burası olayları sırayla oynatır: saldıran
/// koşar (ya da yerinden ateş eder), vuruş karesinde hedef sarsılır, sayı
/// çıkar, ses çalar; ölen kahraman ölüm hareketini oynatıp silinir. Oynatma
/// sürerken gösterilen can, gerçek durumu değil olayların o anki halini
/// izler; oynatma bitince görünüm yeniden gerçek duruma eşitlenir.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kam_engine/kam_engine.dart';

import '../../app/audio/hero_sfx.dart';
import '../../app/audio/sfx.dart';
import '../../app/theme.dart';
import '../../app/heroes/hero_catalog.dart' show isBurn;
import '../status_info.dart';
import '../texts.dart';
import 'sprites.dart';
import 'stage/stage.dart';
import '../../app/l10n/tx.dart';

enum AttackStyle { melee, fire, magic, rock }

/// Saldırı biçimi kahramanın saldırı sesinden türetilir (hero_sfx.dart):
/// ateş, büyü ve taş uzaktan; ısırık ve sopa yakın dövüş.
AttackStyle attackStyle(String heroId) => switch (HeroSfx.attack(heroId)) {
  SfxSound.saldiriAtes => AttackStyle.fire,
  SfxSound.saldiriSihir => AttackStyle.magic,
  SfxSound.saldiriTas => AttackStyle.rock,
  _ => AttackStyle.melee,
};

/// Yuvaların yeri: ayakların bastığı nokta, alanın ortasına göre ve alan
/// genişliği birimiyle. İki sıra karşılıklı durur: her yuva karşısındakine
/// kahramanların baktığı eksende (ekranda yatayla ~30°, kare yönü 45/225) bakar, sıralar bu eksene dik.
/// Bizimkiler altta sağ üste, rakipler üstte sol alta bakar.
/// Ekranın altında (yakında) duran taraf: bu cihazdaki oyuncu. PvP'de
/// konuk Side.b'dir; savaş ekranı açılırken ayarlar.
Side arenaMe = Side.a;

Offset slotPos(Side side, int slot) => side == arenaMe
    ? const [
        Offset(-0.372, -0.005),
        Offset(-0.182, 0.105),
        Offset(0.008, 0.215),
      ][slot]
    : const [
        Offset(-0.008, -0.215),
        Offset(0.182, -0.105),
        Offset(0.372, -0.005),
      ][slot];

/// Boss'un yeri: tarafının ortası, sıraların biraz gerisi (Murat 20 Ara).
Offset bossPos(Side side) =>
    side == arenaMe ? const Offset(-0.19, 0.09) : const Offset(0.19, -0.09);

class ViewUnit {
  ViewUnit(Unit u, double now)
    : id = u.id,
      heroId = u.def.id,
      side = u.side,
      team = u.def.team,
      slot = u.slot ?? 0,
      tier = u.tier,
      hp = u.hp,
      maxHp = u.maxHp,
      boss = u.def.isBoss,
      // Bekleme döngüleri aynı anda dönmesin.
      phase = (u.id.hashCode % 97) / 37;

  final String id;
  final String heroId;
  final Side side;
  final Team team;

  /// Boss (Erlik): tarafın ortasında, kahramanların ~3 katı boyda durur.
  final bool boss;
  int slot;
  int tier;
  int hp;
  int maxHp;
  final double phase;

  String motion = 'bekleme';
  double motionT0 = 0;

  /// Sahada düşmüş: ölüm karesinde yatar, yerine biri sürülünce kalkar.
  bool fallen = false;

  Offset? _from;
  Offset? _to;
  double _moveT0 = 0;
  double _moveDur = 0;

  double _fadeFrom = 1;
  double _fadeTo = 1;
  double _fadeT0 = 0;
  double _fadeDur = 0;

  Color? glow;
  double glowT0 = -10;
  double glowDur = 0;

  /// Son darbe anı (beyaz parlama ve yanıp sönme için).
  double hitT0 = -10;

  /// Darbe rengi: beyaz parlamadan sonra kısa yanıp sönme bu renkte.
  Color hitColor = const Color(0xFFFF3B2F);

  /// Darbeyle geri itilme (alan birimi), kısa sürede yerine döner.
  Offset _knock = Offset.zero;
  double _knockT0 = -10;

  /// Yanma: ateşle vurulan kahramanın üstünde bir süre alev kalır (yalnız
  /// görüntü). Süren yanıkta (isBurn) alevi auraColor sürdürür.
  double burnUntil = -10;

  void knock(Offset dir, double now) {
    _knock = dir;
    _knockT0 = now;
  }

  Offset _knockAt(double now) {
    final t = now - _knockT0;
    if (t < 0 || t > 0.35) return Offset.zero;
    // Hızlı itilme, yavaş dönüş.
    final k = t < 0.06
        ? t / 0.06
        : math.pow(1 - (t - 0.06) / 0.29, 2).toDouble();
    return _knock * k;
  }

  Offset get home => boss ? bossPos(side) : slotPos(side, slot);

  void setMotion(String m, double now) {
    motion = m;
    motionT0 = now;
  }

  void moveTo(Offset to, double now, double dur) {
    _from = _basePos(now);
    _to = to;
    _moveT0 = now;
    _moveDur = dur;
  }

  void fade(double to, double now, double dur) {
    _fadeFrom = opacity(now);
    _fadeTo = to;
    _fadeT0 = now;
    _fadeDur = dur;
  }

  void flashGlow(Color c, double now, double dur) {
    glow = c;
    glowT0 = now;
    glowDur = dur;
  }

  /// 3D savaşçının saldırırken yerinden ayrıldığı uzaklık (sahne yazar).
  Offset stageShift = Offset.zero;

  /// Yuvasındaki yeri: sahaya giriş ve geri itilme dahil, saldırı yolu hariç.
  Offset standing(double now) => _basePos(now) + _knockAt(now);

  Offset pos(double now) => standing(now) + stageShift;

  Offset _basePos(double now) {
    if (_to == null) return home;
    final k = _moveDur <= 0
        ? 1.0
        : ((now - _moveT0) / _moveDur).clamp(0.0, 1.0);
    final e = Curves.easeInOut.transform(k);
    final p = Offset.lerp(_from, _to, e)!;
    if (k >= 1 && (_to! - home).distanceSquared < 1e-6) _to = null;
    return p;
  }

  double opacity(double now) {
    if (_fadeDur <= 0) return _fadeTo;
    final k = ((now - _fadeT0) / _fadeDur).clamp(0.0, 1.0);
    return _fadeFrom + (_fadeTo - _fadeFrom) * k;
  }

  /// Gösterilecek kare: tek seferlik hareket bitince beklemeye döner;
  /// ölüm son karede kalır.
  int frame(SpriteSheet s, double now) {
    final t = now - motionT0;
    if (motion != 'bekleme' && s.has(motion)) {
      final m = s.motion(motion);
      if (m.loop || motion == 'olum' || t < s.duration(motion)) {
        return s.frameAt(motion, t);
      }
    }
    return s.frameAt('bekleme', now + phase);
  }
}

class Projectile {
  Projectile({
    required this.fromId,
    required this.fromPx,
    required this.toId,
    required this.t0,
    required this.dur,
    required this.style,
  });

  final String fromId;

  /// Çıkış noktası, karede yere basma noktasına göre (kare pikseli).
  final Offset? fromPx;
  final String toId;
  final double t0;
  final double dur;
  final AttackStyle style;
}

class FloatText {
  FloatText(
    this.unitId,
    this.text,
    this.color,
    this.t0, {
    this.big = false,
    this.lane = 0,
  });

  final String unitId;
  final String text;
  final Color color;
  final double t0;
  final bool big;

  /// 1: kısa ad; aynı kahramanın hasar sayılarının üstünde durur.
  final int lane;

  static const life = 1.9;

  /// Sonda sönme süresi.
  static const fade = 0.4;

  /// Satır yüksekliği (arena birimine oranla).
  double get row => big
      ? 0.065
      : lane > 0
      ? 0.042
      : 0.052;

  double opacity(double now) =>
      ((t0 + life - now) / fade).clamp(0.0, 1.0).toDouble();
}

/// Aynı kahramanda art arda çıkan yazılar üst üste binmesin: her yazı,
/// altına giren yenilerin satırı kadar yumuşakça yukarı itilir (arena
/// birimine oranla).
double floatLift(FloatText f, List<FloatText> all, double now) {
  var lift = 0.0;
  var after = false;
  for (final g in all) {
    if (identical(g, f)) {
      after = true;
      continue;
    }
    if (g.unitId != f.unitId) continue;
    final below = g.lane < f.lane || (g.lane == f.lane && after);
    final age = now - g.t0;
    if (!below || age < 0) continue;
    // Birlikte çıkanlar baştan ayrı durur; sonradan gelen eskisini iter.
    final enter = g.t0 <= f.t0 ? 1.0 : (age / 0.12).clamp(0.0, 1.0);
    lift += g.row * enter * g.opacity(now);
  }
  return lift;
}

class FxBanner {
  FxBanner(this.text, this.color, this.t0);

  final String text;
  final Color color;
  final double t0;

  static const life = 1.4;
}

/// Parçacık türü: çizim biçimini belirler.
enum PKind {
  /// Parlak nokta (kıvılcım, parıltı); toplamalı karışım, neon.
  spark,

  /// Kan damlası: koyu kırmızı, düz (parlamaz), yere düşer.
  blood,

  /// Alev dili: yukarı süzülür, sarıdan kırmızıya döner.
  flame,

  /// Zehir kabarcığı: halka biçimli, yükselir.
  bubble,

  /// Toz bulutu: büyüyüp söner.
  dust,

  /// Yerde genişleyen halka (şok dalgası).
  ring,

  /// Yukarı doğru ışık sütunu (iyileşme, evrim).
  pillar,
}

/// Arenada kısa ömürlü efekt parçacığı. Konum alan biriminde, kahramanın
/// ayak noktasına göre; [lift] gövde yüksekliğinin oranı (0 ayak, 1 baş).
class FxParticle {
  FxParticle({
    required this.kind,
    required this.base,
    required this.lift,
    required this.vel,
    required this.t0,
    required this.life,
    required this.size,
    required this.color,
    this.unitId,
    this.gravity = 0,
  });

  final PKind kind;
  final Offset base;
  final double lift;
  final Offset vel;
  final double gravity;
  final double t0;
  final double life;
  final double size;
  final Color color;

  /// Boyu ölçmek için kahraman (yoksa ortalama boy).
  final String? unitId;
}

/// Neon renkleri (Murat 21 Ara: iyileşme, zehir, yanmada hafif neon).
abstract final class FxColors {
  static const heal = Color(0xFF63FFA0);
  static const poison = Color(0xFF9DFF2E);
  static const fire = Color(0xFFFF7A1F);
  static const magic = Color(0xFFB46BFF);
  static const gold = Color(0xFFFFD36B);
  static const blood = Color(0xFFB0101A);
  static const curse = Color(0xFFB45CFF);
  static const shield = Color(0xFF5CC8FF);
  static const power = Color(0xFFFF5A3A);
}

class ArenaFx {
  /// [clock] verilirse zaman ondan okunur (kare kare inceleme için).
  ArenaFx(this._state, {double Function()? clock}) : _clock = clock {
    _sw.start();
  }

  final double Function()? _clock;

  final BattleState Function() _state;
  final _sw = Stopwatch();

  double get now => _clock?.call() ?? _sw.elapsedMicroseconds / 1e6;

  /// 3D savaşçılar; modeli olmayanlar kare sayfasıyla çizilir.
  final stage = ArenaStage();

  final units = <String, ViewUnit>{};
  final projectiles = <Projectile>[];
  final floats = <FloatText>[];
  final banners = <FxBanner>[];
  final particles = <FxParticle>[];
  final _rng = math.Random(7);

  /// Zehir veren Töz/mucize kimlikleri: zehir tıkırtısını tanımak için.
  final _poisonCauses = <String>{};

  // Ekran sarsıntısı ve ekran parlaması.
  double _shakeT0 = -10;
  double _shakeDur = 0;
  double _shakeAmp = 0;
  Color _flashColor = Colors.white;
  double _flashT0 = -10;
  double _flashDur = 0;
  double _flashAlpha = 0;

  /// Sarsıntı ofseti (alan birimi); ekran tümüyle bu kadar kayar.
  Offset shakeOffset(double now) {
    final t = now - _shakeT0;
    if (t < 0 || t > _shakeDur) return Offset.zero;
    final k = math.pow(1 - t / _shakeDur, 2).toDouble() * _shakeAmp;
    return Offset(
      math.sin(t * 71) * k + math.sin(t * 43 + 1.3) * k * 0.5,
      math.cos(t * 59) * k * 0.7,
    );
  }

  /// Ekranı kaplayan renkli parlama (rengi ve o anki opaklığı).
  (Color, double)? flashAt(double now) {
    final t = now - _flashT0;
    if (t < 0 || t > _flashDur) return null;
    final k = t < 0.04 ? t / 0.04 : 1 - (t - 0.04) / (_flashDur - 0.04);
    return (_flashColor, (_flashAlpha * k).clamp(0.0, 1.0));
  }

  void shake(double amp, double dur) {
    // Süren daha güçlü bir sarsıntıyı zayıfı ezmesin.
    final left = shakeOffset(now) == Offset.zero ? 0.0 : _shakeAmp;
    if (amp < left) return;
    _shakeT0 = now;
    _shakeDur = dur;
    _shakeAmp = amp;
  }

  void flash(Color c, double alpha, double dur) {
    _flashColor = c;
    _flashAlpha = alpha;
    _flashT0 = now;
    _flashDur = dur;
  }

  double _r(double a, double b) => a + _rng.nextDouble() * (b - a);

  /// Bir kahramanın gövdesinden saçılan parçacıklar.
  void burst(
    ViewUnit u,
    PKind kind,
    Color color, {
    int count = 10,
    double lift = 0.5,
    double speed = 0.25,
    double up = 0,
    double gravity = 0,
    double size = 0.012,
    double life = 0.6,
    Offset bias = Offset.zero,
    double spread = 1,
  }) {
    final base = u.pos(now);
    for (var i = 0; i < count; i++) {
      final a = _r(0, math.pi * 2);
      final v = _r(0.3, 1) * speed;
      particles.add(
        FxParticle(
          kind: kind,
          base: base + Offset(_r(-0.02, 0.02), _r(-0.01, 0.01)) * spread,
          lift: lift + _r(-0.15, 0.15) * spread,
          vel: Offset(math.cos(a) * v, math.sin(a) * v * 0.7 - up) + bias,
          gravity: gravity,
          t0: now + _r(0, 0.05),
          life: life * _r(0.7, 1.2),
          size: size * _r(0.6, 1.3),
          color: color,
          unitId: u.id,
        ),
      );
    }
  }

  void _ringAt(ViewUnit u, Color c, {double size = 0.18, double life = 0.5}) {
    particles.add(
      FxParticle(
        kind: PKind.ring,
        base: u.pos(now),
        lift: 0,
        vel: Offset.zero,
        t0: now,
        life: life,
        size: size,
        color: c,
        unitId: u.id,
      ),
    );
  }

  void _pillar(ViewUnit u, Color c, {double life = 0.9}) {
    particles.add(
      FxParticle(
        kind: PKind.pillar,
        base: u.pos(now),
        lift: 0,
        vel: Offset.zero,
        t0: now,
        life: life,
        size: 0.07,
        color: c,
        unitId: u.id,
      ),
    );
  }

  void _haptic(bool heavy) {
    if (kIsWeb) return;
    heavy ? HapticFeedback.heavyImpact() : HapticFeedback.lightImpact();
  }

  int _pending = 0;
  int _generation = 0;
  Future<void> _chain = Future.value();

  /// Kuyruk boşalınca (ekranı yenilemek için).
  VoidCallback? onIdle;

  /// Olay sahnede sırası gelince: savaş ekranı kural bildirimini
  /// (battle_cues.dart) tam o anda gösterir. Oynatmayı bekletmez.
  void Function(BattleEvent)? onCue;

  /// Kahramanın üstünde yükselen kısa ad (tekrarlanan bildirimler).
  void label(String unitId, String text, Color color) {
    if (units.containsKey(unitId)) {
      floats.add(FloatText(unitId, text, color, now, lane: 1));
    }
  }

  bool get busy => _pending > 0;

  /// Kuyruk boşalana dek bekler.
  Future<void> idle() async {
    while (busy) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
  }

  void reset() {
    _generation++;
    _pending = 0;
    _chain = Future.value();
    stage.clear();
    units.clear();
    projectiles.clear();
    floats.clear();
    banners.clear();
    particles.clear();
    sync();
  }

  void dispose() {
    _generation++;
    // Savaştan oynatma ortasında çıkılınca idle() sonsuza dek beklemesin.
    _pending = 0;
    stage.dispose();
  }

  /// Görünümü gerçek duruma eşitler (oynatma yokken).
  void sync() {
    final s = _state();
    final t = now;
    final seen = <String>{};
    for (final side in Side.values) {
      for (final u in s.sideOf(side).fieldWithFallen) {
        seen.add(u.id);
        final v = units[u.id];
        final dead = !u.isAlive;
        if (v == null) {
          final nv = ViewUnit(u, t);
          if (dead) _layFallen(nv, t);
          units[u.id] = nv;
        } else if (dead) {
          if (!v.fallen) _layFallen(v, t);
          v
            ..slot = u.slot ?? v.slot
            ..hp = 0;
        } else {
          v.fallen = false;
          if (v.motion == 'olum') v.setMotion('bekleme', t);
          if (v.opacity(t) < 1) v.fade(1, t, 0.2);
          v
            ..slot = u.slot ?? v.slot
            ..tier = u.tier
            ..hp = u.hp
            ..maxHp = u.maxHp;
        }
      }
    }
    units.removeWhere((id, _) => !seen.contains(id));
    final n = t;
    projectiles.removeWhere((p) => n - p.t0 > p.dur);
    floats.removeWhere((f) => n - f.t0 > FloatText.life);
    banners.removeWhere((b) => n - b.t0 > FxBanner.life);
    particles.removeWhere((p) => n - p.t0 > p.life);
  }

  /// Ömrü biten parçacıkları atar (her karede çağrılır).
  void prune() {
    final n = now;
    if (particles.length > 400) {
      particles.removeRange(0, particles.length - 400);
    }
    particles.removeWhere((p) => n - p.t0 > p.life);
  }

  /// Düşmüş kahramanı ölüm karesinin sonunda, biraz soluk yatırır.
  void _layFallen(ViewUnit v, double t) {
    v
      ..fallen = true
      ..hp = 0
      ..setMotion('olum', t - 60)
      ..fade(_fallenOpacity, t, 0);
  }

  static const _fallenOpacity = 0.7;

  /// Bir hamlenin olaylarını kuyruğa ekler.
  void play(List<BattleEvent> events) {
    final beats = _beats(events);
    if (beats.isEmpty) return;
    final gen = _generation;
    _pending++;
    _chain = _chain
        .then((_) async {
          for (final b in beats) {
            if (gen != _generation) return;
            try {
              await b();
            } catch (_) {
              // Görsel hata savaşı durdurmamalı.
            }
          }
        })
        .whenComplete(() {
          if (gen != _generation) return;
          _pending--;
          if (_pending == 0) {
            sync();
            onIdle?.call();
          }
        });
  }

  // -------------------------------------------------------------------
  // Olaylardan vuruşlar

  List<Future<void> Function()> _beats(List<BattleEvent> events) {
    final out = <Future<void> Function()>[];
    // Güçlü vuruş ve ağır darbe de saldıranın kendi vuruşudur.
    bool isStrike(DamageDealt d) =>
        d.cause == null ||
        d.cause == Battle.powerStrikeCause ||
        d.cause == Battle.heavyCause;
    bool isBurst(BattleEvent e) =>
        e is HpLost || e is UnitHealed || (e is DamageDealt && !isStrike(e));
    // Yakan Töz'ün kendi vuruşu, sonraki sıralarda işleyen yanığından ayrılır.
    final casts = <String>{};
    final strikes = Set<BattleEvent>.identity();
    for (final e in events) {
      if (e is TozUsed) casts.add(e.tozId);
      if (e is SiraStarted) casts.clear();
      if (e is DamageDealt && casts.contains(e.cause)) strikes.add(e);
    }
    var i = 0;
    while (i < events.length) {
      final e = events[i];
      if (e is DamageDealt && isStrike(e)) {
        out.add(() => _attack(e));
        i++;
      } else if (isBurst(e)) {
        final group = <BattleEvent>[];
        while (i < events.length && isBurst(events[i])) {
          group.add(events[i++]);
        }
        out.add(() => _burst(group, strikes));
      } else if (e is UnitDied) {
        final ids = <String>[];
        while (i < events.length && events[i] is UnitDied) {
          ids.add((events[i++] as UnitDied).unitId);
        }
        out.add(() => _die(ids));
      } else {
        i++;
        switch (e) {
          case RuleTriggered _ || BuffsWiped _ || HeavyBroken _:
            out.add(() async => onCue?.call(e));
          case TozUsed t:
            out.add(() async => onCue?.call(t));
            out.add(() => _cast(t));
          case MiracleCast m:
            out.add(() => _miracle(m));
            out.add(() async => onCue?.call(m));
          case UnitEvolved v:
            out.add(() => _evolve(v));
          case UnitDeployed d:
            out.add(() => _deploy(d));
          case UnitWithdrawn w:
            out.add(() => _withdraw(w.unitId));
          case SideRewound _:
            out.add(() async => sync());
          case UnitDisobeyed d:
            out.add(() async => onCue?.call(d));
            out.add(() => _disobey(d.unitId));
          case StatusApplied st:
            out.add(() => _status(st));
          default:
        }
      }
    }
    return out;
  }

  Future<void> _wait(double s) =>
      Future<void>.delayed(Duration(milliseconds: (s * 1000).round()));

  SpriteSheet? _sheet(ViewUnit u) => SpriteBank.get(u.heroId, u.tier, u.side);

  /// Süren bir 3D saldırıda yer alan savaşçılar yerlerine dönene dek bekler.
  Future<void> _free(Iterable<String> ids) async {
    for (final id in ids) {
      final s = _strikes[id];
      if (s != null) {
        await s.done.timeout(const Duration(seconds: 6), onTimeout: s.finish);
      }
    }
  }

  final _strikes = <String, Strike>{};

  /// 3D savaşçının saldırısı: vuruş değince hasar işler; kuyruk, saldıranın
  /// yerine dönmesini beklemeden sürer (aynı savaşçı yeniden gerekene dek).
  Future<void> _strike(ViewUnit a, ViewUnit t, DamageDealt d) async {
    final style = attackStyle(a.heroId);
    final strike = stage.strike(a, t, () {
      if (!d.miss) Sfx.instance.play(HeroSfx.attack(a.heroId));
      _hit(t, d, style, a);
    })!;
    _strikes[a.id] = _strikes[t.id] = strike;
    unawaited(
      strike.done.then((_) {
        _strikes.removeWhere((_, s) => identical(s, strike));
      }),
    );
    // Ekran arkada kalıp kareler durursa savaş takılmasın.
    await strike.hit.timeout(
      const Duration(seconds: 9),
      onTimeout: strike.finish,
    );
    await _wait(0.8);
  }

  Future<void> _attack(DamageDealt d) async {
    await _free([d.sourceId, d.targetId]);
    final a = units[d.sourceId];
    final t = units[d.targetId];
    if (a != null && d.cause != null) {
      final heavy = d.cause == Battle.heavyCause;
      floats.add(
        FloatText(
          a.id,
          heavy
              ? tx('AĞIR DARBE!', 'HEAVY BLOW!')
              : tx('GÜÇLÜ VURUŞ!', 'POWER STRIKE!'),
          heavy ? const Color(0xFFFF6A4A) : const Color(0xFFFFD27A),
          now,
        ),
      );
    }
    if (a == null || t == null) {
      if (t != null) _hit(t, d, AttackStyle.melee, null);
      return;
    }
    if (stage.actor(a) != null) return _strike(a, t, d);
    final sheet = _sheet(a);
    final style = attackStyle(a.heroId);
    final home = a.home;
    const run = 0.34;
    if (style == AttackStyle.melee) {
      a
        ..moveTo(Offset.lerp(t.home, home, 0.3)!, now, run)
        ..setMotion(sheet?.has('kosu') ?? false ? 'kosu' : 'bekleme', now);
      await _wait(run);
    }
    a.setMotion('saldiri', now);
    final fps = sheet?.fps ?? 12;
    final hitT = sheet == null
        ? 0.25
        : (sheet.motion('saldiri').hit ?? 6) / fps;
    final total = sheet == null ? 0.5 : sheet.duration('saldiri');
    await _wait(hitT);
    var spent = hitT;
    if (style != AttackStyle.melee) {
      final mouth = sheet?.motion('saldiri').mouth;
      const fly = 0.3;
      projectiles.add(
        Projectile(
          fromId: a.id,
          fromPx: mouth == null ? null : mouth - sheet!.ground,
          toId: t.id,
          t0: now,
          dur: fly,
          style: style,
        ),
      );
      // Çıkışta ağızda/elde kısa bir parlama.
      burst(
        a,
        PKind.spark,
        _styleColor(style),
        count: 6,
        lift: 0.6,
        speed: 0.12,
        size: 0.009,
        life: 0.3,
      );
      if (style == AttackStyle.fire) Sfx.instance.play(SfxSound.saldiriAtes);
      await _wait(fly);
      spent += fly;
    }
    if (!d.miss) Sfx.instance.play(HeroSfx.attack(a.heroId));
    _hit(t, d, style, a);
    await _wait(math.max(0.15, total - spent));
    if (style == AttackStyle.melee) {
      a
        ..moveTo(home, now, run * 0.85)
        ..setMotion(sheet?.has('kosu') ?? false ? 'kosu' : 'bekleme', now);
      await _wait(run * 0.85);
    }
    a.setMotion('bekleme', now);
    await _wait(0.12);
  }

  static Color _styleColor(AttackStyle s) => switch (s) {
    AttackStyle.fire => FxColors.fire,
    AttackStyle.magic => FxColors.magic,
    AttackStyle.rock => const Color(0xFFD9B98A),
    AttackStyle.melee => Colors.white,
  };

  /// Vuruşun görüntüsü ve sesi: parlama, yanıp sönme, geri itilme, kıvılcım,
  /// yakın dövüşte biraz kan, ateşte alev; kritikte ekran sarsılır.
  void _hit(ViewUnit t, DamageDealt d, AttackStyle style, ViewUnit? from) {
    if (d.miss) {
      Sfx.instance.play(SfxSound.iska);
      floats.add(FloatText(t.id, tx('ISKA', 'MISS'), Colors.white70, now));
      // Hedef kenara savrulmuş gibi hafifçe kayar.
      t.knock(const Offset(0.018, -0.006), now);
      return;
    }
    // Öfke körlüğü: oyuncunun elinde olmayan sapma, vuranın üstünde yazı.
    if (d.redirected && units.containsKey(d.sourceId)) {
      floats.add(
        FloatText(
          d.sourceId,
          tx('Gözü karardı!', 'Blind rage!'),
          Color(0xFFFF8A3D),
          now,
        ),
      );
    }
    t
      ..hp = math.max(0, t.hp - d.amount)
      ..hitT0 = now
      ..hitColor = style == AttackStyle.fire
          ? FxColors.fire
          : (style == AttackStyle.magic
                ? FxColors.magic
                : const Color(0xFFFF3B2F))
      ..setMotion('darbe', now);
    final dir = from == null ? const Offset(0.7, -0.4) : t.home - from.home;
    final len = dir.distance == 0 ? 1.0 : dir.distance;
    final push = d.crit ? 0.035 : 0.018;
    t.knock(dir / len * push, now);
    Sfx.instance.play(d.crit ? SfxSound.vurusKritik : SfxSound.vurus);

    // Çarpma kıvılcımları (saldırı türünün renginde).
    final sparkColor = switch (style) {
      AttackStyle.melee => const Color(0xFFFFE3B0),
      _ => _styleColor(style),
    };
    burst(
      t,
      PKind.spark,
      sparkColor,
      count: d.crit ? 18 : 10,
      speed: d.crit ? 0.45 : 0.3,
      size: 0.01,
      life: 0.45,
      bias: dir / len * 0.15,
    );
    if (style == AttackStyle.melee || style == AttackStyle.rock) {
      // Hafif kan: birkaç damla, yere düşer (Murat 21 Ara: "belki biraz kan").
      burst(
        t,
        PKind.blood,
        FxColors.blood,
        count: d.crit ? 9 : 5,
        lift: 0.55,
        speed: 0.22,
        up: 0.18,
        gravity: 1.4,
        size: 0.008,
        life: 0.8,
        bias: dir / len * 0.12,
      );
      if (style == AttackStyle.melee) Sfx.instance.play(SfxSound.kan);
    }
    if (style == AttackStyle.rock) {
      burst(
        t,
        PKind.dust,
        const Color(0xFF8A7458),
        count: 5,
        lift: 0.4,
        speed: 0.08,
        size: 0.03,
        life: 0.7,
      );
    }
    if (style == AttackStyle.fire) _ignite(t);
    if (style == AttackStyle.magic) {
      _ringAt(t, FxColors.magic, size: 0.14, life: 0.4);
      t.flashGlow(FxColors.magic, now, 0.5);
    }
    if (d.crit) {
      shake(0.022, 0.35);
      flash(Colors.white, 0.18, 0.18);
      _haptic(true);
    } else {
      final strong = d.cause != null;
      shake(strong ? 0.018 : 0.008, strong ? 0.32 : 0.2);
      _haptic(strong);
    }
    floats.add(
      FloatText(
        t.id,
        '−${kamNum(d.amount)}${d.crit ? '!${critTimes(d.critPercent)}' : ''}',
        d.crit ? const Color(0xFFFFB13B) : const Color(0xFFFF5A4A),
        now,
        big: d.crit,
      ),
    );
  }

  /// Ateşle vurulan kahraman bir süre yanar: alev dilleri ve turuncu neon.
  void _ignite(ViewUnit t) {
    // Vuruş ve hemen ardından konan yanık sesi üst üste çalmasın.
    if (now > t.burnUntil - 1.6) Sfx.instance.play(SfxSound.yanma);
    t
      ..burnUntil = now + 2.2
      ..flashGlow(FxColors.fire, now, 0.7);
    burst(
      t,
      PKind.flame,
      FxColors.fire,
      count: 14,
      lift: 0.35,
      speed: 0.08,
      up: 0.25,
      size: 0.018,
      life: 0.7,
      spread: 1.6,
    );
  }

  bool _isPoison(DamageDealt d) {
    final c = d.cause;
    if (c == null) return false;
    if (_poisonCauses.contains(c)) return true;
    final real = _state().unitById(d.targetId);
    return real?.statuses.any(
          (s) => s.kind == StatusKind.poison && s.source == c,
        ) ??
        false;
  }

  bool _isFire(DamageDealt d) {
    final src = units[d.sourceId];
    return src != null &&
        src.id != d.targetId &&
        attackStyle(src.heroId) == AttackStyle.fire;
  }

  Future<void> _burst(List<BattleEvent> group, Set<BattleEvent> strikes) async {
    SfxSound? sound;
    var healed = false;
    var poisoned = false;
    for (final e in group) {
      switch (e) {
        case DamageDealt d:
          final t = units[d.targetId];
          if (t == null) continue;
          final strike = strikes.contains(d);
          if (!d.miss && !strike && isBurn(StatusKind.poison, d.cause)) {
            // Yanık işledi: alev, turuncu neon ve sayı.
            t
              ..hp = math.max(0, t.hp - d.amount)
              ..hitT0 = now
              ..hitColor = FxColors.fire
              ..setMotion('darbe', now);
            _ignite(t);
            floats.add(
              FloatText(t.id, '−${kamNum(d.amount)}', FxColors.fire, now),
            );
            continue;
          }
          if (!d.miss && !strike && _isPoison(d)) {
            // Zehir tıkırtısı: yeşil kabarcıklar ve neon.
            poisoned = true;
            t
              ..hp = math.max(0, t.hp - d.amount)
              ..hitT0 = now
              ..hitColor = FxColors.poison
              ..setMotion('darbe', now)
              ..flashGlow(FxColors.poison, now, 0.8);
            burst(
              t,
              PKind.bubble,
              FxColors.poison,
              count: 9,
              lift: 0.3,
              speed: 0.06,
              up: 0.22,
              size: 0.012,
              life: 0.9,
              spread: 1.5,
            );
            floats.add(
              FloatText(t.id, '−${kamNum(d.amount)}', FxColors.poison, now),
            );
            continue;
          }
          final src = units[d.sourceId];
          final style = _isFire(d)
              ? AttackStyle.fire
              : (src == null ? AttackStyle.magic : attackStyle(src.heroId));
          _hit(
            t,
            d,
            style == AttackStyle.melee ? AttackStyle.magic : style,
            src,
          );
          if (!d.miss) {
            sound ??= SfxSound.darbe;
            if (style != AttackStyle.fire) {
              t.flashGlow(const Color(0xFFB57BFF), now, 0.5);
            }
          }
        case HpLost h:
          final t = units[h.unitId];
          if (t == null) continue;
          t
            ..hp = math.max(0, t.hp - h.amount)
            ..hitT0 = now
            ..hitColor = FxColors.blood
            ..setMotion('darbe', now);
          burst(
            t,
            PKind.blood,
            FxColors.blood,
            count: 4,
            lift: 0.5,
            speed: 0.15,
            up: 0.15,
            gravity: 1.4,
            size: 0.008,
            life: 0.8,
          );
          floats.add(
            FloatText(
              t.id,
              '−${kamNum(h.amount)}',
              const Color(0xFFFF5A4A),
              now,
            ),
          );
          sound ??= SfxSound.vurus;
        case UnitHealed h:
          final t = units[h.unitId];
          if (t == null) continue;
          healed = true;
          t
            ..hp = math.min(t.maxHp, t.hp + h.amount)
            ..flashGlow(FxColors.heal, now, 0.9);
          _pillar(t, FxColors.heal);
          burst(
            t,
            PKind.spark,
            FxColors.heal,
            count: 12,
            lift: 0.15,
            speed: 0.05,
            up: 0.3,
            size: 0.009,
            life: 1.0,
            spread: 2,
          );
          floats.add(
            FloatText(t.id, '+${kamNum(h.amount)}', FxColors.heal, now),
          );
        default:
      }
    }
    if (sound != null) Sfx.instance.play(sound);
    if (poisoned) Sfx.instance.play(SfxSound.zehir);
    if (healed) Sfx.instance.play(SfxSound.iyilesme);
    await _wait(0.6);
  }

  /// Etki konuldu: yanık alev, zehir yeşil, olumsuzlar mor, olumlular mavi bir dalga.
  Future<void> _status(StatusApplied st) async {
    final u = units[st.unitId];
    final burn = isBurn(st.kind, st.source);
    if (st.kind == StatusKind.poison && !burn) _poisonCauses.add(st.source);
    if (u == null) return;
    final Color c;
    switch (st.kind) {
      case _ when burn:
        c = FxColors.fire;
        _ignite(u);
      case StatusKind.poison:
        c = FxColors.poison;
        Sfx.instance.play(SfxSound.zehir);
        burst(
          u,
          PKind.bubble,
          c,
          count: 8,
          lift: 0.4,
          speed: 0.07,
          up: 0.2,
          size: 0.012,
          life: 0.9,
          spread: 1.5,
        );
      case StatusKind.regen:
        c = FxColors.heal;
      case _ when statusIsBad(st.kind):
        c = FxColors.curse;
      default:
        c = FxColors.shield;
    }
    u.flashGlow(c, now, 0.6);
    _ringAt(u, c, size: 0.16, life: 0.5);
    label(st.unitId, statusName(st.kind, source: st.source), c);
    await _wait(0.12);
  }

  Future<void> _cast(TozUsed t) async {
    await _free([t.unitId]);
    final u = units[t.unitId];
    Sfx.instance.play(SfxSound.toz);
    final extra = HeroSfx.toz(t.tozId);
    if (extra != null) Sfx.instance.play(extra);
    if (u == null) return;
    u
      ..setMotion('saldiri', now)
      ..flashGlow(FxColors.gold, now, 0.9);
    // Töz: altın halka ve yükselen parıltılar.
    _ringAt(u, FxColors.gold, size: 0.22, life: 0.6);
    burst(
      u,
      PKind.spark,
      FxColors.gold,
      count: 16,
      lift: 0.2,
      speed: 0.12,
      up: 0.3,
      size: 0.009,
      life: 0.9,
      spread: 2,
    );
    floats.add(FloatText(u.id, tozName(t.tozId), FxColors.gold, now));
    final model = stage.actor(u);
    final s = model == null ? _sheet(u) : null;
    await _wait(
      model != null
          ? math.min(1.2, model.spec.hitAt)
          : (s == null ? 0.5 : (s.motion('saldiri').hit ?? 8) / s.fps),
    );
  }

  /// Uyumu düşük kahraman emri dinlemedi: başını çevirir, yazı çıkar.
  Future<void> _disobey(String id) async {
    final u = units[id];
    if (u == null) return;
    u.flashGlow(const Color(0xFF8A8A8A), now, 0.6);
    floats.add(
      FloatText(u.id, tx('Dinlemedi!', 'Disobeyed!'), Color(0xFFB0A89A), now),
    );
    await _wait(0.6);
  }

  Future<void> _miracle(MiracleCast m) async {
    Sfx.instance.play(m.wasSealed ? SfxSound.toz : SfxSound.guc);
    banners.add(
      FxBanner(
        m.wasSealed
            ? tx(
                '${miracleName(m.miracle)} — mühre çarptı',
                '${miracleName(m.miracle)} — hit the seal',
              )
            : miracleName(m.miracle),
        m.wasSealed ? Colors.white60 : const Color(0xFFF0C674),
        now,
      ),
    );
    if (!m.wasSealed) {
      // Gökten inen ışık: ekran altın parlar, sahadakilerin üstüne parıltı yağar.
      flash(const Color(0xFFFFE6A0), 0.35, 0.6);
      shake(0.012, 0.4);
      _haptic(true);
      for (final u in units.values) {
        if (u.fallen) continue;
        burst(
          u,
          PKind.spark,
          FxColors.gold,
          count: 6,
          lift: 1.2,
          speed: 0.05,
          up: -0.25,
          size: 0.008,
          life: 0.9,
          spread: 2,
        );
      }
    }
    await _wait(0.9);
  }

  Future<void> _die(List<String> ids) async {
    await _free(ids);
    var longest = 0.0;
    for (final id in ids) {
      final u = units[id];
      if (u == null) continue;
      u.setMotion('olum', now);
      final model = stage.actor(u);
      final s = model == null ? _sheet(u) : null;
      longest = math.max(
        longest,
        // Uzun düşüşün sonu savaş sürerken oynar.
        model != null
            ? math.min(2.4, model.duration('olum'))
            : (s?.has('olum') ?? false ? s!.duration('olum') : 0.6),
      );
    }
    if (ids.any(units.containsKey)) {
      Sfx.instance.play(SfxSound.olum);
      flash(const Color(0xFF8B0000), 0.22, 0.45);
    }
    // Yere çarptığı an: toz bulutu ve sarsıntı.
    await _wait(longest * 0.45);
    for (final id in ids) {
      final u = units[id];
      if (u == null) continue;
      burst(
        u,
        PKind.dust,
        const Color(0xFF7A6A55),
        count: 10,
        lift: 0.05,
        speed: 0.18,
        size: 0.04,
        life: 0.9,
        spread: 2,
      );
      _ringAt(u, const Color(0xFFBFA77A), size: 0.2, life: 0.45);
    }
    if (ids.any(units.containsKey)) {
      shake(0.018, 0.35);
      _haptic(true);
    }
    // Ölen sahadan çıkmaz: yerine biri sürülene dek düşmüş olarak yatar
    // (Murat 20 Ara).
    await _wait(longest * 0.3);
    for (final id in ids) {
      final u = units[id];
      if (u == null) continue;
      u
        ..fallen = true
        ..hp = 0
        ..fade(_fallenOpacity, now, longest * 0.3);
    }
    await _wait(longest * 0.3);
  }

  Future<void> _evolve(UnitEvolved e) async {
    await _free([e.unitId]);
    final u = units[e.unitId];
    Sfx.instance.play(SfxSound.guc);
    if (u == null) return;
    stage.preload(u.heroId, e.tier);
    u.flashGlow(const Color(0xFFFFE08A), now, 1.1);
    _pillar(u, const Color(0xFFFFE08A), life: 1.1);
    burst(
      u,
      PKind.spark,
      const Color(0xFFFFE08A),
      count: 20,
      lift: 0.1,
      speed: 0.1,
      up: 0.4,
      size: 0.01,
      life: 1.0,
      spread: 2,
    );
    await _wait(0.3);
    u.tier = e.tier;
    _ringAt(u, const Color(0xFFFFE08A), size: 0.3, life: 0.6);
    flash(const Color(0xFFFFF2C0), 0.25, 0.35);
    shake(0.012, 0.3);
    _haptic(true);
    final real = _state().unitById(e.unitId);
    if (real != null) {
      u
        ..maxHp = real.maxHp
        ..hp = real.hp;
    }
    floats.add(
      FloatText(
        u.id,
        tx(
          'Evrim ${tierRoman[e.tier - 1]}',
          'Evolved ${tierRoman[e.tier - 1]}',
        ),
        const Color(0xFFFFE08A),
        now,
        big: true,
      ),
    );
    await _wait(0.6);
  }

  Future<void> _deploy(UnitDeployed d) async {
    final real = _state().unitById(d.unitId);
    if (real == null) return;
    // Yuvadaki düşmüş kalkar.
    final gone = [
      for (final v in units.values)
        if (v.fallen && v.side == real.side && v.slot == d.slot) v,
    ];
    for (final v in gone) {
      v.fade(0, now, 0.3);
    }
    if (gone.isNotEmpty) await _wait(0.3);
    for (final v in gone) {
      units.remove(v.id);
    }
    final u = ViewUnit(real, now)..slot = d.slot;
    units[u.id] = u;
    u.fade(0, now, 0);
    u.fade(1, now, 0.4);
    _ringAt(u, teamColor(u.team), size: 0.2, life: 0.5);
    burst(
      u,
      PKind.dust,
      const Color(0xFF8A7458),
      count: 6,
      lift: 0.05,
      speed: 0.12,
      size: 0.03,
      life: 0.7,
      spread: 2,
    );
    final voice = HeroSfx.deploy(u.heroId);
    if (voice != null) Sfx.instance.play(voice);
    await _wait(0.45);
  }

  Future<void> _withdraw(String id) async {
    await _free([id]);
    final u = units[id];
    if (u == null) return;
    u.fade(0, now, 0.35);
    await _wait(0.35);
    units.remove(id);
  }
}
