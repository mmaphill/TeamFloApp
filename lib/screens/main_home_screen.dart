import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:team_flo_app/screens/platform_admin_screen.dart';
import 'package:team_flo_app/screens/privacy_policy_screen.dart';
import 'package:team_flo_app/screens/stats_screen.dart';
import 'package:team_flo_app/services/platform_admin_service.dart';
import 'package:team_flo_app/widgets/belt_rank_badge.dart';
import '../config/colors.dart';
import '../models/app_roles.dart';
import '../models/gym_model.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/gym_service.dart';
import 'create_post_screen.dart';
import 'chat_screen.dart';
import 'calendar_screen.dart';
import 'home_screen.dart';
import 'journal_entry_screen.dart';
import 'schedule_screen.dart';
import 'profile_screen.dart';
import 'staff_portal_screen.dart';
import '../utils/log.dart';

/// The bottom navigation tabs. PHASE 1 STEP 5: which ones show depends on
/// the gym's plan (see _visibleTabs).
enum _AppTab { home, chat, calendar, schedule, stats }

class MainHomeScreen extends StatefulWidget {
  /// Tab to open first, by its position in the FULL tab list:
  /// 0 Home, 1 Chat, 2 Calendar, 3 Schedule, 4 Stats.
  /// Notifications use 1 (Chat) and 2 (Calendar). If that tab is hidden
  /// for this gym, Home opens instead.
  final int? initialIndex;
  final String? postId;
  final String? classId;

  const MainHomeScreen({
    super.key,
    this.initialIndex,
    this.postId,
    this.classId,
  });

  @override
  State<MainHomeScreen> createState() => _MainHomeScreenState();
}

class _MainHomeScreenState extends State<MainHomeScreen> {
  final AuthService _authService = AuthService();
  final PlatformAdminService _platformAdminService = PlatformAdminService();
  final User _currentUser = FirebaseAuth.instance.currentUser!;
  late _AppTab _selectedTab;
  late final Stream<Map<String, dynamic>?> _userDataStream;
  UserModel? _userData;
  String? _pendingPostId;
  bool _pendingReminderJournal = false;
  bool _isPlatformAdmin = false;

  /// PHASE 1 STEP 5: owners, managers, instructors and front desk see the
  /// Staff Portal, if the gym's plan includes it. (was: instructor or admin
  /// only.) Firestore rules enforce this too; hiding the menu is for tidiness.
  bool _showStaffPortal(GymService gym) =>
      AppRoles.isStaff(_userData?.role) &&
      gym.hasModule(GymModules.staffPortal);

  /// PHASE 1 STEP 5: tabs the gym's plan includes, in display order.
  /// Home and Stats are always there (a bottom bar needs at least two tabs).
  List<_AppTab> _visibleTabs(GymService gym) => [
        _AppTab.home,
        if (gym.hasModule(GymModules.community)) _AppTab.chat,
        if (gym.hasModule(GymModules.journal)) _AppTab.calendar,
        if (gym.hasModule(GymModules.schedule)) _AppTab.schedule,
        _AppTab.stats,
      ];

  @override
  void initState() {
    super.initState();
    _checkPrivacyPolicy();
    _loadPlatformAdmin();
    _userDataStream = _getUserDataStream();
    _pendingPostId = widget.postId;

    // Translate the old number-based index (used by notifications) to a tab
    final int start = widget.initialIndex ?? 0;
    _selectedTab = (start >= 0 && start < _AppTab.values.length)
        ? _AppTab.values[start]
        : _AppTab.home;

    // Initialize with default/empty value
    _userData = UserModel(
      uid: '',
      email: '',
      name: '',
      role: 'member',
      createdAt: DateTime.now(),
    );

    _pendingReminderJournal = widget.classId != null;
  }

