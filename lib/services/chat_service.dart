import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/message_model.dart';
import '../models/conversation_model.dart';
import 'notification_service.dart';

class ChatService {
  final CollectionReference _conversations = FirebaseFirestore.instance.collection('conversations');

  final CollectionReference _messages = FirebaseFirestore.instance.collection('messages');

  // ✅ REAL-TIME MESSAGES
  Stream<List<MessageModel>> getMessagesStream(String conversationId) {
    return _messages
        .where('conversationId', isEqualTo: conversationId)
        .orderBy('timestamp', descending: false)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map((doc) {
            return MessageModel.fromFirestore(doc.data() as Map<String, dynamic>, doc.id);
          }).toList();
        });
  }

// ✅ REAL-TIME CONVERSATIONS
  Stream<List<ConversationModel>> getConversationsStream(String userId) {
    debugPrint('Fetching conversations for userId: $userId');
    return _conversations
        .where('participantIds', arrayContains: userId)
        .orderBy('lastMessageTime', descending: true)
        .snapshots()
        .map((snapshot) {
      debugPrint('Found ${snapshot.docs.length} conversations for userId: $userId');
      for (final doc in snapshot.docs) {
        debugPrint('Conversation doc: ${doc.id}');
      }
      return snapshot.docs.map((doc) {
        return ConversationModel.fromFirestore(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
    });
  }

  // ✅ SEND MESSAGE
  Future<void> sendMessage({
    required String conversationId,
    required String senderId,
    required String senderName,
    required String text,
    required String buyerId,
    required String sellerId,
    required String buyerName,
    required String sellerName,
  }) async {
    try {
      final convoRef = _conversations.doc(conversationId);

      await convoRef.set({
        'participantIds': [buyerId, sellerId],
        'participantNames': [buyerName, sellerName],
        'lastMessage': text,
        'lastMessageTime': FieldValue.serverTimestamp(),
        'unreadCount': 0,
      }, SetOptions(merge: true));

      await _messages.add({
        'conversationId': conversationId,
        'participantIds': [buyerId, sellerId],
        'senderId': senderId,
        'senderName': senderName,
        'text': text,
        'timestamp': FieldValue.serverTimestamp(),
        'read': false,
      });

      await NotificationService.showMessageNotification(
        id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
        title: 'New Message from $senderName',
        body: text.length > 50 ? '${text.substring(0, 50)}...' : text,
        chatId: conversationId,
      );
    } catch (e) {
      debugPrint('Error sending message: $e');
      rethrow;
    }
  }

  // ✅ CREATE OR GET CONVERSATION
  Future<ConversationModel?> getOrCreateConversation({
    required String buyerId,
    required String buyerName,
    required String sellerId,
    required String sellerName,
    String? productId,
    String? productName,
  }) async {
    final conversationId = productId != null 
        ? '${buyerId}_${sellerId}_$productId' 
        : '${buyerId}_$sellerId';

    final doc = await _conversations.doc(conversationId).get();
    
    if (doc.exists) {
      return ConversationModel.fromFirestore(doc.data() as Map<String, dynamic>, doc.id);
    }

    final conversation = ConversationModel(
      conversationId: conversationId,
      participantIds: [buyerId, sellerId],
      participantNames: [buyerName, sellerName],
      lastMessage: '',
      lastMessageTime: DateTime.now(),
      unreadCount: 0,
      productId: productId,
      productName: productName,
    );

    await _conversations.doc(conversationId).set(conversation.toFirestore());
    return conversation;
  }
}
