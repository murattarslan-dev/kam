/// Motor test ekranı için 18 kahraman.
///
/// Takım ve element kararları kesin. Rol, stat ve Töz'ler (Bozkurt'un pasifi
/// dışında) GEÇİCİDİR: kahramanlar tasarlandıkça engine Roster'a taşınır ve
/// buradaki yer tutucular silinir.
library;

import 'package:kam_engine/kam_engine.dart';

class SandboxHero {
  const SandboxHero(this.name, this.def, {this.placeholder = true});

  final String name;
  final HeroDef def;

  /// Rol/stat/Töz geçici mi?
  final bool placeholder;
}

/// Bozkurt: kiti tamam (pasif Dişine Kan Değen, Töz'ler Uluma ve Börü
/// Yüreği), doğrudan motorun Roster'ından.
const _bozkurt = Roster.bozkurt;

final List<SandboxHero> sandboxHeroes = [
  // Yer
  SandboxHero('Bozkurt', _bozkurt, placeholder: false),
  SandboxHero('Tepegöz', Roster.tepegoz, placeholder: false),
  SandboxHero('Dağ Hanı', Roster.dagHani, placeholder: false),
  SandboxHero('Şahmeran', Roster.sahmeran, placeholder: false),
  SandboxHero('Arçura', Roster.arcura, placeholder: false),
  SandboxHero('Bayanay', Roster.bayanay, placeholder: false),
  // Gök
  SandboxHero('Merküt', Roster.merkut, placeholder: false),
  SandboxHero('Tulpar', Roster.tulpar, placeholder: false),
  SandboxHero('Hüma', Roster.huma, placeholder: false),
  SandboxHero('Abra', Roster.abra, placeholder: false),
  SandboxHero('Talay Han', Roster.talayHan, placeholder: false),
  SandboxHero('Yutpa', Roster.yutpa, placeholder: false),
  // Yeraltı
  SandboxHero('Yelbegen', Roster.yelbegen, placeholder: false),
  SandboxHero('Semruk', Roster.semruk, placeholder: false),
  SandboxHero('Yalçuk', Roster.yalcuk, placeholder: false),
  SandboxHero('Al Karısı', Roster.alKarisi, placeholder: false),
  SandboxHero('Itbarak', Roster.itbarak, placeholder: false),
  SandboxHero('Kambar', Roster.kambar, placeholder: false),
];

final Map<String, SandboxHero> heroById = {
  for (final h in sandboxHeroes) h.def.id: h,
};

/// Test ekranında düzenlenen şablonlar (yalnız uygulama açıkken saklanır).
final Map<String, HeroDef> heroDefOverrides = {};

/// Kahramanın şu anki şablonu: düzenlendiyse düzenlenmiş hali.
HeroDef currentDef(String id) => heroDefOverrides[id] ?? heroById[id]!.def;
