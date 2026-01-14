import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sizer/sizer.dart';
import 'package:provider/provider.dart';

import '../../core/app_export.dart';
import '../../providers/chat_provider.dart';
import '../../providers/app_state_provider.dart';
import '../../widgets/scan_lines_widget.dart';
import '../../widgets/terminal_glow_widget.dart';
import './widgets/connection_status_widget.dart';
import './widgets/message_item_widget.dart';
import './widgets/room_timer_widget.dart';
import './widgets/typing_indicator_widget.dart';

class ChatRoomScreen extends StatefulWidget {
  const ChatRoomScreen({super.key});

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen>
    with TickerProviderStateMixin {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _messageFocusNode = FocusNode();

  Timer? _typingTimer;
  Timer? _blinkTimer;

  bool _isTyping = false;
  bool _showCursor = true;
  int _characterCount = 0;
  final int _maxCharacters = 500;

  @override
  void initState() {
    super.initState();
    _startBlinkingCursor();
    _messageController.addListener(_onMessageChanged);

    // Scroll to bottom when new messages arrive
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToBottom();
    });
  }

  @override
  void dispose() {
    _typingTimer?.cancel();
    _blinkTimer?.cancel();
    _messageController.dispose();
    _scrollController.dispose();
    _messageFocusNode.dispose();

    // Leave room when disposing
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final chatProvider = context.read<ChatProvider>();
      chatProvider.leaveRoom();
    });

    super.dispose();
  }

  void _startBlinkingCursor() {
    _blinkTimer = Timer.periodic(Duration(milliseconds: 500), (timer) {
      if (mounted) {
        setState(() {
          _showCursor = !_showCursor;
        });
      }
    });
  }

  void _onMessageChanged() {
    setState(() {
      _characterCount = _messageController.text.length;
    });

    final chatProvider = Provider.of<ChatProvider>(context, listen: false);

    // Update typing indicator
    if (!_isTyping && _messageController.text.isNotEmpty) {
      setState(() {
        _isTyping = true;
      });
      chatProvider.setTyping(true);
    }

    _typingTimer?.cancel();
    _typingTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() {
          _isTyping = false;
        });
        chatProvider.setTyping(false);
      }
    });
  }

  void _sendMessage() {
    if (_messageController.text.trim().isEmpty) return;

    HapticFeedback.lightImpact();

    final chatProvider = Provider.of<ChatProvider>(context, listen: false);
    chatProvider.sendMessage(_messageController.text.trim());

    setState(() {
      _messageController.clear();
      _characterCount = 0;
      _isTyping = false;
    });

    chatProvider.setTyping(false);
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _showExitConfirmation() {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.8),
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: AppTheme.backgroundTerminal,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.zero,
            side: BorderSide(color: AppTheme.primaryTerminal, width: 1.0),
          ),
          title: Text(
            'EXIT_ROOM_CONFIRMATION',
            style: AppTheme.terminalTheme.textTheme.titleMedium,
          ),
          content: Text(
            'All messages will be permanently deleted.\nThis action cannot be undone.\n\nContinue exit? [Y/N]',
            style: AppTheme.terminalTheme.textTheme.bodyMedium,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text('[N] CANCEL'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                Navigator.of(context).pop();
              },
              child: Text('[Y] EXIT'),
            ),
          ],
        );
      },
    );
  }

  String _formatTime(DateTime dateTime) {
    return "${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}";
  }

  String _formatRemainingTime(int seconds) {
    int minutes = seconds ~/ 60;
    int remainingSeconds = seconds % 60;
    return "${minutes.toString().padLeft(2, '0')}:${remainingSeconds.toString().padLeft(2, '0')}";
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundTerminal,
      body: Stack(
        children: [
          // Subtle scan lines for active chat
          ScanLinesWidget(
            opacity: 0.03,
            isActive: _isConnected,
          ),

          // Main chat interface
          Column(
            children: [
              // Enhanced app bar
              Container(
                decoration: BoxDecoration(
                  color: AppTheme.backgroundTerminal,
                  border: Border(
                    bottom: BorderSide(
                      color: AppTheme.primaryTerminal,
                      width: 1.0,
                    ),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.primaryTerminal.withValues(alpha: 0.1),
                      blurRadius: 4,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: SafeArea(
                  child: Padding(
                    padding:
                        EdgeInsets.symmetric(horizontal: 4.w, vertical: 2.h),
                    child: Row(
                      children: [
                        TerminalGlowWidget(
                          child: IconButton(
                            onPressed: _showExitConfirmation,
                            icon: CustomIconWidget(
                              iconName: 'arrow_back',
                              color: AppTheme.primaryTerminal,
                              size: 24,
                            ),
                          ),
                        ),
                        SizedBox(width: 2.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'ROOM_$_roomId [\$_participantCount_USERS_ACTIVE]',
                                style: AppTheme
                                    .terminalTheme.textTheme.titleMedium,
                              ),
                              if (_remainingTime > 0)
                                RoomTimerWidget(
                                  remainingTime:
                                      _formatRemainingTime(_remainingTime),
                                ),
                            ],
                          ),
                        ),
                        TerminalGlowWidget(
                          child:
                              ConnectionStatusWidget(isConnected: _isConnected),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Messages area
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () async {
                    await Future.delayed(Duration(milliseconds: 500));
                    HapticFeedback.lightImpact();
                  },
                  color: AppTheme.primaryTerminal,
                  backgroundColor: AppTheme.backgroundTerminal,
                  child: ListView.builder(
                    controller: _scrollController,
                    padding:
                        EdgeInsets.symmetric(horizontal: 4.w, vertical: 2.h),
                    itemCount:
                        _messages.length + (_typingUsers.isNotEmpty ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == _messages.length) {
                        return TypingIndicatorWidget(typingUsers: _typingUsers);
                      }

                      final message = _messages[index];
                      return MessageItemWidget(
                        content: message["content"] as String,
                        timestamp:
                            _formatTime(message["timestamp"] as DateTime),
                        isSystem: message["isSystem"] as bool? ?? false,
                        isOwn: message["isOwn"] as bool? ?? false,
                      );
                    },
                  ),
                ),
              ),

              // Enhanced input area
              Container(
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: AppTheme.primaryTerminal, width: 1),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.primaryTerminal.withValues(alpha: 0.05),
                      blurRadius: 8,
                      offset: Offset(0, -2),
                    ),
                  ],
                ),
                padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 2.h),
                child: SafeArea(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Character counter
                      if (_characterCount > 0)
                        Padding(
                          padding: EdgeInsets.only(bottom: 1.h),
                          child: Text(
                            'CHARS: $_characterCount/$_maxCharacters',
                            style: AppTheme.terminalTheme.textTheme.bodySmall
                                ?.copyWith(
                              color: _characterCount > _maxCharacters * 0.8
                                  ? AppTheme.warningTerminal
                                  : AppTheme.textMediumEmphasisTerminal,
                            ),
                          ),
                        ),

                      // Input row
                      Row(
                        children: [
                          // Terminal prompt with glow
                          TerminalGlowWidget(
                            child: Text(
                              '>MESSAGE: ',
                              style:
                                  AppTheme.terminalTheme.textTheme.bodyMedium,
                            ),
                          ),

                          // Input field
                          Expanded(
                            child: TextField(
                              controller: _messageController,
                              focusNode: _messageFocusNode,
                              maxLength: _maxCharacters,
                              maxLines: null,
                              keyboardType: TextInputType.multiline,
                              textInputAction: TextInputAction.send,
                              onSubmitted: (_) => _sendMessage(),
                              style:
                                  AppTheme.terminalTheme.textTheme.bodyMedium,
                              decoration: InputDecoration(
                                border: InputBorder.none,
                                counterText: '',
                                hintText: 'type_message_here',
                                hintStyle: AppTheme
                                    .terminalTheme.textTheme.bodyMedium
                                    ?.copyWith(
                                  color: AppTheme.textDisabledTerminal,
                                ),
                                suffixIcon: _messageFocusNode.hasFocus &&
                                        _showCursor
                                    ? Container(
                                        width: 2,
                                        height: 20,
                                        decoration: BoxDecoration(
                                          color: AppTheme.primaryTerminal,
                                          boxShadow: [
                                            BoxShadow(
                                              color: AppTheme.primaryTerminal
                                                  .withValues(alpha: 0.5),
                                              blurRadius: 2,
                                              spreadRadius: 1,
                                            ),
                                          ],
                                        ),
                                      )
                                    : null,
                              ),
                            ),
                          ),

                          SizedBox(width: 2.w),

                          // Enhanced send button
                          TerminalGlowWidget(
                            enableGlow:
                                _messageController.text.trim().isNotEmpty,
                            child: GestureDetector(
                              onTap: _sendMessage,
                              child: Container(
                                padding: EdgeInsets.all(2.w),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: _messageController.text
                                            .trim()
                                            .isNotEmpty
                                        ? AppTheme.primaryTerminal
                                        : AppTheme.inactiveTerminal,
                                    width: 1,
                                  ),
                                ),
                                child: CustomIconWidget(
                                  iconName: 'send',
                                  color:
                                      _messageController.text.trim().isNotEmpty
                                          ? AppTheme.primaryTerminal
                                          : AppTheme.inactiveTerminal,
                                  size: 20,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
