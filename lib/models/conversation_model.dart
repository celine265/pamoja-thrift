import 'package:cloud_firestore/cloud_firestore.dart';

class ConversationModel {
  final String conversationId;
  final List<String> participantIds;
  final List<String> participantNames;
  final String lastMessage;
  final DateTime lastMessageTime;
  final int unreadCount;
  final String? productId;
  final String? productName;

  ConversationModel({
    required this.conversationId,
    required this.participantIds,
    required this.participantNames,
    required this.lastMessage,
    required this.lastMessageTime,
    required this.unreadCount,
    this.productId,
    this.productName,
  });

  factory ConversationModel.fromFirestore(Map<String, dynamic> data, String docId) {
    return ConversationModel(
      conversationId: docId,
      participantIds: List<String>.from(data['participantIds'] ?? []),
      participantNames: List<String>.from(data['participantNames'] ?? []),
      lastMessage: data['lastMessage'] ?? '',
      lastMessageTime: (data['lastMessageTime'] as Timestamp?)?.toDate() ?? DateTime.now(),
      unreadCount: data['unreadCount'] ?? 0,
      productId: data['productId'],
      productName: data['productName'],
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'participantIds': participantIds,
      'participantNames': participantNames,
      'lastMessage': lastMessage,
      'lastMessageTime': Timestamp.fromDate(lastMessageTime),
      'unreadCount': unreadCount,
      'productId': productId,
      'productName': productName,
    };
  }

  String getOtherParticipantName(String currentUserId) {
    int index = participantIds.indexOf(currentUserId);
    if (index == 0 && participantNames.length > 1) {
      return participantNames[1];
    } else if (index == 1 && participantNames.isNotEmpty) {
      return participantNames[0];
    }
    return participantNames.isNotEmpty ? participantNames.first : 'Unknown';
  }

  String getOtherParticipantId(String currentUserId) {
    int index = participantIds.indexOf(currentUserId);
    if (index == 0 && participantIds.length > 1) {
      return participantIds[1];
    } else if (index == 1 && participantIds.isNotEmpty) {
      return participantIds[0];
    }
    return participantIds.isNotEmpty ? participantIds.first : '';
  }
}