  Widget _screenFor(_AppTab tab) {
    switch (tab) {
      case _AppTab.home:
        return const HomeScreen();
      case _AppTab.chat:
        return ChatScreen(postId: _pendingPostId);
      case _AppTab.calendar:
        return const CalendarScreen();
      case _AppTab.schedule:
        return const ScheduleScreen();
      case _AppTab.stats:
        return const StatsScreen();
    }
  }

  BottomNavigationBarItem _navItemFor(_AppTab tab) {
    switch (tab) {
      case _AppTab.home:
        return const BottomNavigationBarItem(
            icon: Icon(Icons.home), label: 'Home');
      case _AppTab.chat:
        return const BottomNavigationBarItem(
            icon: Icon(Icons.feed), label: 'Chat');
      case _AppTab.calendar:
        return const BottomNavigationBarItem(
            icon: Icon(Icons.calendar_today), label: 'Calendar');
      case _AppTab.schedule:
        return const BottomNavigationBarItem(
            icon: Icon(Icons.schedule), label: 'Schedule');
      case _AppTab.stats:
        return const BottomNavigationBarItem(
            icon: Icon(Icons.bar_chart), label: 'Stats');
    }
  }

  Future<void> _checkPrivacyPolicy() async {
    final userData = await _authService.getUserData(
      FirebaseAuth.instance.currentUser!.uid,
    );

    // COMMUNITY RULES: also asks members who agreed to an older version
    // (see AuthService.currentTermsVersion).
    if (mounted && AuthService.needsToAcceptTerms(userData)) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const PrivacyPolicyScreen(isFirstLogin: true),
        ),
      );
    }
  }

  Future<void> _loadPlatformAdmin() async {
    final bool isAdmin = await _platformAdminService.isPlatformAdmin();

    if (!mounted) return;

    setState(() => _isPlatformAdmin = isAdmin);
  }

  @override
  Widget build(BuildContext context) {
    final gym = context.watch<GymService>();
    _openReminderJournalWhenReady(gym);
    final tabs = _visibleTabs(gym);

    // If the selected tab isn't in this gym's plan, fall back to Home
    final _AppTab currentTab =
        tabs.contains(_selectedTab) ? _selectedTab : _AppTab.home;
    final String? logoUrl = gym.gym?.logoUrl;
    final Color? brandColor = gym.gym?.primaryColorValue;

    // PHASE 1 STEP 6: the gym's logo, or Team Flo's if none is set.
    // Typed as ImageProvider so Dart knows both choices are images.
    final ImageProvider logoImage;
    if (logoUrl != null) {
      logoImage = NetworkImage(logoUrl);
    } else {
      logoImage = const AssetImage('lib/assets/images/TeamFlo.png');
    }

    return StreamBuilder<Map<String, dynamic>?>(
        stream: _userDataStream, // ← Real-time stream
        builder: (context, snapshot) {
          final Map<String, dynamic>? data = snapshot.data;
          if (data != null) {
            try {
              _userData = UserModel.fromMap(data);
            } catch (e) {
              log('Could not read user data: $e');
            }
          }

          return Scaffold(
            appBar: AppBar(
              leading: Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: GestureDetector(
                    onTap: () => _selectTab(_AppTab.home),
                    // PHASE 1 STEP 6: the gym's logo, or Team Flo's if none is set
                    child: CircleAvatar(
                      backgroundImage: logoImage,
                      radius: 20,
                    ),
                  )),
              backgroundColor: context.colors.appBar,
              actions: [
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: BeltRankBadge(
                    beltRank: _userData?.currentBelt,
                    width: 160,
                    height: 160,
                  ),
                ),
                // Custom actions based on selected screen
                if (currentTab == _AppTab.chat)
                  IconButton(
                    icon: const Icon(Icons.add),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => const CreatePostScreen()),
                      );
                    },
                  ),
                if (currentTab == _AppTab.calendar)
                  IconButton(
                    icon: const Icon(Icons.add),
                    onPressed: () => _openJournalEntry(DateTime.now()),
                  ),
                // Profile dropdown menu (all screens)
                PopupMenuButton<String>(
                  child: CircleAvatar(
                    backgroundImage: _userData?.photoUrl != null
                        ? NetworkImage(_userData!.photoUrl!)
                        : null,
                    radius: 18,
                    child: _userData?.photoUrl == null
                        ? const Icon(Icons.person)
                        : null,
                  ),
                  onSelected: (value) {
                    if (value == 'profile') {
                      _openProfileScreen();
                    } else if (value == 'staff') {
                      _openStaffPortal();
                    } else if (value == 'platformAdmin') {
                      _openPlatformAdminPortal();
                    } else if (value == 'logout') {
                      _logout();
                    }
                  },
                  itemBuilder: (BuildContext context) => [
                    const PopupMenuItem(
                      value: 'profile',
                      child: Row(
                        children: [
                          Icon(Icons.person, size: 20),
                          SizedBox(width: 8),
                          Text('View/Edit Profile'),
                        ],
                      ),
                    ),
                    if (_showStaffPortal(gym))
                      const PopupMenuItem(
                        value: 'staff',
                        child: Row(
                          children: [
                            Icon(Icons.admin_panel_settings, size: 20),
                            SizedBox(width: 8),
                            Text('Staff Portal'),
                          ],
                        ),
                      ),
                    if (_isPlatformAdmin)
                      const PopupMenuItem(
                        value: 'platformAdmin',
                        child: Row(
                          children: [
                            Icon(Icons.domain_add, size: 20),
                            SizedBox(width: 8),
                            Text('Platform Admin'),
                          ],
                        ),
                      ),
                    const PopupMenuDivider(),
                    const PopupMenuItem(
                      value: 'logout',
                      child: Row(
                        children: [
                          Icon(Icons.logout, size: 20, color: AppColors.error),
                          SizedBox(width: 8),
                          Text('Logout',
                              style: TextStyle(color: AppColors.error)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            body: _screenFor(currentTab),
            bottomNavigationBar: BottomNavigationBar(
              // fixed: keeps labels and colors steady for 2 to 5 tabs
              type: BottomNavigationBarType.fixed,
              backgroundColor: context.colors.surfaceHigh,
              // PHASE 1 STEP 6: the gym's color, or Team Flo's pink if none is set
              selectedItemColor: brandColor ?? context.colors.navSelected,
              unselectedItemColor: context.colors.textMuted,
              elevation: 16.0,
              currentIndex: tabs.indexOf(currentTab),
              onTap: (index) => _selectTab(tabs[index]),
              items: tabs.map(_navItemFor).toList(),
            ),
          );
        });
  }

  Future<void> _logout() async {
    bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout?'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child:
                const Text('Logout', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await _authService.logout();
    }
  }

  Stream<Map<String, dynamic>?> _getUserDataStream() {
    return FirebaseFirestore.instance
        .collection('users')
        .doc(_currentUser.uid)
        .snapshots()
        .map((doc) => doc.data())
        .handleError((error, stackTrace) {
      log('Error fetching user data: $error');
    });
  }

  void _selectTab(_AppTab tab) {
    setState(() {
      _selectedTab = tab;
      _pendingPostId = null;
    });
  }

  void _openProfileScreen() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ProfileScreen(),
      ),
    );
  }

  void _openStaffPortal() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const StaffPortalScreen()),
    );
  }

  void _openJournalEntry(DateTime date) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => JournalEntryScreen(
          userId: FirebaseAuth.instance.currentUser!.uid,
          date: date,
        ),
      ),
    );
  }

  void _openReminderJournalWhenReady(GymService gym) {
    if (!_pendingReminderJournal || !gym.isLoaded) return;
    _pendingReminderJournal = false;

    if (!gym.hasModule(GymModules.journal)) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _openJournalEntry(DateTime.now());
    });
  }

  void _openPlatformAdminPortal() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const PlatformAdminScreen()),
    );
  }
}
