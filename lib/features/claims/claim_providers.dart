import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers/core_providers.dart';
import '../../data/models/models.dart';

/// Kullanıcının gönderdiği talepler. Talep gönderilince yenilenir
/// (`ref.invalidate`).
final myClaimsProvider = FutureProvider.autoDispose<List<Claim>>(
  (ref) => ref.watch(claimRepositoryProvider).getMyClaims(),
);

/// Bu ilana kullanıcının açık (geri çekilmemiş) talebi; yoksa `null`.
/// Detaydaki düğme buna göre "Bu benim" ya da talep durumunu gösterir.
final myClaimForItemProvider = Provider.autoDispose
    .family<AsyncValue<Claim?>, int>(
      (ref, itemId) => ref
          .watch(myClaimsProvider)
          .whenData(
            (claims) => claims
                .where(
                  (c) =>
                      c.itemId == itemId && c.status != ClaimStatus.cancelled,
                )
                .firstOrNull,
          ),
    );

/// Kullanıcının ilanlarına gelen talepler; yanıt bekleyenler önce.
final incomingClaimsProvider = FutureProvider.autoDispose<List<Claim>>(
  (ref) => ref.watch(claimRepositoryProvider).getIncomingClaims(),
);

/// Karar bekleyen gelen talep sayısı (Profil ve sekme rozeti).
final pendingIncomingCountProvider = Provider.autoDispose<int>(
  (ref) =>
      ref
          .watch(incomingClaimsProvider)
          .value
          ?.where((c) => c.canDecide)
          .length ??
      0,
);
