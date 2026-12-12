import 'package:flutter/material.dart';

import '../../data/models/models.dart';

/// Bildirim türünün başlığı ve simgesi (liste ve yerel bildirim).
extension NotificationTypeText on NotificationType {
  String get title => switch (this) {
    NotificationType.itemApproved => 'İlanın yayında',
    NotificationType.itemRejected => 'İlanın reddedildi',
    NotificationType.claimReceived => 'Yeni talep',
    NotificationType.claimApproved => 'Talebin onaylandı',
    NotificationType.claimRejected => 'Talebin reddedildi',
    NotificationType.messageReceived => 'Yeni mesaj',
    NotificationType.itemDelivered => 'Eşya teslim edildi',
    NotificationType.itemAtOffice => 'Eşya büroda',
    NotificationType.unknown => 'Kampüs Kayıp Eşya',
  };

  IconData get icon => switch (this) {
    NotificationType.itemApproved => Icons.check_circle_outline,
    NotificationType.itemRejected => Icons.block,
    NotificationType.claimReceived => Icons.inbox_outlined,
    NotificationType.claimApproved => Icons.verified_outlined,
    NotificationType.claimRejected => Icons.cancel_outlined,
    NotificationType.messageReceived => Icons.chat_bubble_outline,
    NotificationType.itemDelivered => Icons.handshake_outlined,
    NotificationType.itemAtOffice => Icons.store_outlined,
    NotificationType.unknown => Icons.notifications_none,
  };
}
