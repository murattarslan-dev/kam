/// Savaşta kahraman sözlerini olaylardan seçer (lib/app/heroes/hero_lines.dart).
library;

import 'package:kam_engine/kam_engine.dart';

import '../../app/heroes/hero_lines.dart';

/// Ekranda duran söz balonu.
class Speech {
  const Speech(this.unitId, this.text, this.shownAt);

  final String unitId;
  final String text;

  /// Saniye (savaş saatine göre).
  final double shownAt;
}

class SpeechDirector {
  /// Balonun ekranda kalma süresi (sn).
  static const duration = 2.8;

  /// Bir kahraman en fazla bu kadar sırada bir konuşur (ölüm sözü hariç).
  static const cooldownSira = 3;

  Speech? current;
  final _lastSira = <String, int>{};
  final _usedEncounters = <String>{};

  void reset() {
    current = null;
    _lastSira.clear();
    _usedEncounters.clear();
  }

  bool showing(double now) =>
      current != null && now - current!.shownAt < duration;

  /// Olaylardan bir söz seçer; seçtiyse true.
  bool onEvents(
    BattleState s,
    List<BattleEvent> events, {
    required double now,
    required String languageCode,
  }) {
    String? heroOf(String unitId) => s.unitById(unitId)?.def.id;

    // Ölüm sözü öncelikli: balon doluysa da onun yerine geçer.
    for (final e in events) {
      if (e is UnitDied && !e.sacrificed) {
        final line = heroLines[heroOf(e.unitId)]?.death;
        if (line != null) {
          _say(e.unitId, line, s, now, languageCode);
          return true;
        }
      }
    }
    if (showing(now)) return false;

    bool ready(String unitId) {
      final last = _lastSira[unitId];
      return last == null || s.sira - last >= cooldownSira;
    }

    for (final e in events) {
      switch (e) {
        case UnitDeployed d:
          final line = heroLines[heroOf(d.unitId)]?.entry;
          if (line != null && ready(d.unitId)) {
            _say(d.unitId, line, s, now, languageCode);
            return true;
          }
        case DamageDealt d when !d.miss:
          final src = s.unitById(d.sourceId);
          final dst = s.unitById(d.targetId);
          if (src == null || dst == null || src.side == dst.side) continue;
          final key = '${d.sourceId}>${dst.def.id}';
          final enc = heroLines[src.def.id]?.encounters[dst.def.id];
          if (enc != null &&
              !_usedEncounters.contains(key) &&
              ready(d.sourceId)) {
            _usedEncounters.add(key);
            _say(d.sourceId, enc, s, now, languageCode);
            return true;
          }
          if (d.crit) {
            final dealt = heroLines[src.def.id]?.critDealt;
            if (dealt != null && ready(d.sourceId)) {
              _say(d.sourceId, dealt, s, now, languageCode);
              return true;
            }
            final taken = heroLines[dst.def.id]?.critTaken;
            if (taken != null && dst.isAlive && ready(d.targetId)) {
              _say(d.targetId, taken, s, now, languageCode);
              return true;
            }
          }
        default:
          break;
      }
    }
    return false;
  }

  void _say(String unitId, Line line, BattleState s, double now, String lang) {
    current = Speech(unitId, line.of(lang), now);
    _lastSira[unitId] = s.sira;
  }
}
