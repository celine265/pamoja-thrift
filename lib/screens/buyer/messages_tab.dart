import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/chat_service.dart';
import '../../providers/auth_provider.dart';
import '../../theme/app_theme.dart';
import 'chat_screen.dart';

class MessagesTab extends StatelessWidget {
  const MessagesTab({super.key});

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
      body: StreamBuilder(
        stream: chatService.getConversationsStream(currentUser.uid),
        builder: (context, snapshot) {
          debugPrint('Buyer snapshot state: ${snapshot.connectionState}');
          debugPrint('Buyer has data: ${snapshot.hasData}, data: ${snapshot.data}');
          debugPrint('Buyer has error: ${snapshot.hasError}, error: ${snapshot.error}');
          
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.message_outlined, size: 64, color: Colors.grey[400]),
                  const SizedBox(height: 16),
                  Text('No messages yet', style: TextStyle(fontSize: 16, color: Colors.grey[600])),
                  const SizedBox(height: 8),
                  Text('Start a conversation by contacting a seller', style: TextStyle(color: Colors.grey[500], fontSize: 13)),
                ],
              ),
            );
          }

          final conversations = snapshot.data!;

          return ListView.builder(
            itemCount: conversations.length,
            itemBuilder: (context, index) {
              final conversation = conversations[index];
              final otherName = conversation.getOtherParticipantName(currentUser.uid);

              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.primary,
                  child: Text(otherName.isNotEmpty ? otherName[0].toUpperCase() : '?', style: const TextStyle(color: Colors.white)),
                ),
                title: Text(otherName, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(conversation.lastMessage, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.grey[600])),
                trailing: conversation.unreadCount > 0
                    ? Container(
                        padding: const EdgeInsets.all(6),
                        decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                        child: Text('${conversation.unreadCount}', style: const TextStyle(color: Colors.white, fontSize: 12)),
                      )
                    : null,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ChatScreen(
                      conversationId: conversation.conversationId,
                      otherUserId: conversation.getOtherParticipantId(currentUser.uid),
                      otherUserName: otherName,
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
