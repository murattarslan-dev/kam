import 'package:flutter/material.dart';

import '../l10n/tx.dart';

/// Boy sancakları (Murat 20 Ara): kahraman portreleri yerine 24 Oğuz
/// boyunun sancağı. Kumaşın rengi boyun soyundan geldiği
/// handan (Gün, Ay, Yıldız, Gök, Dağ, Deniz), ortasında boyun tamgası.
/// Tamgalar Divânu Lügati't-Türk tablosuna göre (Murat'ın onayladığı taslak
/// v2: /mnt/project-files/ui/v3/boy/sancak_taslak_v2.png). obalar.banner bu
/// listedeki kimliği tutar; eski kayıtlarda kahraman kimliği olabilir, onlar
/// [boySancakOf] ile sabit bir sancağa düşer.
enum BoyHan {
  gun,
  ay,
  yildiz,
  gok,
  dag,
  deniz;

  String get label => switch (this) {
    gun => tx('Gün Han soyu', 'Line of Gün Khan'),
    ay => tx('Ay Han soyu', 'Line of Ay Khan'),
    yildiz => tx('Yıldız Han soyu', 'Line of Yıldız Khan'),
    gok => tx('Gök Han soyu', 'Line of Gök Khan'),
    dag => tx('Dağ Han soyu', 'Line of Dağ Khan'),
    deniz => tx('Deniz Han soyu', 'Line of Deniz Khan'),
  };
}

@immutable
class BoySancak {
  const BoySancak(this.id, this.name, this.han);

  /// obalar.banner değeri (yalnız Latin harf, sunucu kuralı).
  final String id;

  /// Boyun adı (özel ad, çevrilmez).
  final String name;
  final BoyHan han;
}

const List<BoySancak> boySancaklari = [
  BoySancak('kayi', 'Kayı', BoyHan.gun),
  BoySancak('bayat', 'Bayat', BoyHan.gun),
  BoySancak('alkaevli', 'Alkaevli', BoyHan.gun),
  BoySancak('karaevli', 'Karaevli', BoyHan.gun),
  BoySancak('yazir', 'Yazır', BoyHan.ay),
  BoySancak('doger', 'Döğer', BoyHan.ay),
  BoySancak('dodurga', 'Dodurga', BoyHan.ay),
  BoySancak('yaparli', 'Yaparlı', BoyHan.ay),
  BoySancak('avsar', 'Avşar', BoyHan.yildiz),
  BoySancak('kizik', 'Kızık', BoyHan.yildiz),
  BoySancak('begdili', 'Beğdili', BoyHan.yildiz),
  BoySancak('karkin', 'Karkın', BoyHan.yildiz),
  BoySancak('bayindir', 'Bayındır', BoyHan.gok),
  BoySancak('pecenek', 'Peçenek', BoyHan.gok),
  BoySancak('cavuldur', 'Çavuldur', BoyHan.gok),
  BoySancak('cepni', 'Çepni', BoyHan.gok),
  BoySancak('salur', 'Salur', BoyHan.dag),
  BoySancak('eymur', 'Eymür', BoyHan.dag),
  BoySancak('alayundlu', 'Alayundlu', BoyHan.dag),
  BoySancak('uregir', 'Üregir', BoyHan.dag),
  BoySancak('igdir', 'Iğdır', BoyHan.deniz),
  BoySancak('bugduz', 'Büğdüz', BoyHan.deniz),
  BoySancak('yiva', 'Yıva', BoyHan.deniz),
  BoySancak('kinik', 'Kınık', BoyHan.deniz),
];

/// Kimliğe göre sancak; bilinmeyen (eski kahraman kimliği) sabit birine
/// düşer.
BoySancak boySancakOf(String id) {
  for (final s in boySancaklari) {
    if (s.id == id) return s;
  }
  final h = id.codeUnits.fold<int>(0, (a, c) => (a * 31 + c) & 0x7fffffff);
  return boySancaklari[h % boySancaklari.length];
}

/// Sancak görseli (Murat 29 Ara, onaylı tasarım): kilim kenarlı asılı kumaş,
/// üstünde boyun işlenmiş tamgası. [size] yüksekliktir; genişlik 0,68 katı.
class BoySancakView extends StatelessWidget {
  const BoySancakView(this.sancak, {super.key, this.size = 48});

  final BoySancak sancak;
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/ui/look/banner_${sancak.id}.webp',
    width: size * 0.68,
    height: size,
    semanticLabel: sancak.name,
  );
}
