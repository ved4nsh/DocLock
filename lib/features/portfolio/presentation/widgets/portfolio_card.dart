import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/widgets/app_feedback.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../documents/data/models/document_model.dart';
import '../../data/datasources/portfolio_remote_datasource.dart';
import '../../data/models/portfolio_model.dart';
import 'comments_bottom_sheet.dart';

class PortfolioCard extends StatefulWidget {
  final String token;
  final PortfolioModel portfolio;
  final String currentUserId;
  final VoidCallback? onPortfolioUpdated;

  const PortfolioCard({
    super.key,
    required this.token,
    required this.portfolio,
    required this.currentUserId,
    this.onPortfolioUpdated,
  });

  @override
  State<PortfolioCard> createState() => _PortfolioCardState();
}

class _PortfolioCardState extends State<PortfolioCard> {
  final _dataSource = PortfolioRemoteDataSourceImpl();
  late bool _isLiked;
  late int _likesCount;
  late int _commentsCount;
  bool _isLiking = false;

  @override
  void initState() {
    super.initState();
    _syncFromWidget();
  }

  void _syncFromWidget() {
    _isLiked = widget.portfolio.isLiked;
    _likesCount = widget.portfolio.likesCount;
    _commentsCount = widget.portfolio.commentsCount;
  }

  @override
  void didUpdateWidget(covariant PortfolioCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.portfolio.id != widget.portfolio.id) {
      _syncFromWidget();
    }
  }

  Future<void> _toggleLike() async {
    if (_isLiking) return;
    final previousState = _isLiked;
    final previousCount = _likesCount;

    setState(() {
      _isLiked = !_isLiked;
      _likesCount += _isLiked ? 1 : -1;
      _isLiking = true;
    });

    try {
      if (_isLiked) {
        await _dataSource.likePortfolio(
          token: widget.token,
          portfolioId: widget.portfolio.id,
        );
      } else {
        await _dataSource.unlikePortfolio(
          token: widget.token,
          portfolioId: widget.portfolio.id,
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLiked = previousState;
          _likesCount = previousCount;
        });
      }
    } finally {
      if (mounted) setState(() => _isLiking = false);
    }
  }

  void _openComments() {
    CommentsBottomSheet.show(
      context,
      token: widget.token,
      portfolioId: widget.portfolio.id,
      currentUserId: widget.currentUserId,
      onCommentAdded: () {
        setState(() => _commentsCount += 1);
        widget.onPortfolioUpdated?.call();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: AppColors.cardGradient,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.75)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.24),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Author Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Row(
              children: [
                UserAvatar(
                  displayName: widget.portfolio.authorUsername,
                  photoUrl: widget.portfolio.authorPhotoUrl,
                  size: 44,
                  ringWidth: 2,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              widget.portfolio.authorUsername,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'Portfolio',
                              style: TextStyle(
                                color: AppColors.primary,
                                fontSize: 9.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        AppDateUtils.timeAgo(widget.portfolio.createdAt),
                        style: AppTextStyles.caption,
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.accent.withValues(alpha: 0.3),
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.public_rounded, size: 11, color: AppColors.accent),
                      SizedBox(width: 4),
                      Text(
                        'Public',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: AppColors.accent,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          if (widget.portfolio.caption.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                widget.portfolio.caption,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 14.5,
                  height: 1.48,
                ),
              ),
            ),

          const SizedBox(height: 14),

          if (widget.portfolio.documents.isNotEmpty ||
              widget.portfolio.documentIds.isNotEmpty)
            _buildAttachedDocuments(),

          const SizedBox(height: 10),
          Divider(color: AppColors.border.withValues(alpha: 0.5), height: 1),

          // Interaction Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                InkWell(
                  onTap: _toggleLike,
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 200),
                          child: Icon(
                            _isLiked
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            key: ValueKey(_isLiked),
                            color: _isLiked ? AppColors.error : AppColors.textMuted,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '$_likesCount',
                          style: TextStyle(
                            color: _isLiked
                                ? AppColors.error
                                : AppColors.textSecondary,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                InkWell(
                  onTap: _openComments,
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.chat_bubble_outline_rounded,
                          color: AppColors.textMuted,
                          size: 19,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '$_commentsCount',
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(
                    Icons.share_outlined,
                    color: AppColors.textMuted,
                    size: 19,
                  ),
                  tooltip: 'Share Portfolio',
                  onPressed: () => AppFeedback.showSnackBar(
                    context,
                    'Portfolio link copied to clipboard!',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAttachedDocuments() {
    final docs = widget.portfolio.documents;
    final docIds = widget.portfolio.documentIds;
    final count = docs.isNotEmpty ? docs.length : docIds.length;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.attachment_rounded, size: 15, color: AppColors.primary),
              const SizedBox(width: 6),
              Text(
                'Attached Showcase Documents ($count)',
                style: const TextStyle(
                  color: AppColors.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (docs.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: docs.map(_buildDocChip).toList(),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: docIds.map(_buildDocIdChip).toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildDocChip(DocumentModel doc) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: doc.accentColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: doc.accentColor.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(doc.icon, size: 14, color: doc.accentColor),
          const SizedBox(width: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 160),
            child: Text(
              doc.displayName,
              style: TextStyle(
                color: doc.accentColor,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDocIdChip(String id) {
    final displayId = id.length > 8 ? id.substring(0, 8) : id;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.insert_drive_file_outlined,
            size: 14,
            color: AppColors.primary,
          ),
          const SizedBox(width: 6),
          Text(
            'Document #$displayId',
            style: const TextStyle(
              color: AppColors.primary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
