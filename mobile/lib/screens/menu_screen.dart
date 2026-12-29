import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../Login_Feature/login.dart';
import '../services/api_service.dart';

import 'about.dart';

/// Standalone "Menu" screen for the Mubasset app.
/// Run on its own with: flutter run -t lib/menu_screen.dart
/// Or drop `MenuScreen` into your app and delete `main` / `MenuApp` below.

class MenuApp extends StatelessWidget {
  const MenuApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(scaffoldBackgroundColor: Colors.white),
      home: const MenuScreen(),
    );
  }
}

// ── Palette ──────────────────────────────────────────────────────────────
const _dark = Color(0xFF1E2621);
const _green = Color(0xFF2E9E6B);
const _mint = Color(0xFFE7F4EC);
const _ink = Color(0xFF15201A);
const _muted = Color(0xFF8B938D);
const _line = Color(0xFFEDEFEE);

// ── Data ─────────────────────────────────────────────────────────────────
// Stores the information needed to display and open a conversation.
class _Recent {
  final int id;
  final String title;
  final String preview;
  final String time;

  const _Recent(this.id, this.title, this.preview, this.time);
}

class MenuScreen extends StatefulWidget {
  /// Called when the user taps Pin Chat. Connect this to the active chat screen
  /// to pin the current conversation.
  final VoidCallback? onPinChat;

  /// Called when the user taps New Chat.
  final VoidCallback? onNewChat;


  // Notifies HomeScreen when the user selects a previous conversation.
  final void Function(int conversationId)? onOpenConversation;

  const MenuScreen({super.key, this.onPinChat, this.onNewChat, this.onOpenConversation});

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  String _fullName = 'User';
  String? _avatarUrl;
  bool _isLoadingUser = true;
  bool _showPinnedChats = false;
  bool _muteNotifications = true;
    // Stores conversations retrieved from Django.
  List<dynamic> _conversations = [];

  // Tracks whether conversations are currently loading.
  bool _isLoadingConversations = true;

  // Stores any error encountered while loading conversations.
  String? _conversationError;

  @override
  void initState() {
    super.initState();

     // Load the user's profile.
    _loadUser();

    // Load the user's previous conversations.
    _loadConversations();

  }

  // ── Load logged-in user from Django ─────────────────────────────────────
  Future<void> _loadUser() async {
    try {
      final data = await ApiService.getMe();

      if (!mounted) return;

      setState(() {
        _fullName = data['fullName']?.toString().trim().isNotEmpty == true
            ? data['fullName'].toString()
            : 'User';

        _avatarUrl = data['avatarUrl']?.toString();

        _isLoadingUser = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoadingUser = false;
      });

      debugPrint('Failed to load user: $e');
    }
  }

  // Loads the authenticated user's conversations from Django.
  Future<void> _loadConversations() async {
    try {
      // Retrieve conversations through the API service.
      final conversations = await ApiService.getConversations();

      // Stop if this screen is no longer active.
      if (!mounted) return;

      // Update the conversation list.
      setState(() {
        _conversations = conversations;
        _isLoadingConversations = false;
        _conversationError = null;
      });
    } catch (e) {
      // Stop if this screen is no longer active.
      if (!mounted) return;

      // Store the error for displaying it in the UI.
      setState(() {
        _isLoadingConversations = false;
        _conversationError = e is ApiException
            ? e.message
            : 'تعذر تحميل المحادثات الأخيرة. يرجى المحاولة مرة أخرى.';
      });

      // Print the error for debugging.
      debugPrint('Failed to load conversations: $e');
    }
  }


  // Asks the user to confirm before deleting a conversation.
  Future<void> _confirmDeleteConversation(_Recent conversation) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Delete conversation?'),
          content: Text(
            'Are you sure you want to delete "${conversation.title}"?',
          ),
          actions: [
            // Cancel deletion and close the dialog.
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),

