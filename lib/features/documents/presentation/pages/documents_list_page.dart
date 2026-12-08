import 'package:flutter/material.dart';
import 'package:open_file/open_file.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/widgets/app_feedback.dart';
import '../../../../core/widgets/empty_state_widget.dart';
import '../../../../core/widgets/error_widget.dart';
import '../../../../core/widgets/shimmer_loading.dart';
import '../../../assistant/presentation/pages/ai_assistant_page.dart';
import '../../data/datasources/document_local_datasource.dart';
import '../../data/datasources/document_remote_datasource.dart';
import '../../data/models/document_model.dart';
import 'document_upload_page.dart';

enum _DocFilter { all, pdf, image, publicOnly, pinned }

class DocumentsListPage extends StatefulWidget {
  final String token;

  const DocumentsListPage({super.key, required this.token});

  @override
  State<DocumentsListPage> createState() => _DocumentsListPageState();
}

class _DocumentsListPageState extends State<DocumentsListPage> {
  final _dataSource = DocumentRemoteDataSourceImpl();
  final _localDataSource = DocumentLocalDataSourceImpl();
  final _searchController = TextEditingController();

  List<DocumentModel> _documents = [];
  bool _isLoading = true;
  String? _error;
  String _searchQuery = '';
  _DocFilter _activeFilter = _DocFilter.all;
  final Set<String> _downloadingIds = {};
  final Set<String> _deletingIds = {};
  final Set<String> _updatingVisibilityIds = {};

