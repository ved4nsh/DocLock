import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:open_file/open_file.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/widgets/app_feedback.dart';
import '../../../../core/widgets/shimmer_loading.dart';
import '../../../assistant/presentation/pages/ai_assistant_page.dart';
import '../../../auth/data/datasources/auth_local_datasource.dart';
import '../../../auth/presentation/pages/login_page.dart';
import '../../../documents/data/datasources/document_local_datasource.dart';
import '../../../documents/data/datasources/document_remote_datasource.dart';
import '../../../documents/data/models/document_model.dart';
import '../../../documents/presentation/pages/document_upload_page.dart';
import '../../../documents/presentation/pages/documents_list_page.dart';
import '../../../portfolio/presentation/pages/portfolio_feed_page.dart';
import '../../../profile/presentation/pages/profile_page.dart';

class DashboardPage extends StatefulWidget {
  final String userEmail;
  final String? initialToken;

  const DashboardPage({
    super.key,
    required this.userEmail,
    this.initialToken,
  });

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage>
    with TickerProviderStateMixin {
  int _selectedIndex = 0;
  late final AnimationController _fadeController;
  late final AnimationController _pulseController;
  late final Animation<double> _fadeAnimation;
  late final Animation<double> _pulseAnimation;

  final AuthLocalDataSource _localDataSource = AuthLocalDataSourceImpl();
  final DocumentLocalDataSource _docLocalDataSource =
      DocumentLocalDataSourceImpl();
  final DocumentRemoteDataSource _documentDataSource =
      DocumentRemoteDataSourceImpl();

  String? _token;
  bool _isLoadingDocs = true;
  final Set<String> _downloadingIds = {};
  List<DocumentModel> _recentDocuments = [];

  @override
  void initState() {
    super.initState();
    _token = widget.initialToken;

    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _fadeAnimation =
        CurvedAnimation(parent: _fadeController, curve: Curves.easeOut);
    _pulseAnimation = Tween<double>(begin: 0.90, end: 1.03).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    _fadeController.forward();

    _loadCachedAndFetch();
  }

  Future<void> _loadCachedAndFetch() async {
    // 1. Paint cached documents instantaneously
    final cachedDocs = await _docLocalDataSource.getCachedDocuments();
    if (cachedDocs.isNotEmpty && mounted) {
      setState(() {
        _recentDocuments = cachedDocs;
        _isLoadingDocs = false;
      });
    }

    // 2. Resolve token & trigger network refresh + push registration
    final token = _token ?? await _localDataSource.getToken();
    if (!mounted) return;
    if (token != _token) {
      setState(() => _token = token);
    }

    if (token != null && token.isNotEmpty) {
      NotificationService.instance.init(authToken: token);
      await _fetchRecentDocuments(token);
    } else if (mounted) {
      setState(() => _isLoadingDocs = false);
    }
  }

  Future<void> _fetchRecentDocuments(String token) async {
    if (_recentDocuments.isEmpty && mounted) {
      setState(() => _isLoadingDocs = true);
    }
    try {
      final docs = await _documentDataSource.getDocuments(token: token);
      await _docLocalDataSource.cacheDocuments(docs);
      if (mounted) {
        setState(() => _recentDocuments = docs);
      }
    } catch (_) {
      // Keep cached items if offline or transient error
    } finally {
      if (mounted) setState(() => _isLoadingDocs = false);
    }
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning';
    if (hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  String get _userName {
    final email = widget.userEmail;
    final name = email.contains('@') ? email.split('@').first : email;
    if (name.isEmpty) return 'User';
    return name[0].toUpperCase() + name.substring(1);
  }

  int get _uniqueCategoryCount =>
      _recentDocuments.map((d) => d.category).toSet().length;

  int get _sharedCount => _recentDocuments.where((d) => d.isPublic).length;

  Future<String?> _resolveToken() async {
    if (_token != null && _token!.isNotEmpty) return _token;
    final stored = await _localDataSource.getToken();
    if (mounted) setState(() => _token = stored);
    return stored;
  }

  Future<void> _openUploadPage() async {
    final token = await _resolveToken();
    if (!mounted) return;
    if (token == null || token.isEmpty) {
      AppFeedback.showSnackBar(context, 'Please log in again.', isWarning: true);
      return;
    }
    final uploaded = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => DocumentUploadPage(token: token),
      ),
    );
    if (!mounted) return;
    if (uploaded == true) {
      _fetchRecentDocuments(token);
    }
  }

  Future<void> _downloadAndOpenFile(DocumentModel doc) async {
    final token = await _resolveToken();
    if (!mounted) return;
    if (token == null || token.isEmpty) {
      AppFeedback.showSnackBar(
        context,
        'Please log in again to download.',
        isWarning: true,
      );
      return;
    }

    setState(() => _downloadingIds.add(doc.id));
    try {
      final filePath = await _documentDataSource.downloadDocument(
        token: token,
        documentId: doc.id,
        filename: doc.displayName,
      );
      if (!mounted) return;
      final result = await OpenFile.open(filePath);
      if (result.type != ResultType.done && mounted) {
        AppFeedback.showSnackBar(
          context,
          'Could not open file: ${result.message}',
          isError: true,
        );
      }
    } catch (e) {
      if (mounted) {
        AppFeedback.showSnackBar(
          context,
          e.toString().replaceFirst('Exception: ', ''),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _downloadingIds.remove(doc.id));
    }
  }

  void _openAiAssistant() {
    if (_token == null || _token!.isEmpty) {
      AppFeedback.showSnackBar(
        context,
        'Please wait until your session is authenticated.',
        isWarning: true,
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AiAssistantPage(token: _token!),
      ),
    );
  }

  Future<void> _handleLogout() async {
    final confirmed = await AppFeedback.showConfirmDialog(
      context,
      title: 'Lock Vault?',
      message:
          "Your vault will be locked. You'll need your master password to unlock it again.",
      confirmLabel: 'Lock Vault',
      icon: Icons.lock_outline_rounded,
    );
    if (confirmed && mounted) {
      if (_token != null && _token!.isNotEmpty) {
        await NotificationService.instance.deleteTokenFromBackend(_token!);
      }
      await _localDataSource.deleteToken();
      await _docLocalDataSource.clearCache();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginPage()),
        (_) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: FadeTransition(
          opacity: _fadeAnimation,
          child: _buildBody(),
        ),
        bottomNavigationBar: _buildBottomNav(),
        floatingActionButton: _buildFAB(),
        floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      ),
    );
  }

