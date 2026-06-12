import 'package:cloud_firestore/cloud_firestore.dart';

class ConversationModel {
  final String conversationId;
  final List<String> participantIds;
  final List<String> participantNames;
  final String lastMessage;
  final DateTime? lastMessageTime;
  final Map<String, int> unreadCounts;
  final Map<String, bool> isRead;
  final String? productId;
  final String? productName;

  ConversationModel({
    required this.conversationId,
    required this.participantIds,
    required this.participantNames,
    required this.lastMessage,
    required this.lastMessageTime,
    required this.unreadCounts,
    required this.isRead,
    this.productId,
    this.productName,
  });

  int getUnreadCount(String userId) {
    return unreadCounts[userId] ?? 0;
  }

  bool getIsRead(String userId) {
    return isRead[userId] ?? true;
  }

  factory ConversationModel.fromFirestore(Map<String, dynamic> data, String docId) {
    Map<String, int> counts;
    if (data['unreadCounts'] is Map) {
      counts = (data['unreadCounts'] as Map<String, dynamic>)
          .map((k, v) => MapEntry(k, (v as num).toInt()));
    } else {
      final legacy = (data['unreadCount'] ?? 0) as num;
      counts = <String, int>{};
      final ids = List<String>.from(data['participantIds'] ?? []);
      for (final id in ids) {
        counts[id] = legacy.toInt();
      }
    }
    return ConversationModel(
      conversationId: docId,
      participantIds: List<String>.from(data['participantIds'] ?? []),
      participantNames: List<String>.from(data['participantNames'] ?? []),
      lastMessage: data['lastMessage'] ?? '',
      lastMessageTime: (data['lastMessageTime'] as Timestamp?)?.toDate(),
      unreadCounts: counts,
      isRead: _parseIsRead(data),
      productId: data['productId'],
      productName: data['productName'],
    );
  }

  static Map<String, bool> _parseIsRead(Map<String, dynamic> data) {
    if (data['isRead'] is Map) {
      return (data['isRead'] as Map<String, dynamic>)
          .map((k, v) => MapEntry(k, v == true));
    }
    final bool? legacy = data['isRead'] as bool?;
    if (legacy != null) {
      final ids = List<String>.from(data['participantIds'] ?? []);
      return {for (final id in ids) id: legacy};
    }
    final ids = List<String>.from(data['participantIds'] ?? []);
    return {for (final id in ids) id: true};
  }

  Map<String, dynamic> toFirestore() {
    return {
      'participantIds': participantIds,
      'participantNames': participantNames,
      'lastMessage': lastMessage,
      'lastMessageTime': FieldValue.serverTimestamp(),
      'isRead': isRead,
      'unreadCounts': unreadCounts,
      'productId': productId,
      'productName': productName,
    };
  }

  String getOtherParticipantName(String currentUserId) {
    final index = participantIds.indexOf(currentUserId);
    if (index == -1) return participantNames.isNotEmpty ? participantNames.first : 'Unknown';

    return participantNames[(index == 0) ? 1 : 0];
  }

  String getOtherParticipantId(String currentUserId) {
    final index = participantIds.indexOf(currentUserId);
    if (index == -1) return participantIds.isNotEmpty ? participantIds.first : '';

    return participantIds[(index == 0) ? 1 : 0];
  }
}
