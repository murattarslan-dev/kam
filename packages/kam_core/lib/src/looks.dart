/// Görünüş: avatar çerçeveleri ve unvan plakaları (Murat 29 Ara, tasarımlar
/// onaylı). Savaşa etkisi yok. Kristalle alınır; bazıları yalnız etkinlikte
/// kazanılır. Sahiplik ve takılan görünüş PlayerData.looks'ta; herkesin
/// görmesi için sunucu takılanı profiles.frame / profiles.title'a yazar.
library;

enum LookKind { frame, title }

class Look {
  const Look(this.kind, this.name, {this.price = 0, this.event});

  final LookKind kind;

  /// Görselin adı (assets/ui/look/`frame_geyik`.webp).
  final String name;

  /// Kristal bedeli; 0: satılmaz.
  final int price;

  /// Kazanıldığı etkinlik; null: kristalle alınır.
  final String? event;

  String get id => '${kind.name}_$name';
}

const _framePrice = 80;
const _titlePrice = 60;

const looks = <Look>[
  Look(LookKind.frame, 'geyik', price: _framePrice),
  Look(LookKind.frame, 'davul', price: _framePrice),
  Look(LookKind.frame, 'kece', price: _framePrice),
  Look(LookKind.frame, 'ejder', price: _framePrice),
  Look(LookKind.frame, 'tuy', price: _framePrice),
  Look(LookKind.frame, 'ayaz', price: _framePrice),
  Look(LookKind.frame, 'tamag', event: 'erlik'),
  Look(LookKind.frame, 'agac', event: 'hidirellez'),
  Look(LookKind.title, 'kurt', price: _titlePrice),
  Look(LookKind.title, 'altin', price: _titlePrice),
  Look(LookKind.title, 'kilim', price: _titlePrice),
  Look(LookKind.title, 'kemik', price: _titlePrice),
  Look(LookKind.title, 'demir', price: _titlePrice),
  Look(LookKind.title, 'tuy', price: _titlePrice),
];

final lookById = {for (final l in looks) l.id: l};
