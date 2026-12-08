import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/empty_state_widget.dart';
import '../../../../core/widgets/error_widget.dart';
import '../../../../core/widgets/shimmer_loading.dart';
import '../../data/datasources/portfolio_remote_datasource.dart';
import '../../data/models/portfolio_model.dart';
import '../widgets/portfolio_card.dart';
import 'create_portfolio_page.dart';

class PortfolioFeedPage extends StatefulWidget {
  final String token;
  final String userEmail;

  const PortfolioFeedPage({
    super.key,
    required this.token,
    required this.userEmail,
  });

  @override
  State<PortfolioFeedPage> createState() => _PortfolioFeedPageState();
}

class _PortfolioFeedPageState extends State<PortfolioFeedPage> {
  final _dataSource = PortfolioRemoteDataSourceImpl();

  List<PortfolioModel> _portfolios = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchPortfolios();
  }

  Future<void> _fetchPortfolios() async {
    if (_portfolios.isEmpty && mounted) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    } else if (mounted) {
      setState(() => _error = null);
    }

    try {
      final list = await _dataSource.getPortfolios(token: widget.token);
      if (mounted) {
        setState(() {
          _portfolios = list;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          if (_portfolios.isEmpty) {
            _error = e.toString().replaceFirst('Exception: ', '');
          }
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _openCreatePortfolio() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CreatePortfolioPage(token: widget.token),
      ),
    );
    if (created == true) {
      _fetchPortfolios();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Portfolios & Feed',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 20,
                letterSpacing: -0.3,
              ),
            ),
            SizedBox(height: 2),
            Text(
              'Discover public showcases & interact',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
              ),
            ),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            child: InkWell(
              onTap: _openCreatePortfolio,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add_rounded, size: 18, color: Color(0xFF070B14)),
                    SizedBox(width: 4),
                    Text(
                      'Post',
                      style: TextStyle(
                        color: Color(0xFF070B14),
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _fetchPortfolios,
        color: AppColors.primary,
        backgroundColor: AppColors.surfaceCard,
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading && _portfolios.isEmpty) {
      return const VaultShimmerList(itemCount: 4, itemHeight: 150);
    }

    if (_error != null && _portfolios.isEmpty) {
      return VaultErrorState(
        title: 'Could not load portfolios',
        message: _error!,
        onRetry: _fetchPortfolios,
      );
    }

    if (_portfolios.isEmpty) {
      return VaultEmptyState(
        icon: Icons.auto_awesome_mosaic_rounded,
        title: 'No Portfolios Yet',
        message:
            'Create and publish your first portfolio post to showcase your documents and credentials to the community.',
        actionLabel: 'Create Portfolio',
        onAction: _openCreatePortfolio,
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
      itemCount: _portfolios.length,
      separatorBuilder: (_, _) => const SizedBox(height: 16),
      itemBuilder: (context, index) {
        final portfolio = _portfolios[index];
        return RepaintBoundary(
          child: PortfolioCard(
            token: widget.token,
            portfolio: portfolio,
            currentUserId: widget.userEmail,
            onPortfolioUpdated: _fetchPortfolios,
          ),
        );
      },
    );
  }
}