  @override
  void initState() {
    super.initState();
    _loadInitialDocuments();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialDocuments() async {
    final cached = await _localDataSource.getCachedDocuments();
    if (cached.isNotEmpty && mounted) {
      setState(() {
        _documents = cached;
        _isLoading = false;
      });
    }
    await _fetchDocuments();
  }

  Future<void> _fetchDocuments() async {
    if (_documents.isEmpty && mounted) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    } else if (mounted) {
      setState(() => _error = null);
    }

    try {
      final docs = await _dataSource.getDocuments(token: widget.token);
      await _localDataSource.cacheDocuments(docs);
      if (mounted) setState(() => _documents = docs);
    } catch (e) {
      if (mounted && _documents.isEmpty) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List<DocumentModel> get _filteredDocuments {
    return _documents.where((doc) {
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final matchesName = doc.displayName.toLowerCase().contains(q);
        final matchesCat = doc.category.toLowerCase().contains(q);
        if (!matchesName && !matchesCat) return false;
      }
      switch (_activeFilter) {
        case _DocFilter.all:
          return true;
        case _DocFilter.pdf:
          return doc.type == DocumentType.pdf;
        case _DocFilter.image:
          return doc.type == DocumentType.image;
        case _DocFilter.publicOnly:
          return doc.isPublic;
        case _DocFilter.pinned:
          return doc.isPinned;
      }
    }).toList();
  }

  Future<void> _deleteDocument(DocumentModel doc) async {
    final confirmed = await AppFeedback.showConfirmDialog(
      context,
      title: 'Delete Document',
      message: 'Permanently delete "${doc.displayName}"?\nThis action cannot be undone.',
      confirmLabel: 'Delete',
      icon: Icons.delete_outline_rounded,
    );

    if (!confirmed || !mounted) return;
    setState(() => _deletingIds.add(doc.id));
    try {
      await _dataSource.deleteDocument(token: widget.token, documentId: doc.id);
      if (mounted) {
        setState(() => _documents.removeWhere((d) => d.id == doc.id));
        await _localDataSource.cacheDocuments(_documents);
        if (mounted) AppFeedback.showSnackBar(context, '"${doc.displayName}" deleted');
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
      if (mounted) setState(() => _deletingIds.remove(doc.id));
    }
  }

  Future<void> _downloadDocument(DocumentModel doc) async {
    setState(() => _downloadingIds.add(doc.id));
    try {
      final filePath = await _dataSource.downloadDocument(
        token: widget.token,
        documentId: doc.id,
        filename: doc.displayName,
      );
      if (mounted) {
        final result = await OpenFile.open(filePath);
        if (result.type != ResultType.done && mounted) {
          AppFeedback.showSnackBar(
            context,
            'Could not open file: ${result.message}',
            isError: true,
          );
        }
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

  Future<void> _toggleDocumentVisibility(DocumentModel doc) async {
    final newVisibility = !doc.isPublic;
    setState(() => _updatingVisibilityIds.add(doc.id));
    try {
      await _dataSource.updateDocumentVisibility(
        token: widget.token,
        documentId: doc.id,
        isPublic: newVisibility,
      );
      if (mounted) {
        setState(() {
          final idx = _documents.indexWhere((d) => d.id == doc.id);
          if (idx != -1) {
            _documents[idx] = doc.copyWith(isPublic: newVisibility);
          }
        });
        await _localDataSource.cacheDocuments(_documents);
        if (mounted) {
          AppFeedback.showSnackBar(
            context,
            newVisibility
                ? '"${doc.displayName}" is now Public'
                : '"${doc.displayName}" is now Private',
          );
        }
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
      if (mounted) setState(() => _updatingVisibilityIds.remove(doc.id));
    }
  }

  Future<void> _goToUpload() async {
    final uploaded = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => DocumentUploadPage(token: widget.token),
      ),
    );
    if (uploaded == true) _fetchDocuments();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'My Documents',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 20,
              ),
            ),
            Text(
              '${_documents.length} encrypted ${_documents.length == 1 ? 'file' : 'files'}',
              style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.auto_awesome_rounded, color: AppColors.primary),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => AiAssistantPage(token: widget.token),
                ),
              );
            },
            tooltip: 'Ask DocLock AI',
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: AppColors.textSecondary),
            onPressed: _fetchDocuments,
            tooltip: 'Refresh',
          ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: _buildFAB(),
      body: Column(
        children: [
          _buildSearchAndFilters(),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildSearchAndFilters() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        children: [
          TextField(
            controller: _searchController,
            onChanged: (v) => setState(() => _searchQuery = v.trim()),
            style: const TextStyle(color: AppColors.textPrimary, fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Search by file name or category...',
              prefixIcon: const Icon(Icons.search_rounded, color: AppColors.textMuted, size: 20),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded, color: AppColors.textMuted, size: 18),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                    )
                  : null,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 34,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _filterChip('All', _DocFilter.all),
                const SizedBox(width: 8),
                _filterChip('PDFs', _DocFilter.pdf),
                const SizedBox(width: 8),
                _filterChip('Images', _DocFilter.image),
                const SizedBox(width: 8),
                _filterChip('Public', _DocFilter.publicOnly),
                const SizedBox(width: 8),
                _filterChip('Pinned', _DocFilter.pinned),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String label, _DocFilter filter) {
    final selected = _activeFilter == filter;
    return GestureDetector(
      onTap: () => setState(() => _activeFilter = filter),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary.withValues(alpha: 0.16)
              : AppColors.surfaceCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? AppColors.primary : AppColors.textSecondary,
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildFAB() {
    return FloatingActionButton.extended(
      onPressed: _goToUpload,
      backgroundColor: Colors.transparent,
      elevation: 0,
      extendedPadding: const EdgeInsets.symmetric(horizontal: 20),
      label: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
        decoration: BoxDecoration(
          gradient: AppColors.primaryGradient,
          borderRadius: BorderRadius.circular(40),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: 0.36),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: const Row(
          children: [
            Icon(Icons.upload_file_rounded, color: Color(0xFF070B14), size: 20),
            SizedBox(width: 8),
            Text(
              'Upload Document',
              style: TextStyle(
                color: Color(0xFF070B14),
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading && _documents.isEmpty) {
      return const VaultShimmerList(itemCount: 6, itemHeight: 82);
    }

    if (_error != null && _documents.isEmpty) {
      return VaultErrorState(
        title: 'Failed to load documents',
        message: _error!,
        onRetry: _fetchDocuments,
        retryLabel: 'Retry',
      );
    }

    if (_documents.isEmpty) {
      return const VaultEmptyState(
        icon: Icons.folder_open_rounded,
        title: 'No Documents Yet',
        message: 'Tap the button below to upload your first encrypted document.',
      );
    }

    final filtered = _filteredDocuments;
    if (filtered.isEmpty) {
      return const VaultEmptyState(
        icon: Icons.search_off_rounded,
        title: 'No Matching Files',
        message: 'Try clearing your search or switching filters.',
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      backgroundColor: AppColors.surfaceCard,
      onRefresh: _fetchDocuments,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        itemCount: filtered.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final doc = filtered[index];
          return RepaintBoundary(
            child: _DocumentCard(
              doc: doc,
              isDownloading: _downloadingIds.contains(doc.id),
              isDeleting: _deletingIds.contains(doc.id),
              isUpdatingVisibility: _updatingVisibilityIds.contains(doc.id),
              onDownload: () => _downloadDocument(doc),
              onDelete: () => _deleteDocument(doc),
              onToggleVisibility: () => _toggleDocumentVisibility(doc),
            ),
          );
        },
      ),
    );
  }
}

class _DocumentCard extends StatelessWidget {
  final DocumentModel doc;
  final bool isDownloading;
  final bool isDeleting;
  final bool isUpdatingVisibility;
  final VoidCallback onDownload;
  final VoidCallback onDelete;
  final VoidCallback onToggleVisibility;

  const _DocumentCard({
    required this.doc,
    required this.isDownloading,
    required this.isDeleting,
    required this.isUpdatingVisibility,
    required this.onDownload,
    required this.onDelete,
    required this.onToggleVisibility,
  });

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: Key('doc_${doc.id}'),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) async {
        onDelete();
        return false;
      },
      background: Container(
        margin: const EdgeInsets.only(left: 80),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        decoration: BoxDecoration(
          color: AppColors.error.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Icon(Icons.delete_rounded, color: AppColors.error, size: 22),
            SizedBox(width: 8),
            Text(
              'Delete',
              style: TextStyle(color: AppColors.error, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
      child: Container(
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
            onTap: onDownload,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      color: doc.accentColor.withValues(alpha: 0.12),
                      border: Border.all(
                        color: doc.accentColor.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Icon(doc.icon, color: doc.accentColor, size: 25),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          doc.displayName,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            _tag(
                              doc.extension.isEmpty
                                  ? 'FILE'
                                  : doc.extension.toUpperCase(),
                              doc.accentColor,
                            ),
                            const SizedBox(width: 6),
                            _visibilityBadge(
                              isPublic: doc.isPublic,
                              isLoading: isUpdatingVisibility,
                              onTap: onToggleVisibility,
                            ),
                            const SizedBox(width: 6),
                            Text(doc.fileSizeDisplay, style: AppTextStyles.caption),
                            const Spacer(),
                            Text(
                              AppDateUtils.timeAgo(doc.uploadedAt),
                              style: AppTextStyles.caption,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (isDeleting)
                    const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(AppColors.error),
                      ),
                    )
                  else if (isDownloading)
                    const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
                      ),
                    )
                  else
                    Row(
                      children: [
                        _actionSquare(
                          icon: Icons.download_rounded,
                          color: AppColors.primary,
                          onTap: onDownload,
                        ),
                        const SizedBox(width: 6),
                        _actionSquare(
                          icon: Icons.delete_outline_rounded,
                          color: AppColors.error,
                          onTap: onDelete,
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _actionSquare({
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.11),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: color, size: 18),
      ),
    );
  }

  Widget _tag(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Text(
        text,
        style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _visibilityBadge({
    required bool isPublic,
    required bool isLoading,
    required VoidCallback onTap,
  }) {
    if (isLoading) {
      return const SizedBox(
        width: 14,
        height: 14,
        child: CircularProgressIndicator(
          strokeWidth: 1.8,
          color: AppColors.primary,
        ),
      );
    }
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: isPublic
              ? AppColors.primary.withValues(alpha: 0.14)
              : AppColors.inputField,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isPublic
                ? AppColors.primary.withValues(alpha: 0.4)
                : AppColors.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isPublic ? Icons.public_rounded : Icons.lock_outline_rounded,
              size: 10,
              color: isPublic ? AppColors.primary : AppColors.textSecondary,
            ),
            const SizedBox(width: 3.5),
            Text(
              isPublic ? 'Public' : 'Private',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: isPublic ? AppColors.primary : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