  Widget _buildBody() {
    final token = _token ?? '';
    return IndexedStack(
      index: _selectedIndex,
      children: [
        _buildHomePage(),
        token.isNotEmpty
            ? DocumentsListPage(key: ValueKey('docs_$token'), token: token)
            : const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
        PortfolioFeedPage(
          key: ValueKey('feed_$token'),
          token: token,
          userEmail: widget.userEmail,
        ),
        ProfilePage(
          key: ValueKey('profile_$token'),
          token: token,
          userEmail: widget.userEmail,
          onNavigateToDocuments: () => setState(() => _selectedIndex = 1),
        ),
      ],
    );
  }

  // ─── HOME TAB ───────────────────────────────────────────────────────────────

  Widget _buildHomePage() {
    return RefreshIndicator(
      color: AppColors.primary,
      backgroundColor: AppColors.surfaceCard,
      onRefresh: () async {
        final token = await _resolveToken();
        if (token != null && token.isNotEmpty) {
          await _fetchRecentDocuments(token);
        }
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        slivers: [
          _buildSliverHeader(),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 16),
                  _buildSecurityBanner(),
                  const SizedBox(height: 16),
                  _buildAiBanner(),
                  const SizedBox(height: 24),
                  _buildStatsRow(),
                  const SizedBox(height: 26),
                  _buildQuickActions(),
                  const SizedBox(height: 28),
                  _buildRecentDocumentsSection(),
                  const SizedBox(height: 110),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSliverHeader() {
    return SliverAppBar(
      expandedHeight: 108,
      floating: false,
      pinned: true,
      backgroundColor: AppColors.background,
      elevation: 0,
      automaticallyImplyLeading: false,
      flexibleSpace: FlexibleSpaceBar(
        background: Container(
          padding: const EdgeInsets.fromLTRB(20, 48, 20, 12),
          alignment: Alignment.bottomLeft,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$_greeting,',
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _userName,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                        letterSpacing: -0.5,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Row(
                children: [
                  _headerIconButton(
                    Icons.auto_awesome_rounded,
                    onTap: _openAiAssistant,
                    color: AppColors.primary,
                    tooltip: 'DocLock AI',
                  ),
                  const SizedBox(width: 8),
                  _headerIconButton(
                    Icons.search_rounded,
                    onTap: () => setState(() => _selectedIndex = 1),
                    tooltip: 'Search Documents',
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => setState(() => _selectedIndex = 3),
                    onLongPress: _handleLogout,
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        gradient: AppColors.primaryGradient,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.28),
                            blurRadius: 12,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Center(
                        child: Text(
                          _userName.isNotEmpty ? _userName[0] : 'U',
                          style: const TextStyle(
                            color: Color(0xFF070B14),
                            fontWeight: FontWeight.w800,
                            fontSize: 17,
                          ),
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
    );
  }

  Widget _headerIconButton(
    IconData icon, {
    required VoidCallback onTap,
    Color? color,
    String? tooltip,
  }) {
    final btn = GestureDetector(
      onTap: onTap,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: AppColors.surfaceCard,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: color != null
                ? color.withValues(alpha: 0.35)
                : AppColors.border,
          ),
        ),
        child: Icon(icon, color: color ?? AppColors.textSecondary, size: 20),
      ),
    );
    return tooltip != null ? Tooltip(message: tooltip, child: btn) : btn;
  }

  Widget _buildSecurityBanner() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: AppColors.heroBannerGradient,
        border: Border.all(
          color: AppColors.success.withValues(alpha: 0.28),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.06),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          ScaleTransition(
            scale: _pulseAnimation,
            child: Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.success.withValues(alpha: 0.14),
                border: Border.all(
                  color: AppColors.success.withValues(alpha: 0.4),
                  width: 1.4,
                ),
              ),
              child: const Icon(
                Icons.shield_rounded,
                color: AppColors.success,
                size: 23,
              ),
            ),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Vault Secured',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  'AES-256-GCM encryption • All documents protected',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.success.withValues(alpha: 0.35)),
            ),
            child: const Text(
              'ACTIVE',
              style: TextStyle(
                color: AppColors.success,
                fontSize: 10,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.1,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAiBanner() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          colors: [
            AppColors.primary.withValues(alpha: 0.13),
            AppColors.secondary.withValues(alpha: 0.16),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.35),
          width: 1.2,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: AppColors.primaryGradient,
              borderRadius: BorderRadius.circular(13),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: const Icon(
              Icons.auto_awesome_rounded,
              color: Color(0xFF070B14),
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'DocLock AI Assistant',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Find files, summarize docs, or query your vault.',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: _openAiAssistant,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.surface,
              foregroundColor: AppColors.primary,
              side: BorderSide(color: AppColors.primary.withValues(alpha: 0.5)),
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              elevation: 0,
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Ask AI',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
                SizedBox(width: 4),
                Icon(Icons.arrow_forward_rounded, size: 14),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsRow() {
    return Row(
      children: [
        Expanded(
          child: _statCard(
            '${_recentDocuments.length}',
            'Documents',
            Icons.folder_rounded,
            AppColors.primary,
            onTap: () => setState(() => _selectedIndex = 1),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _statCard(
            '$_uniqueCategoryCount',
            'Categories',
            Icons.grid_view_rounded,
            AppColors.secondary,
            onTap: () => setState(() => _selectedIndex = 1),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _statCard(
            '$_sharedCount',
            'Public',
            Icons.public_rounded,
            AppColors.accent,
            onTap: () => setState(() => _selectedIndex = 2),
          ),
        ),
      ],
    );
  }

  Widget _statCard(
    String value,
    String label,
    IconData icon,
    Color color, {
    VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: AppColors.cardGradient,
          border: Border.all(
            color: color.withValues(alpha: 0.22),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(height: 12),
            Text(
              value,
              style: TextStyle(
                color: color,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(label, style: AppTextStyles.caption),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActions() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Quick Actions', style: AppTextStyles.heading2),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _quickActionTile(
                icon: Icons.upload_file_rounded,
                label: 'Upload',
                color: AppColors.primary,
                onTap: _openUploadPage,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _quickActionTile(
                icon: Icons.auto_awesome_rounded,
                label: 'Ask AI',
                color: AppColors.secondary,
                onTap: _openAiAssistant,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _quickActionTile(
                icon: Icons.auto_awesome_mosaic_rounded,
                label: 'Portfolio',
                color: AppColors.accent,
                onTap: () => setState(() => _selectedIndex = 2),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _quickActionTile(
                icon: Icons.folder_copy_rounded,
                label: 'Vault',
                color: AppColors.warning,
                onTap: () => setState(() => _selectedIndex = 1),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _quickActionTile({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: AppColors.surfaceCard,
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 21),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentDocumentsSection() {
    final previewDocs = _recentDocuments.take(5).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                const Text('Recent Documents', style: AppTextStyles.heading2),
                if (_isLoadingDocs && _recentDocuments.isNotEmpty) ...[
                  const SizedBox(width: 10),
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
                    ),
                  ),
                ],
              ],
            ),
            TextButton(
              onPressed: () => setState(() => _selectedIndex = 1),
              child: const Text(
                'View All',
                style: TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (_isLoadingDocs && _recentDocuments.isEmpty)
          const VaultShimmerList(
            itemCount: 3,
            itemHeight: 76,
            padding: EdgeInsets.zero,
          )
        else if (previewDocs.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.surfaceCard,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.cloud_upload_outlined,
                  color: AppColors.primary,
                  size: 34,
                ),
                const SizedBox(height: 10),
                const Text(
                  'Your vault is empty',
                  style: AppTextStyles.heading3,
                ),
                const SizedBox(height: 4),
                const Text(
                  'Tap + below to encrypt and upload your first file.',
                  style: AppTextStyles.caption,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          )
        else
          ...previewDocs.map(
            (doc) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: RepaintBoundary(child: _documentCard(doc)),
            ),
          ),
      ],
    );
  }

  Widget _documentCard(DocumentModel doc) {
    final isDownloading = _downloadingIds.contains(doc.id);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: AppColors.surfaceCard,
        border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          splashColor: doc.accentColor.withValues(alpha: 0.1),
          onTap: () => _downloadAndOpenFile(doc),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    color: doc.accentColor.withValues(alpha: 0.12),
                    border: Border.all(
                      color: doc.accentColor.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Icon(doc.icon, color: doc.accentColor, size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              doc.displayName,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (doc.isPinned)
                            Padding(
                              padding: const EdgeInsets.only(left: 6),
                              child: Icon(
                                Icons.push_pin_rounded,
                                color: AppColors.warning.withValues(alpha: 0.85),
                                size: 14,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          _docTag(doc.category, doc.accentColor),
                          const SizedBox(width: 8),
                          Text(doc.fileSize, style: AppTextStyles.caption),
                          const Spacer(),
                          Text(
                            AppDateUtils.timeAgo(doc.updatedAt),
                            style: AppTextStyles.caption,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (isDownloading)
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
                    ),
                  )
                else
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textMuted,
                    size: 20,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _docTag(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  // ─── BOTTOM NAV ─────────────────────────────────────────────────────────────

  Widget _buildBottomNav() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(color: AppColors.border.withValues(alpha: 0.7)),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        child: SizedBox(
          height: 64,
          child: Row(
            children: [
              _navItem(0, Icons.home_rounded, 'Home'),
              _navItem(1, Icons.folder_rounded, 'Docs'),
              const SizedBox(width: 64),
              _navItem(2, Icons.auto_awesome_mosaic_rounded, 'Feed'),
              _navItem(3, Icons.person_rounded, 'Profile'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _navItem(int index, IconData icon, String label) {
    final isSelected = _selectedIndex == index;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _selectedIndex = index),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.primary.withValues(alpha: 0.14)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                size: 22,
                color: isSelected ? AppColors.primary : AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? AppColors.primary : AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFAB() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: SizedBox(
        width: 56,
        height: 56,
        child: FloatingActionButton(
          onPressed: _openUploadPage,
          backgroundColor: Colors.transparent,
          elevation: 0,
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              gradient: AppColors.primaryGradient,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.4),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: const Icon(
              Icons.add_rounded,
              color: Color(0xFF070B14),
              size: 28,
            ),
          ),
        ),
      ),
    );
  }
}
