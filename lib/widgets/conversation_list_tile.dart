import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/conversation_model.dart';
import '../theme/app_theme.dart';

class ConversationListTile extends StatelessWidget {
  final ConversationModel conversation;
  final String currentUserId;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const ConversationListTile({
    super.key,
    required this.conversation,
    required this.currentUserId,
    this.onTap,
    this.onLongPress,
  });

  bool get _isUnread => conversation.getUnreadCount(currentUserId) > 0;

  int get _unreadCount => conversation.getUnreadCount(currentUserId);

  String get _otherName => conversation.getOtherParticipantName(currentUserId);

  String _sanitizeName(String name) {
    if (name.isEmpty || name.toLowerCase() == 'unknown') return 'User';
    final atIndex = name.indexOf('@');
    if (atIndex > 0) {
      final localPart = name.substring(0, atIndex);
      if (localPart.isNotEmpty) return localPart;
    }
    return name;
  }

  String _displayName(String name) {
    final sanitized = _sanitizeName(name);
    if (sanitized == 'User') {
      final otherId = conversation.getOtherParticipantId(currentUserId);
      if (otherId.isNotEmpty) return 'User ${otherId.substring(0, 4)}';
    }
    return sanitized;
  }

  String _initial(String name) {
    final sanitized = _sanitizeName(name);
    if (sanitized.isNotEmpty && sanitized != 'User') {
      return sanitized[0].toUpperCase();
    }
    final otherId = conversation.getOtherParticipantId(currentUserId);
    if (otherId.isNotEmpty) return otherId[0].toUpperCase();
    return '?';
  }

  String _formatTime(DateTime dateTime) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final messageDate = DateTime(dateTime.year, dateTime.month, dateTime.day);
    final diff = now.difference(dateTime);

    if (messageDate == today) {
      return DateFormat('HH:mm').format(dateTime);
    }
    if (diff.inDays == 1) {
      return 'Yesterday';
    }
    if (diff.inDays < 365) {
      return DateFormat('d MMM').format(dateTime);
    }
    return DateFormat('dd/MM/yy').format(dateTime);
  }

  String _formatBadge(int count) {
    return count > 99 ? '99+' : count.toString();
  }

  @override
  Widget build(BuildContext context) {
    final displayName = _displayName(_otherName);

    return Container(
      decoration: BoxDecoration(
        color: _isUnread ? Colors.blue.withValues(alpha: 0.03) : null,
        border: Border(
          bottom: BorderSide(color: Colors.grey.shade200, width: 0.5),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: AppColors.primary,
                child: Text(
                  _initial(_otherName),
                  style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: _isUnread ? FontWeight.w700 : FontWeight.w500,
                              color: _isUnread ? Colors.black : Colors.black54,
                            ),
                          ),
                        ),
                        if (conversation.lastMessageTime != null)
                          Padding(
                            padding: const EdgeInsets.only(left: 4),
                            child: Text(
                              _formatTime(conversation.lastMessageTime!),
                              style: const TextStyle(fontSize: 12, color: Colors.grey),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            conversation.lastMessage.isNotEmpty ? conversation.lastMessage : 'No messages yet',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: _isUnread ? FontWeight.w600 : FontWeight.normal,
                              color: _isUnread ? Colors.black87 : Colors.black54,
                            ),
                          ),
                        ),
                        if (_isUnread) ...[
                          const SizedBox(width: 8),
                          Container(
                            constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: const BoxDecoration(
                              color: Colors.red,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              _formatBadge(_unreadCount),
                              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
