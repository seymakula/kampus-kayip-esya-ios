import '../models/models.dart';

/// Yeni ilan (web `ItemWriteRequest`). Durum gönderilmez; sunucu her yeni
/// ilanı "Onay bekliyor" açar.
class NewItem {
  const NewItem({
    required this.type,
    required this.title,
    required this.categoryId,
    required this.locationId,
    required this.eventDate,
    required this.description,
    this.verificationQuestion,
  });

  final ItemType type;
  final String title;
  final int categoryId;
  final int locationId;
  final DateTime eventDate;
  final String description;

  /// Yalnızca "Bulundu" ilanında.
  final String? verificationQuestion;

  static String _date(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  Map<String, dynamic> toJson() => {
    'type': type.apiValue,
    'title': title,
    'categoryId': categoryId,
    'locationId': locationId,
    // Web olay tarihini gün olarak saklar ("bugünden sonra olamaz" kontrolü
    // sunucunun yerel tarihiyle). UTC'ye çevrilirse Türkiye'de gece 00–03
    // arasında seçilen gün bir önceki güne kayardı; bu yüzden takvim günü.
    'eventDate': _date(eventDate),
    'description': description,
    'verificationQuestion': verificationQuestion,
  };
}

/// Ekranlar yalnızca bu arayüzü bilir. Mock ve API uygulamaları arasında
/// geçiş `itemRepositoryProvider` içinde tek satırla yapılır.
abstract class ItemRepository {
  Future<PagedResult<Item>> getItems({
    ItemType? type,
    String? query,
    int? categoryId,
    int? locationId,

    /// Yalnızca bu tarihten sonra kaybolan / bulunan ilanlar.
    DateTime? since,
    int page = 1,
    int pageSize = 10,
  });

  Future<Item> getItem(int id);

  Future<List<Category>> getCategories();

  Future<List<Location>> getLocations();

  /// `POST /api/items`; açılan ilanı (Onay bekliyor) döndürür.
  Future<Item> createItem(NewItem item);

  /// `POST /api/items/{id}/photos` (multipart, alan adı `files`, en fazla 5).
  /// Fotoğraflar önce sıkıştırılır (uzun kenar 1280, JPEG 75, EXIF silinir).
  /// [onProgress] 0–1: ilk %20 sıkıştırma, kalanı gönderim.
  Future<Item> uploadPhotos(
    int itemId,
    List<String> filePaths, {
    void Function(double progress)? onProgress,
  });
}