            // Confirm deletion.
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text(
                'Delete',
                style: TextStyle(color: Colors.red),
              ),
            ),
          ],
        );
      },
    );

    if (shouldDelete != true) return;

    await _deleteConversation(conversation.id);
  }

  // Deletes the conversation through the Django API.
  Future<void> _deleteConversation(int conversationId) async {
    try {
      await ApiService.deleteConversation(conversationId);

      // Remove the deleted conversation from the local list.
      if (!mounted) return;

      setState(() {
        _conversations.removeWhere(
          (conversation) =>
              int.tryParse(conversation['id'].toString()) == conversationId,
        );
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Conversation deleted successfully.'),
        ),
      );
    } catch (e) {
      // Display an error if deletion fails.
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is ApiException
                ? e.message
                : 'تعذر حذف المحادثة. يرجى المحاولة مرة أخرى.',
          ),
        ),
      );
    }
  }

  // Returns conversations marked as pinned.
  List<dynamic> get _pinnedConversations {
    return _conversations
        .where((conversation) => conversation['is_pinned'] == true)
        .toList();
  }

  // Returns conversations that are not pinned.
  List<dynamic> get _recentConversations {
    return _conversations
        .where((conversation) => conversation['is_pinned'] != true)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _topBar(context),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: _newChatButton(),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: _pinChatButton(),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                children: [
                  // Display pinned conversations when the pinned section is expanded.
                  if (_showPinnedChats) ...[
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: Text(
                        'PINNED CHATS',
                        style: TextStyle(
                          color: _muted,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),

                    // Show a message when there are no pinned conversations.
                    if (_pinnedConversations.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(12),
                        child: Text(
                          'No pinned chats yet.',
                          style: TextStyle(color: _muted),
                        ),
                      )
                    else
                    // Build a tile for each pinned conversation.
                    ..._pinnedConversations.map((conversation) {
                      final title =
                          conversation['title']?.toString() ?? 'New Chat';

                      final messages = conversation['messages'] as List? ?? [];

                      final preview = messages.isNotEmpty
                          ? messages.last['content']?.toString() ?? ''
                          : 'No messages yet';

                      // Convert the conversation ID to an integer.
                      final conversationId =
                          int.parse(conversation['id'].toString());

                      // Return the conversation tile.
                      return _recentTile(
                        _Recent(
                          conversationId,
                          title,
                          preview,
                          '',
                        ),
                      );
                    }),
                  ],
                  const Padding(
                    padding: EdgeInsets.only(left: 4, bottom: 6),
                    child: Text(
                      'RECENT',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1.2,
                        color: _muted,
                      ),
                    ),
                  ),

                  // Show loading, error, empty, or conversation states.
                  if (_isLoadingConversations)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: CircularProgressIndicator(color: _green),
                      ),
                    )
                  else if (_conversationError != null)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        _conversationError!,
                        style: const TextStyle(color: Colors.red),
                      ),
                    )
                    else if (_recentConversations.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text(
                        'No recent conversations yet.',
                        style: TextStyle(color: _muted),
                      ),
                    )
                  else
                    ..._recentConversations.map((conversation) {
                      final title = conversation['title']?.toString() ?? 'New Chat';
                      final messages = conversation['messages'] as List? ?? [];

                      // Get the latest message as a preview.
                      final preview = messages.isNotEmpty
                          ? messages.last['content']?.toString() ?? ''
                          : 'No messages yet';

                      // Convert the conversation ID to an integer.
                      final conversationId = int.parse(conversation['id'].toString());

                      return _recentTile(
                        _Recent(
                          conversationId,
                          title,
                          preview,
                          '',
                        ),
                      );
                    }),
                  const Padding(
                    padding: EdgeInsets.only(left: 4, bottom: 8),
                    child: Text(
                      'MUBASSET',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1.2,
                        color: _muted,
                      ),
                    ),
                  ),

                  _navTile(Icons.quiz_outlined, 'Quizzes'),
                  _navTile(Icons.menu_book_outlined, 'Study Materials'),
                  _navTile(Icons.insights_outlined, 'My Progress'),
                  _navTile(Icons.lightbulb_outline, 'Recommendations'),
                  _navTile(Icons.settings_outlined, 'Settings'),

                  

                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: const BoxDecoration(
                            color: _mint,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.notifications_none,
                            color: _green,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 14),
                        const Expanded(
                          child: Text(
                            'Mute notifications',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: _ink,
                            ),
                          ),
                        ),
                        CupertinoSwitch(
                          value: _muteNotifications,
                          activeTrackColor: _green,
                          onChanged: (value) =>
                              setState(() => _muteNotifications = value),
                        ),
                      ],
                    ),
                  ),

                  // Opens the About Mubasset information screen.
                  _navTileWithAction(
                    Icons.info_outline,
                    'About Mubasset',
                    () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const AboutMubassetPage(),
                        ),
                      );
                    },
                  ),
                  
                  const SizedBox(height: 8),
                  _logoutTile(),
                ],
              ),
            ),
            const Divider(
              height: 1,
              thickness: 1,
              color: _line,
            ),
            _userRow(),
          ],
        ),
      ),
    );
  }

  // ── Sections ────────────────────────────────────────────────────────────
  Widget _topBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          IconButton(
            onPressed: () {
              Navigator.pop(context);
            },
            icon: const Icon(
              Icons.close,
              size: 20,
              color: _ink,
            ),
          ),
          const Expanded(
            child: Text(
              'Menu',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: _ink,
              ),
            ),
          ),
          const Icon(
            Icons.search,
            size: 24,
            color: _ink,
          ),
        ],
      ),
    );
  }

  Widget _newChatButton() {
    return Material(
      color: _dark,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: widget.onNewChat,
        child: const Padding(
          padding: EdgeInsets.symmetric(
            vertical: 20,
            horizontal: 20,
          ),
          child: Row(
            children: [
              Icon(
                Icons.add,
                color: Colors.white,
                size: 24,
              ),
              SizedBox(width: 14),
              Text(
                'New Chat',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pinChatButton() {
    return Material(
      color: _mint,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          setState(() => _showPinnedChats = !_showPinnedChats);

          if (widget.onPinChat != null) {
            widget.onPinChat!();
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Pinned Chats opened. Connect onPinChat to pin the active conversation.',
                ),
                duration: Duration(seconds: 3),
              ),
            );
          }
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
          child: Row(
            children: [
              Icon(
                _showPinnedChats ? Icons.push_pin : Icons.push_pin_outlined,
                color: _green,
                size: 22,
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Text(
                  'Pin Chat',
                  style: TextStyle(
                    color: _ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Icon(
                _showPinnedChats ? Icons.keyboard_arrow_up : Icons.chevron_right,
                color: _green,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Displays a conversation with options to open or delete it.
  Widget _recentTile(_Recent r) {
    return InkWell(
      onTap: () {
        // Open the selected conversation.
        widget.onOpenConversation?.call(r.id);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 12,
        ),
        child: Row(
          children: [
            const Icon(
              Icons.chat_bubble_outline,
              color: Colors.grey,
            ),
            const SizedBox(width: 12),

            // Display the conversation title and preview.
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    r.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    r.preview,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.grey,
                    ),
                  ),
                ],
              ),
            ),

            // Delete the selected conversation.
            IconButton(
              onPressed: () => _confirmDeleteConversation(r),
              icon: const Icon(
                Icons.delete_outline,
                color: Colors.red,
                size: 22,
              ),
              tooltip: 'Delete conversation',
            ),
          ],
        ),
      ),
    );
  }
    Widget _navTile(IconData icon, String label) {
      return InkWell(
        onTap: () {},
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: _mint,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  color: _green,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: _ink,
                  ),
                ),
              ),
              const Icon(
                Icons.chevron_right,
                color: _muted,
                size: 22,
              ),
            ],
          ),
        ),
      );
    }


    // Builds a navigation tile with a custom action.
  Widget _navTileWithAction(
    IconData icon,
    String label,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                color: _mint,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: _green,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: _ink,
                ),
              ),
            ),
            const Icon(
              Icons.chevron_right,
              color: _muted,
              size: 22,
            ),
          ],
        ),
      ),
    );
  }

  // ── Log out ──────────────────────────────────────────────────────────────
  Widget _logoutTile() {
    return InkWell(
      onTap: () async {
        final shouldLogout = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Log out'),
            content: const Text('Are you sure you want to log out?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Log out'),
              ),
            ],
          ),
        );

        if (shouldLogout != true) return;

        try {
          await ApiService.logout();

          if (!mounted) return;

          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const LoginScreen()),
            (route) => false,
          );
        } catch (e) {
          if (!mounted) return;
          debugPrint('Logout error: $e');
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not log out: $e')),
          );
        }
      },
      borderRadius: BorderRadius.circular(12),
      child: const Padding(
        padding: EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        child: Row(
          children: [
            Icon(Icons.logout, color: Colors.red, size: 22),
            SizedBox(width: 14),
            Expanded(
              child: Text(
                'Log out',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.red,
                ),
              ),
            ),
            Icon(Icons.chevron_right, color: _muted, size: 22),
          ],
        ),
      ),
    );
  }

  // ── User profile row ────────────────────────────────────────────────────
  Widget _userRow() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Row(
        children: [
          _buildAvatar(),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isLoadingUser ? 'Loading...' : _fullName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: _ink,
                  ),
                ),

                const SizedBox(height: 2),

                const Row(
                  children: [
                    Text(
                      'Free plan · ',
                      style: TextStyle(
                        fontSize: 13,
                        color: _muted,
                      ),
                    ),
                    Text(
                      'Upgrade',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: _green,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Profile avatar ──────────────────────────────────────────────────────
  Widget _buildAvatar() {
    // User has an uploaded avatar
    if (_avatarUrl != null && _avatarUrl!.isNotEmpty) {
      return CircleAvatar(
        radius: 22,
        backgroundColor: _mint,
        backgroundImage: NetworkImage(_avatarUrl!),
      );
    }

    // No avatar → show initials
    return Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: _mint,
        shape: BoxShape.circle,
      ),
      child: Text(
        _getInitials(_fullName),
        style: const TextStyle(
          color: _green,
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
      ),
    );
  }

  // ── Generate initials from user's name ──────────────────────────────────
  String _getInitials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();

    if (parts.isEmpty) {
      return 'U';
    }

    if (parts.length == 1) {
      return parts[0][0].toUpperCase();
    }

    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }
}