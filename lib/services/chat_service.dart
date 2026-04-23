import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/conversation_model.dart';
import '../models/message_model.dart';

class ChatService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _conversations => _firestore.collection('conversations');
  CollectionReference<Map<String, dynamic>> get _messages => _firestore.collection('messages');

  Stream<List<ConversationModel>> getConversationsStream(String userId) {
    debugPrint('Getting conversations for userId: $userId');
    return _conversations
        .where('participantIds', arrayContains: userId)
        .orderBy('lastMessageTime', descending: true)
        .snapshots()
        .map((snapshot) {
      debugPrint('Found ${snapshot.docs.length} conversations for userId: $userId');
      for (final doc in snapshot.docs) {
        debugPrint('Conversation: ${doc.id} - participants: ${doc.data()['participantIds']}');
      }
      return snapshot.docs.map((doc) => ConversationModel.fromFirestore(doc.data(), doc.id)).toList();
    });
  }

  Stream<List<MessageModel>> getMessagesStream(String conversationId) {
    return _messages
        .where('conversationId', isEqualTo: conversationId)
        .snapshots()
        .map((snapshot) {
      final messages = snapshot.docs.map((doc) => MessageModel.fromFirestore(doc.data(), doc.id)).toList();
      messages.sort((a, b) => a.timestamp.compareTo(b.timestamp));
      return messages;
    });
  }

Future<ConversationModel?> getOrCreateConversation({
    required String buyerId,
    required String buyerName,
    required String sellerId,
    required String sellerName,
    String? productId,
    String? productName,
  }) async {
    try {
      final conversationId = productId != null 
          ? '${buyerId}_${sellerId}_$productId' 
          : '${buyerId}_$sellerId';
      debugPrint('Creating conversation: $conversationId between buyer $buyerId and seller $sellerId');
      
      final existingDoc = await _conversations.doc(conversationId).get();
      if (existingDoc.exists) {
        debugPrint('Conversation already exists: $conversationId');
        final data = existingDoc.data();
        if (data != null) {
          return ConversationModel.fromFirestore(data, existingDoc.id);
        }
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
      debugPrint('Created new conversation: $conversationId');
      return conversation;
    } catch (e) {
      debugPrint('Error creating conversation: $e');
      rethrow;
}
  }

  Future<void> sendMessage({
    required String conversationId,
    required String senderId,
    required String senderName,
    required String text,
    required String buyerId,
    required String sellerId,
    required String buyerName,
    required String sellerName,
    String? productId,
    String? productName,
  }) async {
    try {
      final message = MessageModel(
        messageId: '',
        conversationId: conversationId,
        senderId: senderId,
        senderName: senderName,
        text: text,
        timestamp: DateTime.now(),
        read: false,
      );

      await _messages.add(message.toFirestore());
      debugPrint('Message added to conversation: $conversationId');

      await _conversations.doc(conversationId).update({
        'lastMessage': text,
        'lastMessageTime': Timestamp.now(),
      });
      debugPrint('Conversation updated: $conversationId');

      final existingDoc = await _conversations.doc(conversationId).get();
      if (!existingDoc.exists) {
        await _conversations.doc(conversationId).set({
          'participantIds': [buyerId, sellerId],
          'participantNames': [buyerName, sellerName],
          'lastMessage': text,
          'lastMessageTime': Timestamp.now(),
          'unreadCount': 0,
          'productId': productId,
          'productName': productName,
        });
        debugPrint('Created new conversation: $conversationId');
      }
    } catch (e) {
      debugPrint('Error sending message: $e');
      rethrow;
    }
  }

  Future<void> markConversationAsRead(String conversationId, String userId) async {
    final messages = await _messages.where('conversationId', isEqualTo: conversationId).get();
    
    for (final doc in messages.docs) {
      if (doc['senderId'] != userId && doc['read'] == false) {
        await doc.reference.update({'read': true});
      }
    }

    await _conversations.doc(conversationId).update({'unreadCount': 0});
  }

  Future<ConversationModel?> getConversation(String conversationId) async {
    final doc = await _conversations.doc(conversationId).get();
    if (doc.exists) {
      return ConversationModel.fromFirestore(doc.data()!, doc.id);
    }
    return null;
  }
}
