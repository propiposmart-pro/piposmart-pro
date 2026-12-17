import '../../data/models/item_model.dart';

/// Gambar item berdasarkan kata kunci nama. Dipakai bersama oleh daftar pilih
/// item dan daftar item di pesanan agar gambar setiap item sama di keduanya.
const Map<String, String> itemImageKeywords = {
  'baju': 'assets/icons/ic_baju.webp',
  'celana': 'assets/images/layanan/Celana.webp',
  'handuk': 'assets/images/layanan/Handuk.webp',
  'selimut': 'assets/images/layanan/selimut.webp',
  'jas': 'assets/images/layanan/Jas.webp',
  'kaos kaki': 'assets/images/layanan/Kaos Kaki.webp',
  'kaos': 'assets/images/layanan/kaos.webp',
  'kemeja': 'assets/images/layanan/Kemeja.webp',
  'blouse': 'assets/images/layanan/blouse.webp',
  'jaket': 'assets/images/layanan/jaket.webp',
  'rok': 'assets/images/layanan/rok.webp',
  'dress': 'assets/images/layanan/Dress.webp',
  'gaun': 'assets/images/layanan/gaun.webp',
  'bantal': 'assets/images/layanan/bantal.webp',
  'bed cover': 'assets/images/layanan/bed cover.webp',
  'bedcover': 'assets/images/layanan/bed cover.webp',
  'sprei': 'assets/images/layanan/bed cover.webp',
  'karpet': 'assets/images/layanan/Karpet.webp',
  'tirai': 'assets/images/layanan/tirai.webp',
  'sajadah': 'assets/images/layanan/sajadah.webp',
  'syal': 'assets/images/layanan/syal.webp',
  'hijab': 'assets/images/layanan/hijab.webp',
  'sofa': 'assets/images/layanan/sofa.webp',
  'sepatu': 'assets/images/layanan/snikers.webp',
  'sneakers': 'assets/images/layanan/snikers.webp',
};

/// Gambar cadangan, dipakai bila kata kunci sudah dipakai item lain.
const List<String> itemImagePool = [
  'assets/images/layanan/tas.webp',
  'assets/images/layanan/Kaos Kaki.webp',
  'assets/images/layanan/gaun.webp',
  'assets/images/layanan/Dress.webp',
  'assets/images/layanan/sofa.webp',
  'assets/images/layanan/syal.webp',
  'assets/images/layanan/hijab.webp',
  'assets/images/layanan/tirai.webp',
  'assets/images/layanan/Karpet.webp',
  'assets/images/layanan/sajadah.webp',
  'assets/images/layanan/bantal.webp',
  'assets/images/layanan/rok.webp',
  'assets/images/layanan/jaket.webp',
  'assets/images/layanan/blouse.webp',
  'assets/images/layanan/Kemeja.webp',
  'assets/images/layanan/kaos.webp',
];

/// Setiap item diberi gambar yang berbeda. Urutan [items] harus sama di
/// semua layar yang memakainya (daftar aktif dari ItemProvider).
Map<String, String> assignItemImagePaths(List<ItemLaundry> items) {
  final used = <String>{};
  final result = <String, String>{};
  var poolIndex = 0;
  for (final item in items) {
    final key = item.nama.toLowerCase().trim();
    String? path;
    for (final entry in itemImageKeywords.entries) {
      if (key.contains(entry.key) && !used.contains(entry.value)) {
        path = entry.value;
        break;
      }
    }
    if (path == null) {
      while (poolIndex < itemImagePool.length &&
          used.contains(itemImagePool[poolIndex])) {
        poolIndex++;
      }
      if (poolIndex < itemImagePool.length) {
        path = itemImagePool[poolIndex];
      }
    }
    if (path != null) {
      used.add(path);
      result[item.id] = path;
    }
  }
  return result;
}

/// Gambar berdasarkan kata kunci saja, untuk item yang tidak ada di daftar aktif.
String? itemImageByKeyword(String name) {
  final key = name.toLowerCase().trim();
  for (final entry in itemImageKeywords.entries) {
    if (key.contains(entry.key)) return entry.value;
  }
  return null;
}
