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

import 'package:flutter/material.dart';
import 'package:kam_engine/kam_engine.dart';

import '../../app/audio/hero_sfx.dart';
import '../../app/audio/sfx.dart';
import '../../app/theme.dart';
import '../texts.dart';
import 'sprites.dart';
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

  /// Son darbe anı (beyaz parlama için).
  double hitT0 = -10;

  Offset get home => boss ? bossPos(side) : slotPos(side, slot);

  void setMotion(String m, double now) {
    motion = m;
    motionT0 = now;
  }

  void moveTo(Offset to, double now, double dur) {
    _from = pos(now);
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

  Offset pos(double now) {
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
  FloatText(this.unitId, this.text, this.color, this.t0, {this.big = false});

  final String unitId;
  final String text;
  final Color color;
  final double t0;
  final bool big;

  static const life = 1.1;
}

class FxBanner {
  FxBanner(this.text, this.color, this.t0);

  final String text;
  final Color color;
  final double t0;

  static const life = 1.4;
}

class ArenaFx {
  ArenaFx(this._state) {
    _sw.start();
  }

  final BattleState Function() _state;
  final _sw = Stopwatch();

  double get now => _sw.elapsedMicroseconds / 1e6;

  final units = <String, ViewUnit>{};
  final projectiles = <Projectile>[];
  final floats = <FloatText>[];
  final banners = <FxBanner>[];

  int _pending = 0;
  int _generation = 0;
  Future<void> _chain = Future.value();

  /// Kuyruk boşalınca (ekranı yenilemek için).
  VoidCallback? onIdle;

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
    units.clear();
    projectiles.clear();
    floats.clear();
    banners.clear();
    sync();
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
    bool isBurst(BattleEvent e) =>
        e is HpLost || e is UnitHealed || (e is DamageDealt && e.cause != null);
    var i = 0;
    while (i < events.length) {
      final e = events[i];
      if (e is DamageDealt && e.cause == null) {
        out.add(() => _attack(e));
        i++;
      } else if (isBurst(e)) {
        final group = <BattleEvent>[];
        while (i < events.length && isBurst(events[i])) {
          group.add(events[i++]);
        }
        out.add(() => _burst(group));
      } else if (e is UnitDied) {
        final ids = <String>[];
        while (i < events.length && events[i] is UnitDied) {
          ids.add((events[i++] as UnitDied).unitId);
        }
        out.add(() => _die(ids));
      } else {
        i++;
        switch (e) {
          case TozUsed t:
            out.add(() => _cast(t));
          case MiracleCast m:
            out.add(() => _miracle(m));
          case UnitEvolved v:
            out.add(() => _evolve(v));
          case UnitDeployed d:
            out.add(() => _deploy(d));
          case UnitWithdrawn w:
            out.add(() => _withdraw(w.unitId));
          case SideRewound _:
            out.add(() async => sync());
          case UnitDisobeyed d:
            out.add(() => _disobey(d.unitId));
          default:
        }
      }
    }
    return out;
  }

  Future<void> _wait(double s) =>
      Future<void>.delayed(Duration(milliseconds: (s * 1000).round()));

  SpriteSheet? _sheet(ViewUnit u) => SpriteBank.get(u.heroId, u.tier, u.side);

  Future<void> _attack(DamageDealt d) async {
    final a = units[d.sourceId];
    final t = units[d.targetId];
    if (a == null || t == null) {
      if (t != null) _hit(t, d);
      return;
    }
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
      if (style == AttackStyle.fire) Sfx.instance.play(SfxSound.saldiriAtes);
      await _wait(fly);
      spent += fly;
    }
    if (!d.miss) Sfx.instance.play(HeroSfx.attack(a.heroId));
    _hit(t, d);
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

  void _hit(ViewUnit t, DamageDealt d) {
    if (d.miss) {
      floats.add(FloatText(t.id, tx('ISKA', 'MISS'), Colors.white70, now));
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
      ..setMotion('darbe', now);
    floats.add(
      FloatText(
        t.id,
        '−${kamNum(d.amount)}${d.crit ? '!' : ''}',
        d.crit ? const Color(0xFFFFB13B) : const Color(0xFFFF5A4A),
        now,
        big: d.crit,
      ),
    );
  }

  Future<void> _burst(List<BattleEvent> group) async {
    var sound = false;
    for (final e in group) {
      switch (e) {
        case DamageDealt d:
          final t = units[d.targetId];
          if (t == null) continue;
          _hit(t, d);
          if (!d.miss) {
            sound = true;
            t.flashGlow(const Color(0xFFB57BFF), now, 0.5);
          }
        case HpLost h:
          final t = units[h.unitId];
          if (t == null) continue;
          t
            ..hp = math.max(0, t.hp - h.amount)
            ..hitT0 = now
            ..setMotion('darbe', now);
          floats.add(
            FloatText(
              t.id,
              '−${kamNum(h.amount)}',
              const Color(0xFFFF5A4A),
              now,
            ),
          );
          sound = true;
        case UnitHealed h:
          final t = units[h.unitId];
          if (t == null) continue;
          t
            ..hp = math.min(t.maxHp, t.hp + h.amount)
            ..flashGlow(const Color(0xFF7CFF9B), now, 0.6);
          floats.add(
            FloatText(
              t.id,
              '+${kamNum(h.amount)}',
              const Color(0xFF7CFF9B),
              now,
            ),
          );
        default:
      }
    }
    if (sound) Sfx.instance.play(SfxSound.darbe);
    await _wait(0.6);
  }

  Future<void> _cast(TozUsed t) async {
    final u = units[t.unitId];
    Sfx.instance.play(SfxSound.toz);
    final extra = HeroSfx.toz(t.tozId);
    if (extra != null) Sfx.instance.play(extra);
    if (u == null) return;
    u
      ..setMotion('saldiri', now)
      ..flashGlow(const Color(0xFFFFD36B), now, 0.8);
    floats.add(FloatText(u.id, tozName(t.tozId), const Color(0xFFFFD36B), now));
    final s = _sheet(u);
    await _wait(s == null ? 0.5 : (s.motion('saldiri').hit ?? 8) / s.fps);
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
    Sfx.instance.play(SfxSound.toz);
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
    await _wait(0.9);
  }

  Future<void> _die(List<String> ids) async {
    var longest = 0.0;
    for (final id in ids) {
      final u = units[id];
      if (u == null) continue;
      u.setMotion('olum', now);
      final s = _sheet(u);
      longest = math.max(
        longest,
        s?.has('olum') ?? false ? s!.duration('olum') : 0.6,
      );
    }
    // Ölen sahadan çıkmaz: yerine biri sürülene dek düşmüş olarak yatar
    // (Murat 20 Ara).
    await _wait(longest * 0.75);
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
    final u = units[e.unitId];
    Sfx.instance.play(SfxSound.toz);
    if (u == null) return;
    u.flashGlow(const Color(0xFFFFE08A), now, 0.9);
    await _wait(0.3);
    u.tier = e.tier;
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
    final voice = HeroSfx.deploy(u.heroId);
    if (voice != null) Sfx.instance.play(voice);
    await _wait(0.45);
  }

  Future<void> _withdraw(String id) async {
    final u = units[id];
    if (u == null) return;
    u.fade(0, now, 0.35);
    await _wait(0.35);
    units.remove(id);
  }
}
