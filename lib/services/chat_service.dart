import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/message_model.dart';
import '../models/conversation_model.dart';
import 'notification_service.dart';

class ChatService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final CollectionReference _conversations = FirebaseFirestore.instance.collection('conversations');

  final CollectionReference _messages = FirebaseFirestore.instance.collection('messages');

  // ======================
  // MESSAGES STREAM
  // ======================
  Stream<List<MessageModel>> getMessagesStream(String conversationId) {
    return _messages
        .where('conversationId', isEqualTo: conversationId)
        .snapshots()
        .map((snapshot) {
          final messages = snapshot.docs.map((doc) {
            return MessageModel.fromFirestore(doc.data() as Map<String, dynamic>, doc.id);
          }).toList();
          // Sort locally by timestamp
          messages.sort((a, b) {
            if (a.timestamp == null || b.timestamp == null) return 0;
            return a.timestamp!.compareTo(b.timestamp!);
          });
          return messages;
        });
  }

  // ======================
  // CONVERSATIONS STREAM
  // ======================
  Stream<List<ConversationModel>> getConversationsStream(String userId) {
    return _conversations
        .where('participantIds', arrayContains: userId)
        .orderBy('lastMessageTime', descending: true)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map((doc) {
            return ConversationModel.fromFirestore(doc.data() as Map<String, dynamic>, doc.id);
          }).toList();
        });
  }

  // ======================
  // SEND MESSAGE
  // ======================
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

      // Ensure conversation exists / updated
      await convoRef.set({
        'participantIds': [buyerId, sellerId],
        'participantNames': [buyerName, sellerName],
        'lastMessage': text,
        'lastMessageTime': FieldValue.serverTimestamp(),
        'unreadCount': 0,
      }, SetOptions(merge: true));

      // Add message (ONLY necessary fields)
      await _messages.add({
        'conversationId': conversationId,
        'senderId': senderId,
        'senderName': senderName,
        'text': text,
        'timestamp': FieldValue.serverTimestamp(),
        'read': false,
      });

// Notification
      await NotificationService.showMessageNotification(
        id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
        title: 'New message from $senderName',
        body: text.length > 50 ? '${text.substring(0, 50)}...' : text,
        chatId: conversationId,
      );
    } catch (e) {
      debugPrint('Send message error: $e');
      rethrow;
    }
  }

Future<void> deleteMessage(String messageId) async {
    try {
      await _messages.doc(messageId).delete();
    } catch (e) {
      debugPrint('Delete message error: $e');
      rethrow;
    }
  }

  Future<void> deleteConversation(String conversationId) async {
    try {
      // Delete all messages in this conversation
      final messagesSnapshot = await _messages.where('conversationId', isEqualTo: conversationId).get();
      for (final doc in messagesSnapshot.docs) {
        await doc.reference.delete();
      }
      // Delete the conversation
      await _conversations.doc(conversationId).delete();
    } catch (e) {
      debugPrint('Delete conversation error: $e');
      rethrow;
    }
  }

  Future<ConversationModel> getOrCreateConversation({
    required String buyerId,
    required String buyerName,
    required String sellerId,
    required String sellerName,
    String? productId,
    String? productName,
  }) async {
    final conversationId = productId != null ? '${buyerId}_${sellerId}_$productId' : '${buyerId}_$sellerId';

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
