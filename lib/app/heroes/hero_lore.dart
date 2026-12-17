/// Kahraman detayındaki "Hakkında" metinleri: yaratığın mitolojideki gerçek
/// hikayesi (Türkçe + İngilizce). Kaynakça oyunda gösterilmez; her metnin
/// kaynağı yanındaki yorumda durur.
///
/// Metinler Murat onayladıkça eklenir; metni olmayan kahramanda bölüm
/// görünmez.
library;

import '../l10n/gen/app_localizations.dart';

/// Kahramanın "Hakkında" metni; yoksa null.
String? heroLore(L l, String id) {
  final texts = l.localeName.startsWith('tr') ? _tr : _en;
  return texts[id] ?? _tr[id];
}

const Map<String, String> _tr = {
  // Kaynak: Çin yıllıkları (Zhou Shu, Bei Shi) Göktürk türeyiş efsanesi;
  // Uygur harfli Oğuz Kağan Destanı; Reşîdüddin, Câmiu't-Tevârîh ve
  // Ebülgazi Bahadır Han, Şecere-i Terâkime (Ergenekon).
  'bozkurt':
      'Türk boylarının en eski anası bozkurttur. Göktürkler anlatır: düşman '
      'bir obayı kılıçtan geçirdiğinde, kolları bacakları kesilmiş bir oğlan '
      'sağ kalmış. Onu bir dişi kurt bulmuş, etle beslemiş ve Altay\'da bir '
      'mağaraya kaçırmış. Kurdun doğurduğu on oğuldan biri Aşina\'ymış, '
      'Göktürk hanlarının atası. Oğuz Kağan sefere çıktığında ordusunun '
      'önünde gök tüylü, gök yeleli bir erkek kurt yürümüş, yolu o '
      'göstermiş. Ergenekon\'da dört yanı dağlarla kapalı vadide dört yüz '
      'yıl yaşayan Türkler, demir dağı eritip çıktıklarında da yolu yine bir '
      'bozkurt bulmuş. Bozkurt yol gösterendir, sürüsünü yalnız bırakmaz.',
  // Kaynak: Kitâb-ı Dedem Korkut, "Basat'ın Tepegözü Öldürdüğü Boy".
  'tepegoz':
      'Dede Korkut anlatır: Oğuz yaylaya göçerken çoban Konur Koca Sarı, '
      'Uzun Pınar başında kuğu kılığında perilere rastlar ve birini yakalar. '
      'Peri ondan bir yıl sonra bir yumru doğurur. Aruz Koca yumruyu '
      'tekmeleyince yarılır, içinden tepesinde tek gözü olan bir oğlan '
      'çıkar. Anası parmağına bir yüzük takar: "Oğul, sana ok batmasın, '
      'kılıç kesmesin." Oğlan büyüdükçe insan yemeye başlar. Oğuz onu '
      'yenemez, günde iki adam ve beş yüz koyun haraç vermeye razı olur. '
      'Sonunda aslanın büyüttüğü Basat, onun tek gözünü kızgın şişle kör '
      'eder, koç postuna girip mağarasından kaçar ve başını yine onun kendi '
      'kılıcıyla keser.',
};

const Map<String, String> _en = {
  'bozkurt':
      'The oldest mother of the Turkic tribes is the grey wolf. The Göktürks '
      'tell that when an enemy put a camp to the sword, one boy survived with '
      'his arms and legs cut off. A she-wolf found him, fed him meat and '
      'carried him off to a cave in the Altai. One of the ten sons she bore '
      'was Ashina, forefather of the Göktürk khans. When Oghuz Khagan went to '
      'war, a male wolf with sky-grey fur and a sky-grey mane walked before '
      'his army and showed the way. And when the Turks, after four hundred '
      'years in Ergenekon, a valley walled in by mountains, melted the iron '
      'mountain and came out, it was again a grey wolf that found the path. '
      'The grey wolf is the one who leads; it never abandons its pack.',
  'tepegoz':
      'Dede Korkut tells it: as the Oghuz moved to the summer pastures, the '
      'shepherd Konur Koca Sarı came upon fairies in the shape of swans at '
      'the Long Spring and caught one of them. A year later the fairy gave '
      'birth to a lump of flesh. When Aruz Koca kicked it, it split open, and '
      'out came a boy with a single eye on top of his head. His mother put a '
      'ring on his finger: "My son, may no arrow pierce you, may no sword cut '
      'you." As he grew, he began to eat people. The Oghuz could not defeat '
      'him and agreed to pay a tribute of two men and five hundred sheep a '
      'day. At last Basat, who had been raised by a lion, blinded his one '
      'eye with a red-hot spit, escaped his cave hidden in a ram\'s skin, and '
      'cut off his head with his own sword.',
};
