import 'package:flutter/material.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../core/widgets/fade_in_up.dart';
import '../../data/chat_repository.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../../core/network/api_failure.dart';
import '../../../../core/ui/app_error_view.dart';
import '../../../../core/ui/app_empty_state.dart';
import '../../../../core/ui/app_skeleton.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, this.initialConversationId});

  final String? initialConversationId;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  // Selected chat details. If null, we show the inbox list.
  Map<String, dynamic>? _selectedChat;

  final TextEditingController _messageController = TextEditingController();
  final ScrollController _chatScrollController = ScrollController();

  final List<Map<String, dynamic>> _inbox = [];
  final _repository = ChatRepository();
  final _auth = AuthRepository();
  String? _userId;
  bool _loading = true;
  bool _sending = false;
  String? _error;
  bool _initialConversationOpened = false;

  @override
  void initState() {
    super.initState();
    _loadInbox();
  }

  Future<void> _loadInbox() async {
    setState(() { _loading = true; _error = null; });
    try {
      final user = await _auth.currentUser();
      final id = user?['_id'] ?? user?['id'];
      if (id is! String) throw AuthException(AppLocalizations.of(context).app('chat.signIn'));
      final result = await _repository.conversations();
      if (result is! List) throw const FormatException('Invalid conversations');
      final chats = result.map((raw) {
        if (raw is! Map || raw['_id'] is! String || raw['participants'] is! List) {
          throw const FormatException('Invalid conversation');
        }
        final participants = (raw['participants'] as List).whereType<Map>();
        final others = participants.where((p) => p['_id'] != id).toList();
        final other = others.isNotEmpty ? others.first : <String, dynamic>{};
        final name = [other['firstName'], other['lastName']].whereType<String>().join(' ').trim();
        final last = raw['lastMessage'];
        return <String, dynamic>{
          'id': raw['_id'],
          'partnerId': other['_id'] is String ? other['_id'] as String : '',
          'name': name.isEmpty ? 'Conversation' : name,
          'role': '',
          'avatarColor': const Color(0xFF711E20),
          'avatarText': name.isEmpty ? 'JS' : name[0].toUpperCase(),
          'isVerified': false,
          'isOnline': false,
          'lastMessage': last is Map && last['content'] is String ? last['content'] : '',
          'lastMessageTime': '',
          'unreadCount': raw['unreadCount'] is num ? (raw['unreadCount'] as num).toInt() : 0,
          'messages': <Map<String, dynamic>>[],
        };
      }).toList();
      // Real presence for the people in the inbox. If the call fails the inbox
      // still opens, just without the green dots.
      try {
        final partners = chats
            .map((chat) => chat['partnerId'] as String)
            .where((partner) => partner.isNotEmpty)
            .toList();
        final online = await _repository.presence(partners);
        for (final chat in chats) {
          chat['isOnline'] = online.contains(chat['partnerId']);
        }
      } catch (_) {
        // Presence is a nicety, never a reason to block the messages.
      }
      if (!mounted) return;
      setState(() { _userId = id; _inbox..clear()..addAll(chats); });
      if (!_initialConversationOpened && widget.initialConversationId != null) {
        final matching = chats.where((chat) => chat['id'] == widget.initialConversationId).toList();
        if (matching.isEmpty) {
          setState(() => _error = AppLocalizations.of(context).app('chat.notFound'));
        } else {
          _initialConversationOpened = true;
          await _openChat(matching.first);
        }
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error =
            describeError(error, fallback: AppLocalizations.of(context).app('chat.loadFailed')));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openChat(Map<String, dynamic> chat) async {
    setState(() { _selectedChat = chat; _loading = true; _error = null; });
    _refreshPresence(chat);
    try {
      final result = await _repository.messages(chat['id'] as String);
      if (result is! List) throw const FormatException('Invalid messages');
      final sorted = List<dynamic>.from(result);
      sorted.sort((a, b) {
        final left = a is Map ? DateTime.tryParse('${a['createdAt'] ?? ''}') : null;
        final right = b is Map ? DateTime.tryParse('${b['createdAt'] ?? ''}') : null;
        if (left == null || right == null) return 0;
        return left.compareTo(right);
      });
      final messages = sorted.map((raw) {
        if (raw is! Map || raw['content'] is! String) throw const FormatException('Invalid message');
        return {'isSender': raw['sender'] == _userId, 'text': raw['content'], 'time': ''};
      }).toList();
      if (!mounted || _selectedChat != chat) return;
      setState(() { chat['messages'] = messages; });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _selectedChat == chat && _chatScrollController.hasClients) {
          _chatScrollController.jumpTo(_chatScrollController.position.maxScrollExtent);
        }
      });
      try {
        await _repository.markRead(chat['id'] as String);
        if (mounted) setState(() => chat['unreadCount'] = 0);
      } catch (error) {
        // Keep the unread indicator if marking the conversation read fails.
      }
    } catch (error) {
      if (mounted && _selectedChat == chat) {
        setState(() => _error =
            describeError(error, fallback: AppLocalizations.of(context).app('chat.messagesFailed')));
      }
    } finally {
      if (mounted && _selectedChat == chat) setState(() => _loading = false);
    }
  }

  /// Reads the partner's presence again for the thread that was just opened.
  Future<void> _refreshPresence(Map<String, dynamic> chat) async {
    final partner = chat['partnerId'];
    if (partner is! String || partner.isEmpty) return;
    try {
      final online = await _repository.presence([partner]);
      if (!mounted) return;
      setState(() => chat['isOnline'] = online.contains(partner));
    } catch (_) {
      // Leave the last known state rather than claiming someone is offline.
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    _chatScrollController.dispose();
    _repository.dispose();
    _auth.dispose();
    super.dispose();
  }

  Future<void> _sendMessage() async {
    final chat = _selectedChat;
    final text = _messageController.text.trim();
    if (chat == null || text.isEmpty || _sending) return;
    if (text.length > 4000) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).app('chat.tooLong'))));
      return;
    }
    _sending = true;
    try {
      await _repository.send(chat['id'] as String, text);
      if (!mounted) return;
      if (_messageController.text.trim() == text) _messageController.clear();
      if (_selectedChat == chat) await _openChat(chat);
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(describeError(error, fallback: AppLocalizations.of(context).app('chat.sendFailed')))),
      );
    } finally {
      _sending = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFFFBF9F6),
              Color(0xFFF5EFEF),
              Color(0xFFEFEFF7),
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _buildHeader(),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: _loading
                      ? const AppSkeletonRows(count: 4, height: 64, padding: EdgeInsets.all(16))
                      : _error != null
                          ? AppErrorView(
                              message: _error!,
                              onRetry: () => _selectedChat == null ? _loadInbox() : _openChat(_selectedChat!),
                            )
                          : _selectedChat == null
                              ? (_inbox.isEmpty
                                  ? AppEmptyState(
                                      icon: Icons.forum_outlined,
                                      title: AppLocalizations.of(context).app('chat.emptyTitle'),
                                      message: AppLocalizations.of(context).app('chat.emptyBody'),
                                    )
                                  : _buildInboxList())
                              : _buildChatThread(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.8),
        border: Border(
          bottom: BorderSide(
            color: const Color(0xFFF1D6A7).withOpacity(0.3),
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          if (_selectedChat != null) ...[
            IconButton(
              icon: const Icon(Icons.arrow_back, color: Color(0xFF711E20)),
              onPressed: () {
                setState(() {
                  _selectedChat = null;
                });
                _loadInbox();
              },
            ),
            const SizedBox(width: 4),
          ] else ...[
            IconButton(
              icon: const Icon(Icons.close, color: Color(0xFF711E20)),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
            const SizedBox(width: 4),
          ],
          if (_selectedChat == null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 16,
                      height: 1,
                      color: const Color(0xFFDCC0BE),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      AppLocalizations.of(context).app('chat.concierge'),
                      style: AppFonts.manrope(
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 2,
                        color: const Color(0xFF711E20).withOpacity(0.7),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  AppLocalizations.of(context).app('chat.title'),
                  style: AppFonts.cormorantGaramond(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF711E20),
                  ),
                ),
              ],
            )
          else
            Row(
              children: [
                Stack(
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: _selectedChat!['avatarColor'],
                      child: Text(
                        _selectedChat!['avatarText'],
                        style: AppFonts.manrope(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    if (_selectedChat!['isOnline'] == true)
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: Colors.green,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 1.5),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          _selectedChat!['name'],
                          style: AppFonts.manrope(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: const Color(0xFF2C1113),
                          ),
                        ),
                        if (_selectedChat!['isVerified'] == true) ...[
                          const SizedBox(width: 4),
                          const Icon(Icons.verified, color: Color(0xFF396283), size: 14),
                        ]
                      ],
                    ),
                    Text(
                      _selectedChat!['isOnline'] == true
                          ? 'ONLINE'
                          : _selectedChat!['role'] as String,
                      style: AppFonts.manrope(
                        fontSize: 8.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                        color: _selectedChat!['isOnline'] == true
                            ? const Color(0xFF2E7D5B)
                            : const Color(0xFF711E20).withOpacity(0.7),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          const Spacer(),
          IconButton(
            icon: const Icon(Icons.more_vert, color: Color(0xFF711E20)),
            onPressed: () {},
          ),
        ],
      ),
    );
  }

  Widget _buildInboxList() {
    return ListView.builder(
      key: const ValueKey('inbox_list'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      itemCount: _inbox.length,
      itemBuilder: (context, index) {
        final chat = _inbox[index];
        final bool isUnread = chat['unreadCount'] > 0;
        return FadeInUp(
          delay: index * 100,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => _openChat(chat),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(isUnread ? 0.95 : 0.75),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isUnread
                          ? const Color(0xFF711E20).withOpacity(0.15)
                          : const Color(0xFFF1D6A7).withOpacity(0.25),
                      width: isUnread ? 1.5 : 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF2C1113).withOpacity(0.03),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      )
                    ],
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Stack(
                        children: [
                          CircleAvatar(
                            radius: 24,
                            backgroundColor: chat['avatarColor'],
                            child: Text(
                              chat['avatarText'],
                              style: AppFonts.manrope(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          if (chat['isOnline'] == true)
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: Container(
                                width: 12,
                                height: 12,
                                decoration: BoxDecoration(
                                  color: Colors.green,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white, width: 2),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Row(
                                    children: [
                                      Text(
                                        chat['name'],
                                        style: AppFonts.manrope(
                                          fontWeight: isUnread ? FontWeight.bold : FontWeight.w600,
                                          fontSize: 14,
                                          color: const Color(0xFF2C1113),
                                        ),
                                      ),
                                      if (chat['isVerified'] == true) ...[
                                        const SizedBox(width: 4),
                                        const Icon(Icons.verified, color: Color(0xFF396283), size: 14),
                                      ]
                                    ],
                                  ),
                                ),
                                Text(
                                  chat['lastMessageTime'],
                                  style: AppFonts.manrope(
                                    fontSize: 10,
                                    color: Colors.grey[500],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              chat['lastMessage'],
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppFonts.manrope(
                                fontSize: 12,
                                height: 1.35,
                                color: isUnread
                                    ? const Color(0xFF2C1113)
                                    : const Color(0xFF2C1113).withOpacity(0.55),
                                fontWeight: isUnread ? FontWeight.w500 : FontWeight.normal,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (isUnread) ...[
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: const BoxDecoration(
                            color: Color(0xFF711E20),
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '${chat['unreadCount']}',
                            style: AppFonts.manrope(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildChatThread() {
    final messages = _selectedChat!['messages'] as List<dynamic>;

    return Column(
      key: const ValueKey('chat_thread'),
      children: [
        // Messages list
        Expanded(
          child: ListView.builder(
            controller: _chatScrollController,
            padding: const EdgeInsets.all(16),
            itemCount: messages.length,
            itemBuilder: (context, index) {
              final msg = messages[index];
              final bool isMe = msg['isSender'];
              return _buildMessageBubble(msg['text'], isMe, msg['time']);
            },
          ),
        ),

        // Message input bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border(
              top: BorderSide(
                color: const Color(0xFFF1D6A7).withOpacity(0.3),
                width: 1,
              ),
            ),
          ),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.add_circle_outline, color: Color(0xFF711E20), size: 24),
                onPressed: () {},
              ),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFBF8F5),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: const Color(0xFFF1D6A7).withOpacity(0.4),
                    ),
                  ),
                  child: TextField(
                    controller: _messageController,
                    style: AppFonts.manrope(fontSize: 13, color: const Color(0xFF2C1113)),
                    decoration: InputDecoration(
                      hintText: AppLocalizations.of(context).app('chat.hint'),
                      hintStyle: AppFonts.manrope(color: Colors.grey[400], fontSize: 13),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    onSubmitted: (_) => _sendMessage(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: _sendMessage,
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: const BoxDecoration(
                    color: Color(0xFF711E20),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.send, color: Colors.white, size: 18),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMessageBubble(String text, bool isMe, String time) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (!isMe) ...[
                CircleAvatar(
                  radius: 12,
                  backgroundColor: _selectedChat!['avatarColor'],
                  child: Text(
                    _selectedChat!['avatarText'],
                    style: AppFonts.manrope(
                      color: Colors.white,
                      fontSize: 8,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: isMe ? const Color(0xFF711E20) : const Color(0xFFFFECEB),
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(16),
                      topRight: const Radius.circular(16),
                      bottomLeft: isMe ? const Radius.circular(16) : Radius.zero,
                      bottomRight: isMe ? Radius.zero : const Radius.circular(16),
                    ),
                    border: isMe
                        ? null
                        : Border.all(
                            color: const Color(0xFF711E20).withOpacity(0.1),
                          ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.02),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      )
                    ],
                  ),
                  child: Text(
                    text,
                    style: AppFonts.manrope(
                      fontSize: 12.5,
                      color: isMe ? Colors.white : const Color(0xFF2C1113),
                      height: 1.35,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Padding(
            padding: EdgeInsets.only(
              left: isMe ? 0 : 32,
              right: isMe ? 4 : 0,
            ),
            child: Text(
              time,
              style: AppFonts.manrope(
                fontSize: 8.5,
                color: Colors.grey[500],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
