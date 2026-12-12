import 'package:kampus_kayip_esya/app/providers/auth_provider.dart';
import 'package:kampus_kayip_esya/data/mock/mock_data.dart';

/// Testte oturum açık başlar: mock kullanıcı "Şeyma Kula" (id `u1`).
class SignedInAuth extends AuthNotifier {
  @override
  AuthState build() => AuthState.signedIn(mockUsers.first);
}
