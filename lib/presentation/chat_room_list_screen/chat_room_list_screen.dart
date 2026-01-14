import 'dart:async';

import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';
import 'package:provider/provider.dart';

import '../../core/app_export.dart';
import '../../providers/chat_provider.dart';
import '../../providers/app_state_provider.dart';
import '../../widgets/matrix_rain_widget.dart';
import '../../widgets/scan_lines_widget.dart';
import '../../widgets/terminal_glow_widget.dart';
import './widgets/empty_state_widget.dart';
import './widgets/room_list_item_widget.dart';
import './widgets/search_bar_widget.dart';
import './widgets/terminal_header_widget.dart';

class ChatRoomListScreen extends StatefulWidget {
  const ChatRoomListScreen({super.key});

  @override
  State<ChatRoomListScreen> createState() => _ChatRoomListScreenState();
}

class _ChatRoomListScreenState extends State<ChatRoomListScreen>
    with TickerProviderStateMixin {
  late TabController _tabController;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);

    // Load rooms on init
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshRooms();
    });

    // Auto-refresh rooms every 5 seconds
    _refreshTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted && _searchQuery.isEmpty) {
        _refreshRooms();
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _refreshTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refreshRooms() async {
    final chatProvider = Provider.of<ChatProvider>(context, listen: false);

    if (_searchQuery.isEmpty) {
      await chatProvider.loadRooms();
    } else {
      await chatProvider.searchRooms(_searchQuery);
    }
  }

  void _onSearchChanged(String query) {
    setState(() {
      _searchQuery = query;
    });

    // Debounce search
    Future.delayed(const Duration(milliseconds: 500), () {
      if (query == _searchQuery && mounted) {
        _refreshRooms();
      }
    });
  }

  Future<void> _joinRoom(String roomId) async {
    final chatProvider = Provider.of<ChatProvider>(context, listen: false);

    final success = await chatProvider.joinRoom(roomId);

    if (success && mounted) {
      Navigator.pushNamed(context, '/chat-room-screen',
          arguments: {'roomId': roomId});
    } else if (mounted && chatProvider.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('ERROR: ${chatProvider.errorMessage}'),
          backgroundColor: AppTheme.backgroundTerminal,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _shareRoomId(String roomId) {
    // Simulate sharing functionality
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('ROOM_ID: $roomId COPIED TO CLIPBOARD'),
        backgroundColor: AppTheme.backgroundTerminal,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.zero,
          side: BorderSide(color: AppTheme.primaryTerminal, width: 1.0),
        ),
      ),
    );
  }

  void _showRoomInfo(room) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: AppTheme.backgroundTerminal,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.zero,
          side: BorderSide(color: AppTheme.primaryTerminal, width: 1.0),
        ),
        child: Container(
          padding: EdgeInsets.all(4.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'ROOM INFO:',
                style: AppTheme.terminalTheme.textTheme.titleMedium,
              ),
              SizedBox(height: 2.h),
              Text(
                'ID: ${room.id ?? room['id']}',
                style: AppTheme.terminalTheme.textTheme.bodyMedium,
              ),
              Text(
                'PARTICIPANTS: ${room.activeUsers ?? room['participants']}/${room.maxCapacity ?? room['maxCapacity']}',
                style: AppTheme.terminalTheme.textTheme.bodyMedium,
              ),
              Text(
                'CREATED: ${room.createdAt != null ? _formatTimestamp(room.createdAt) : room['lastActivity']}',
                style: AppTheme.terminalTheme.textTheme.bodyMedium,
              ),
              Text(
                'STATUS: ${(room.isFull ?? room['isFull']) ? 'FULL' : 'AVAILABLE'}',
                style: AppTheme.terminalTheme.textTheme.bodyMedium?.copyWith(
                  color: (room.isFull ?? room['isFull'])
                      ? AppTheme.errorTerminal
                      : AppTheme.primaryTerminal,
                ),
              ),
              SizedBox(height: 3.h),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text('CLOSE'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _createNewRoom() {
    Navigator.pushNamed(context, '/create-room-modal');
  }

  void _joinRoomModal() {
    Navigator.pushNamed(context, '/join-room-modal');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundTerminal,
      body: Stack(
        children: [
          // Subtle matrix rain background
          MatrixRainWidget(
            opacity: 0.05,
            isActive: _isConnected,
          ),

          // Scan lines overlay
          ScanLinesWidget(
            opacity: 0.02,
            isActive: true,
          ),

          // Main content
          SafeArea(
            child: Column(
              children: [
                // Terminal Header with glow effect
                TerminalGlowWidget(
                  child: TerminalHeaderWidget(
                    isConnected: _isConnected,
                  ),
                ),

                // Tab Bar with enhanced styling
                Container(
                  decoration: BoxDecoration(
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
                  child: TabBar(
                    controller: _tabController,
                    tabs: [
                      Tab(text: 'ROOMS'),
                      Tab(text: 'SETTINGS'),
                    ],
                  ),
                ),

                // Tab Bar View
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      // Rooms Tab
                      _buildRoomsTab(),

                      // Settings Tab
                      _buildSettingsTab(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: _tabController.index == 0
          ? TerminalGlowWidget(
              child: FloatingActionButton(
                onPressed: _createNewRoom,
                backgroundColor: AppTheme.backgroundTerminal,
                foregroundColor: AppTheme.primaryTerminal,
                elevation: 0.0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.zero,
                  side: BorderSide(color: AppTheme.primaryTerminal, width: 1.0),
                ),
                child: CustomIconWidget(
                  iconName: 'add',
                  color: AppTheme.primaryTerminal,
                  size: 24,
                ),
              ),
            )
          : null,
    );
  }

  Widget _buildRoomsTab() {
    return Consumer2<ChatProvider, AppStateProvider>(
      builder: (context, chatProvider, appState, child) {
        final rooms = chatProvider.availableRooms;
        final isConnected = appState.isConnected;

        if (!isConnected) {
          return _buildDisconnectedState();
        }

        if (chatProvider.isLoading && rooms.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircularProgressIndicator(
                  color: AppTheme.primaryTerminal,
                ),
                SizedBox(height: 2.h),
                Text(
                  'LOADING ROOMS...',
                  style: AppTheme.terminalTextStyle,
                ),
              ],
            ),
          );
        }

        return Column(
          children: [
            // Search Bar
            SearchBarWidget(
              controller: _searchController,
              onChanged: _onSearchChanged,
            ),

            // Room List
            Expanded(
              child: rooms.isEmpty
                  ? EmptyStateWidget(
                      onCreateRoom: _createNewRoom,
                      onJoinRoom: _joinRoomModal,
                    )
                  : RefreshIndicator(
                      onRefresh: _refreshRooms,
                      color: AppTheme.primaryTerminal,
                      backgroundColor: AppTheme.backgroundTerminal,
                      child: ListView.separated(
                        padding:
                            EdgeInsets.symmetric(horizontal: 4.w, vertical: 2.h),
                        itemCount: rooms.length,
                        separatorBuilder: (context, index) =>
                            SizedBox(height: 1.h),
                        itemBuilder: (context, index) {
                          final room = rooms[index];
                          // Convert ChatRoom model to Map for backward compatibility with widget
                          final roomMap = {
                            'id': room.id,
                            'participants': room.activeUsers,
                            'maxCapacity': room.maxCapacity,
                            'lastActivity': _formatTimeAgo(room.createdAt),
                            'isFull': room.isFull,
                          };
                          return RoomListItemWidget(
                            room: roomMap,
                            onTap: () => _joinRoom(room.id),
                            onLongPress: () => _showContextMenu(room),
                          );
                        },
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }

  String _formatTimeAgo(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inMinutes < 1) {
      return 'just now';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else {
      return '${difference.inDays}d ago';
    }
  }

  String _formatTimestamp(DateTime dateTime) {
    return '${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')} ${dateTime.day}/${dateTime.month}';
  }

  Widget _buildSettingsTab() {
    return Container(
      padding: EdgeInsets.all(4.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'SYSTEM SETTINGS:',
            style: AppTheme.terminalTheme.textTheme.titleMedium,
          ),
          SizedBox(height: 3.h),
          _buildSettingItem('AUTO_RECONNECT', 'ENABLED'),
          _buildSettingItem('NOTIFICATION', 'DISABLED'),
          _buildSettingItem('SOUND_EFFECTS', 'ENABLED'),
          _buildSettingItem('HAPTIC_FEEDBACK', 'ENABLED'),
          SizedBox(height: 4.h),
          Text(
            'PRIVACY SETTINGS:',
            style: AppTheme.terminalTheme.textTheme.titleMedium,
          ),
          SizedBox(height: 3.h),
          _buildSettingItem('DATA_PERSISTENCE', 'DISABLED'),
          _buildSettingItem('ANALYTICS', 'DISABLED'),
          _buildSettingItem('CRASH_REPORTS', 'DISABLED'),
        ],
      ),
    );
  }

  Widget _buildSettingItem(String setting, String value) {
    return Padding(
      padding: EdgeInsets.only(bottom: 2.h),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            setting,
            style: AppTheme.terminalTheme.textTheme.bodyMedium,
          ),
          Text(
            value,
            style: AppTheme.terminalTheme.textTheme.bodyMedium?.copyWith(
              color: value == 'ENABLED'
                  ? AppTheme.primaryTerminal
                  : AppTheme.errorTerminal,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDisconnectedState() {
    return Container(
      padding: EdgeInsets.all(4.w),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CustomIconWidget(
            iconName: 'wifi_off',
            color: AppTheme.errorTerminal,
            size: 48,
          ),
          SizedBox(height: 2.h),
          Text(
            'CONNECTION LOST',
            style: AppTheme.terminalTheme.textTheme.titleMedium?.copyWith(
              color: AppTheme.errorTerminal,
            ),
          ),
          SizedBox(height: 1.h),
          Text(
            'ATTEMPTING TO RECONNECT...',
            style: AppTheme.terminalTheme.textTheme.bodyMedium,
          ),
          SizedBox(height: 3.h),
          LinearProgressIndicator(
            color: AppTheme.primaryTerminal,
            backgroundColor: AppTheme.inactiveTerminal,
          ),
        ],
      ),
    );
  }

  void _showContextMenu(Map<String, dynamic> room) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.backgroundTerminal,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.zero,
        side: BorderSide(color: AppTheme.primaryTerminal, width: 1.0),
      ),
      builder: (context) => Container(
        padding: EdgeInsets.all(4.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'ROOM: ${room['id']}',
              style: AppTheme.terminalTheme.textTheme.titleMedium,
            ),
            SizedBox(height: 3.h),
            ListTile(
              leading: CustomIconWidget(
                iconName: 'login',
                color: AppTheme.primaryTerminal,
                size: 20,
              ),
              title: Text(
                'JOIN ROOM',
                style: AppTheme.terminalTheme.textTheme.bodyMedium,
              ),
              onTap: () {
                Navigator.pop(context);
                _joinRoom(room['id']);
              },
            ),
            ListTile(
              leading: CustomIconWidget(
                iconName: 'share',
                color: AppTheme.primaryTerminal,
                size: 20,
              ),
              title: Text(
                'SHARE ROOM ID',
                style: AppTheme.terminalTheme.textTheme.bodyMedium,
              ),
              onTap: () {
                Navigator.pop(context);
                _shareRoomId(room['id']);
              },
            ),
            ListTile(
              leading: CustomIconWidget(
                iconName: 'info',
                color: AppTheme.primaryTerminal,
                size: 20,
              ),
              title: Text(
                'ROOM INFO',
                style: AppTheme.terminalTheme.textTheme.bodyMedium,
              ),
              onTap: () {
                Navigator.pop(context);
                _showRoomInfo(room);
              },
            ),
          ],
        ),
      ),
    );
  }
}
