import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/chat_service.dart';
import '../../providers/auth_provider.dart';
import '../../models/conversation_model.dart';
import '../../widgets/conversation_list_tile.dart';
import '../buyer/chat_screen.dart';

class SellerMessagesTab extends StatelessWidget {
  const SellerMessagesTab({super.key});

  List<ConversationModel> _sortedConversations(List<ConversationModel> conversations, String userId) {
    final sorted = List<ConversationModel>.from(conversations);
    sorted.sort((a, b) {
      final aUnread = a.getUnreadCount(userId) > 0 ? 0 : 1;
      final bUnread = b.getUnreadCount(userId) > 0 ? 0 : 1;
      if (aUnread != bUnread) return aUnread.compareTo(bUnread);
      if (a.lastMessageTime == null || b.lastMessageTime == null) return 0;
      return b.lastMessageTime!.compareTo(a.lastMessageTime!);
    });
    return sorted;
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final currentUser = authProvider.user;

    if (currentUser == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Messages')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.message_outlined, size: 64, color: Colors.grey[400]),
              const SizedBox(height: 16),
              Text('Sign in to view messages', style: TextStyle(fontSize: 16, color: Colors.grey[600])),
            ],
          ),
        ),
      );
    }

    final chatService = ChatService();

    return Scaffold(
      appBar: AppBar(title: const Text('Messages')),
      body: StreamBuilder<List<ConversationModel>>(
        stream: chatService.getConversationsStream(currentUser.uid),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          final conversations = snapshot.data ?? [];

          if (conversations.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.message_outlined, size: 64, color: Colors.grey[400]),
                  const SizedBox(height: 16),
                  Text('No messages yet', style: TextStyle(fontSize: 16, color: Colors.grey[600])),
                  const SizedBox(height: 8),
                  Text('Buyers will message you here', style: TextStyle(color: Colors.grey[500], fontSize: 13)),
                ],
              ),
            );
          }

          final sorted = _sortedConversations(conversations, currentUser.uid);

          return ListView.builder(
            itemCount: sorted.length,
            itemBuilder: (context, index) {
              final conversation = sorted[index];
              final otherId = conversation.getOtherParticipantId(currentUser.uid);
              final otherName = conversation.getOtherParticipantName(currentUser.uid);

              return ConversationListTile(
                conversation: conversation,
                currentUserId: currentUser.uid,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ChatScreen(
                        conversationId: conversation.conversationId,
                        otherUserId: otherId,
                        otherUserName: otherName,
                      ),
                    ),
                  );
                },
                onLongPress: () {
                  showDialog(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Delete Conversation'),
                      content: Text('Delete conversation with $otherName? This will delete all messages.'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Cancel'),
                        ),
                        TextButton(
                          onPressed: () async {
                            Navigator.pop(ctx);
                            try {
                              await chatService.deleteConversation(conversation.conversationId);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Conversation deleted')),
                                );
                              }
                            } catch (e) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Failed to delete: $e')),
                                );
                              }
                            }
                          },
                          style: TextButton.styleFrom(foregroundColor: Colors.red),
                          child: const Text('Delete'),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
