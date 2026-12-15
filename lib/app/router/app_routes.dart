/// Tüm rota yolları tek yerde. Ekranlar `context.go(AppRoutes.search)`
/// gibi kullanır, yol dizgesi elle yazılmaz.
abstract final class AppRoutes {
  static const splash = '/splash';
  static const onboarding = '/onboarding';
  static const login = '/login';
  static const register = '/register';

  // Alt menü sekmeleri
  static const home = '/';
  static const search = '/search';
  static const createItem = '/create';
  static const messages = '/messages';
  static const profile = '/profile';
  static const settings = '/settings';

  static const notifications = '/notifications';

  /// İlanların bina bina harita görünümü (ana sayfadaki harita düğmesi).
  static const map = '/map';

  /// Sohbet; bildirimlerdeki `linkUrl` ile aynı biçim.
  static const chatPattern = '/claims/:id/chat';
  static String chat(int claimId) => '/claims/$claimId/chat';

  /// Talepler ekranı, "Taleplerim" sekmesi ("Bu benim" sonrası).
  static const myClaims = '/claims/mine';

  /// Talepler ekranı, "Gelen talepler" sekmesi.
  static const incomingClaims = '/claims/incoming';

  /// Profil'in altında; geri tuşu Profil'e döner.
  static const myItems = '/profile/my-items';
  static const itemDetailPattern = '/items/:id';
  static String itemDetail(int id) => '/items/$id';
  static String itemPhotos(int id, {int index = 0}) =>
      '/items/$id/photos?i=$index';
}
