import 'package:flutter/material.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_feedback.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../auth/data/datasources/auth_local_datasource.dart';
import '../../../auth/presentation/pages/login_page.dart';
import '../../../portfolio/presentation/pages/create_portfolio_page.dart';
import '../../data/models/profile_model.dart';
import '../../data/repositories/profile_repository_impl.dart';
import '../../domain/repositories/profile_repository.dart';
import 'edit_profile_page.dart';

class ProfilePage extends StatefulWidget {
  final String token;
  final String userEmail;
  final VoidCallback? onNavigateToDocuments;

  const ProfilePage({
    super.key,
    required this.token,
    required this.userEmail,
    this.onNavigateToDocuments,
  });

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final ProfileRepository _profileRepository = ProfileRepositoryImpl();
  final AuthLocalDataSource _authLocalDataSource = AuthLocalDataSourceImpl();

  ProfileModel? _profile;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = _profile == null;
    });

    final cached = await _profileRepository.getCachedProfile();
    if (cached != null && mounted && _profile == null) {
      setState(() {
        _profile = cached;
        _isLoading = false;
      });
    }

    try {
      final remoteProfile =
          await _profileRepository.getProfile(token: widget.token);
      if (mounted) {
        setState(() {
          _profile = remoteProfile;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted && _profile == null) {
        final defaultUsername = widget.userEmail.contains('@')
            ? widget.userEmail.split('@').first
            : widget.userEmail;
        setState(() {
          _profile = ProfileModel(
            id: 'local_user',
            username: defaultUsername,
            email: widget.userEmail,
          );
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _openEditProfile() async {
    final current = _profile ??
        ProfileModel(
          id: 'user',
          username: widget.userEmail.split('@').first,
          email: widget.userEmail,
        );

    final updated = await Navigator.of(context).push<ProfileModel>(
      MaterialPageRoute(
        builder: (_) => EditProfilePage(
          token: widget.token,
          initialProfile: current,
        ),
      ),
    );

    if (updated != null && mounted) {
      setState(() => _profile = updated);
      _loadProfile();
    }
  }

  Future<void> _handleLogout() async {
    final confirmed = await AppFeedback.showConfirmDialog(
      context,
      title: 'Lock Vault & Sign Out',
      message:
          'You will need your master password to unlock your vault next time.',
      confirmLabel: 'Sign Out',
      icon: Icons.logout_rounded,
    );

    if (confirmed && mounted) {
      if (widget.token.isNotEmpty) {
        await NotificationService.instance.deleteTokenFromBackend(widget.token);
      }
      await _authLocalDataSource.deleteToken();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginPage()),
        (_) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: _isLoading && _profile == null
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              )
            : RefreshIndicator(
                onRefresh: _loadProfile,
                color: AppColors.primary,
                backgroundColor: AppColors.surfaceCard,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  slivers: [
                    _buildAppBar(),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Column(
                          children: [
                            const SizedBox(height: 14),
                            _buildProfileHeaderCard(),
                            const SizedBox(height: 22),
                            _buildInfoSection(),
                            const SizedBox(height: 22),
                            _buildPrivacyAndSecurityCard(),
                            const SizedBox(height: 22),
                            _buildActionsSection(),
                            const SizedBox(height: 100),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildAppBar() {
    return SliverAppBar(
      backgroundColor: AppColors.background,
      elevation: 0,
      pinned: true,
      automaticallyImplyLeading: false,
      title: const Text(
        'User Profile',
        style: TextStyle(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w800,
          fontSize: 22,
        ),
      ),
      actions: [
        _headerBtn(
          icon: Icons.edit_outlined,
          color: AppColors.primary,
          tooltip: 'Edit Profile',
          onPressed: _openEditProfile,
        ),
        _headerBtn(
          icon: Icons.logout_rounded,
          color: AppColors.error,
          tooltip: 'Sign Out',
          onPressed: _handleLogout,
        ),
        const SizedBox(width: 8),
      ],
    );
  }

  Widget _headerBtn({
    required IconData icon,
    required Color color,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Container(
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
          color: AppColors.surfaceCard,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.border),
        ),
        child: Icon(icon, color: color, size: 18),
      ),
    );
  }

  Widget _buildProfileHeaderCard() {
    final username = _profile?.username.isNotEmpty == true
        ? _profile!.username
        : widget.userEmail.split('@').first;
    final email = _profile?.email.isNotEmpty == true
        ? _profile!.email
        : widget.userEmail;
    final bio = _profile?.bio;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: AppColors.cardGradient,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          UserAvatar(
            displayName: username,
            photoUrl: _profile?.photoUrl,
            size: 102,
            ringWidth: 3.5,
            showGlow: true,
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  username,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -0.3,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.all(2.5),
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check,
                  size: 12,
                  color: Color(0xFF070B14),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            email,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13.5,
            ),
          ),
          if (bio != null && bio.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.inputField.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.border.withValues(alpha: 0.6),
                ),
              ),
              child: Text(
                bio,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 13,
                  fontStyle: FontStyle.italic,
                  height: 1.4,
                ),
              ),
            ),
          ],
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: OutlinedButton.icon(
              onPressed: _openEditProfile,
              icon: const Icon(
                Icons.edit_rounded,
                size: 16,
                color: AppColors.primary,
              ),
              label: const Text(
                'Edit Profile',
                style: TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.primary, width: 1.2),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                backgroundColor: AppColors.primary.withValues(alpha: 0.08),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoSection() {
    final phone = _profile?.phoneNumber;
    final email = _profile?.email.isNotEmpty == true
        ? _profile!.email
        : widget.userEmail;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Contact & Account Information',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surfaceCard,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              _buildInfoTile(
                icon: Icons.alternate_email_rounded,
                iconColor: AppColors.primary,
                title: 'Username',
                value: _profile?.username.isNotEmpty == true
                    ? '@${_profile!.username}'
                    : 'Not set',
                trailing: 'Edit',
                onTap: _openEditProfile,
              ),
              const Divider(),
              _buildInfoTile(
                icon: Icons.email_outlined,
                iconColor: AppColors.secondary,
                title: 'Email Address',
                value: email,
                trailing: 'Verified',
                trailingColor: AppColors.success,
                onTap: _openEditProfile,
              ),
              const Divider(),
              _buildInfoTile(
                icon: Icons.phone_outlined,
                iconColor: AppColors.accent,
                title: 'Phone Number',
                value: (phone != null && phone.isNotEmpty)
                    ? phone
                    : 'Add phone number',
                trailing: (phone != null && phone.isNotEmpty) ? 'Edit' : 'Add',
                onTap: _openEditProfile,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildInfoTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String value,
    required String trailing,
    Color? trailingColor,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Text(
              trailing,
              style: TextStyle(
                color: trailingColor ?? AppColors.primary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.chevron_right_rounded,
              color: trailingColor ?? AppColors.textMuted,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPrivacyAndSecurityCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: AppColors.heroBannerGradient,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.shield_outlined,
                  color: AppColors.accent,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Privacy & Vault Encryption',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Default document privacy is set to Private',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Documents in your DocLock Vault remain strictly private and encrypted until you explicitly mark them as Public or include them in a Portfolio post.',
            style: TextStyle(
              color: AppColors.textMuted,
              fontSize: 12,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionsSection() {
    return Column(
      children: [
        ListTile(
          tileColor: AppColors.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppColors.border),
          ),
          leading: const Icon(
            Icons.auto_awesome_mosaic_rounded,
            color: AppColors.accent,
          ),
          title: const Text(
            'Create New Portfolio',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
          trailing: const Icon(
            Icons.arrow_forward_ios_rounded,
            size: 14,
            color: AppColors.textMuted,
          ),
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => CreatePortfolioPage(token: widget.token),
              ),
            );
          },
        ),
        const SizedBox(height: 12),
        if (widget.onNavigateToDocuments != null)
          ListTile(
            tileColor: AppColors.surfaceCard,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: AppColors.border),
            ),
            leading: const Icon(
              Icons.folder_shared_outlined,
              color: AppColors.primary,
            ),
            title: const Text(
              'View My Vault Documents',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
            trailing: const Icon(
              Icons.arrow_forward_ios_rounded,
              size: 14,
              color: AppColors.textMuted,
            ),
            onTap: widget.onNavigateToDocuments,
          ),
      ],
    );
  }
}
