import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../services/chat_service.dart';
import '../../providers/auth_provider.dart';
import '../../models/message_model.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../theme/app_theme.dart';

class ChatScreen extends StatefulWidget {
  final String conversationId;
  final String otherUserId;
  final String otherUserName;

  const ChatScreen({super.key, required this.conversationId, required this.otherUserId, required this.otherUserName});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ChatService _chatService = ChatService();
  StreamSubscription<List<MessageModel>>? _messagesSubscription;
  DateTime? _lastAutoMarked;

  String _formatTime(DateTime dateTime) {
    return DateFormat('h:mm a').format(dateTime);
  }

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final authProvider = context.read<AuthProvider>();
      final currentUserId = authProvider.user?.uid ?? '';
      if (currentUserId.isNotEmpty) {
        _chatService.markConversationAsRead(widget.conversationId, currentUserId);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final authProvider = context.read<AuthProvider>();
      final uid = authProvider.user?.uid ?? '';
      if (uid.isEmpty) return;
      _messagesSubscription = _chatService
          .getMessagesStream(widget.conversationId)
          .listen((messages) {
        final hasUnreadFromOther =
            messages.any((m) => !m.read && m.senderId != uid);
        if (!hasUnreadFromOther) {
          return;
        }
        final now = DateTime.now();
        if (_lastAutoMarked != null &&
            now.difference(_lastAutoMarked!).inSeconds < 2) {
          return;
        }
        _lastAutoMarked = now;
        _chatService.markConversationAsRead(widget.conversationId, uid);
      });
    });
  }

  void _onScroll() {
    if (_scrollController.hasClients) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
        }
      });
    }
  }

  Future<String> _getDisplayName(String uid) async {
    try {
      final doc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
      if (doc.exists) {
        final name = doc.data()?['name'] as String?;
        if (name != null && name.isNotEmpty) return name;
      }
    } catch (_) {}
    return '';
  }

  void _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    final authProvider = context.read<AuthProvider>();
    final currentUser = authProvider.user;
    if (currentUser == null) return;

    _messageController.clear();

    final displayName = await _getDisplayName(currentUser.uid);
    final senderName = displayName.isNotEmpty ? displayName : 'User';

    await _chatService.sendMessage(
      conversationId: widget.conversationId,
      senderId: currentUser.uid,
      senderName: senderName,
      text: text,
      buyerId: currentUser.uid,
      sellerId: widget.otherUserId,
      buyerName: senderName,
      sellerName: widget.otherUserName,
    );
  }

  void _openWhatsApp() async {
    final Uri uri = Uri.parse('https://wa.me/?text=Hi ${widget.otherUserName}, I\'m contacting you from the app');

    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  void _showDeleteDialog(String messageId, String messageText) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Message'),
        content: Text('Delete this message?\n\n"${messageText.length > 50 ? '${messageText.substring(0, 50)}...' : messageText}"'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              try {
                await _chatService.deleteMessage(messageId);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Message deleted')),
                  );
                }
              } catch (e) {
                if (mounted) {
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
  }

  @override
  void dispose() {
    _messagesSubscription?.cancel();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final currentUserId = authProvider.user?.uid ?? '';

    return Scaffold(
      appBar: AppBar(
        title: StreamBuilder<List<MessageModel>>(
          stream: _chatService.getMessagesStream(widget.conversationId),
          builder: (context, snapshot) {
            final messages = snapshot.data ?? [];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.otherUserName),
                if (messages.isNotEmpty && messages.last.timestamp != null)
                  Text(
                    _formatTime(messages.last.timestamp!),
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.normal, color: Colors.white70),
                  ),
              ],
            );
          },
        ),
        actions: [IconButton(icon: const Icon(Icons.chat), onPressed: _openWhatsApp)],
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<List<MessageModel>>(
              stream: _chatService.getMessagesStream(widget.conversationId),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  debugPrint('Chat error: ${snapshot.error}');
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.error_outline, size: 48, color: Colors.red),
                        const SizedBox(height: 16),
                        Text("Error: ${snapshot.error}"),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: () => setState(() {}),
                          child: const Text("Retry"),
                        ),
                      ],
                    ),
                  );
                }

                final messages = snapshot.data ?? [];

                if (messages.isEmpty) {
                  return const Center(child: Text("No messages yet. Start chatting!"));
                }

                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(16),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final message = messages[index];
                    final isMe = message.senderId == currentUserId;

                    return GestureDetector(
                      onLongPress: () => _showDeleteDialog(message.messageId, message.text),
                      child: Align(
                        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
                          decoration: BoxDecoration(
                            color: isMe ? AppColors.primary : Colors.grey.shade200,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                message.text,
                                style: TextStyle(
                                  color: isMe
                                      ? Colors.white70
                                      : (message.read
                                          ? Colors.black54
                                          : Colors.black),
                                  fontWeight: isMe
                                      ? FontWeight.normal
                                      : (message.read
                                          ? FontWeight.normal
                                          : FontWeight.bold),
                                ),
                              ),
                              const SizedBox(height: 4),
                              isMe
                                  ? Row(
                                      children: [
                                        const Spacer(),
                                        Text(
                                          message.timestamp != null
                                              ? DateFormat('HH:mm').format(message.timestamp!)
                                              : '',
                                          style: const TextStyle(fontSize: 10, color: Colors.white70),
                                        ),
                                        const SizedBox(width: 3),
                                        Icon(
                                          message.read ? Icons.done_all : Icons.done,
                                          size: 14,
                                          color: message.read ? Colors.blue[300] : Colors.white60,
                                        ),
                                      ],
                                    )
                                  : Text(
                                      message.timestamp != null
                                          ? DateFormat('HH:mm').format(message.timestamp!)
                                          : '',
                                      style: const TextStyle(fontSize: 10, color: Colors.grey),
                                    ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),

          // INPUT AREA
          Container(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    decoration: const InputDecoration(hintText: "Type a message...", border: OutlineInputBorder()),
                    onSubmitted: (_) => _sendMessage(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(icon: const Icon(Icons.send), onPressed: _sendMessage),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
