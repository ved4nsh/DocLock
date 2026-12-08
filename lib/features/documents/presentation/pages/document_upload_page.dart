import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/file_utils.dart';
import '../../../../core/widgets/app_feedback.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../../../core/widgets/vault_backdrop.dart';
import '../../data/datasources/document_remote_datasource.dart';

class DocumentUploadPage extends StatefulWidget {
  final String token;

  const DocumentUploadPage({super.key, required this.token});

  @override
  State<DocumentUploadPage> createState() => _DocumentUploadPageState();
}

class _DocumentUploadPageState extends State<DocumentUploadPage>
    with SingleTickerProviderStateMixin {
  final _dataSource = DocumentRemoteDataSourceImpl();

  File? _pickedFile;
  String? _pickedFileName;
  int? _pickedFileSize;
  bool _isUploading = false;
  bool _isPublic = false;

  late final AnimationController _shakeController;
  late final Animation<double> _shakeAnimation;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _shakeAnimation = Tween<double>(begin: -8, end: 8).chain(
      CurveTween(curve: Curves.elasticIn),
    ).animate(_shakeController);
  }

  @override
  void dispose() {
    _shakeController.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: false,
      type: FileType.any,
    );
    if (result != null && result.files.single.path != null) {
      final f = File(result.files.single.path!);
      setState(() {
        _pickedFile = f;
        _pickedFileName = result.files.single.name;
        _pickedFileSize = result.files.single.size;
      });
    }
  }

  Future<void> _upload() async {
    if (_pickedFile == null) {
      _shakeController.forward(from: 0);
      AppFeedback.showSnackBar(context, 'Please select a file first', isError: true);
      return;
    }

    setState(() => _isUploading = true);
    try {
      final doc = await _dataSource.uploadDocument(
        token: widget.token,
        file: _pickedFile!,
      );
      if (_isPublic && doc.id.isNotEmpty) {
        try {
          await _dataSource.updateDocumentVisibility(
            token: widget.token,
            documentId: doc.id,
            isPublic: true,
          );
        } catch (_) {}
      }
      if (!mounted) return;
      AppFeedback.showSnackBar(context, 'Document uploaded successfully!');
      await Future.delayed(const Duration(milliseconds: 500));
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        AppFeedback.showSnackBar(
          context,
          e.toString().replaceFirst('Exception: ', ''),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: AppColors.textPrimary,
            size: 20,
          ),
          onPressed: () => Navigator.of(context).pop(false),
        ),
        title: const Text('Upload Document'),
      ),
      body: VaultBackdrop(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Add to Vault', style: AppTextStyles.heading1),
              const SizedBox(height: 8),
              const Text(
                'Select a file to encrypt and store securely in your DocLock vault.',
                style: AppTextStyles.body,
              ),
              const SizedBox(height: 28),

              // File picker area
              AnimatedBuilder(
                animation: _shakeAnimation,
                builder: (context, child) => Transform.translate(
                  offset: Offset(_pickedFile == null ? _shakeAnimation.value : 0, 0),
                  child: child,
                ),
                child: GestureDetector(
                  onTap: _isUploading ? null : _pickFile,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 260),
                    height: 200,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      gradient: _pickedFile != null
                          ? LinearGradient(
                              colors: [
                                AppColors.success.withValues(alpha: 0.08),
                                AppColors.surfaceCard,
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            )
                          : AppColors.cardGradient,
                      border: Border.all(
                        color: _pickedFile != null
                            ? AppColors.success.withValues(alpha: 0.45)
                            : AppColors.borderBright,
                        width: 1.4,
                      ),
                    ),
                    child: _pickedFile == null
                        ? _buildPickerPrompt()
                        : _buildFilePreview(),
                  ),
                ),
              ),
              const SizedBox(height: 22),

              // Security notice
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: AppColors.primary.withValues(alpha: 0.07),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.25),
                  ),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.shield_rounded, color: AppColors.primary, size: 20),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Your file will be encrypted with AES-256-GCM before storage.',
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),

              // Visibility Selector
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surfaceCard,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Document Visibility',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Choose whether to keep this document private in your vault or make it public for portfolios.',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _visibilityChoice(
                            label: 'Private (Vault)',
                            icon: Icons.lock_outline_rounded,
                            selected: !_isPublic,
                            activeColor: AppColors.primary,
                            onTap: () => setState(() => _isPublic = false),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _visibilityChoice(
                            label: 'Public (Shared)',
                            icon: Icons.public_rounded,
                            selected: _isPublic,
                            activeColor: AppColors.accent,
                            onTap: () => setState(() => _isPublic = true),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),

              GradientButton(
                label: 'Encrypt & Upload',
                icon: Icons.lock_rounded,
                isLoading: _isUploading,
                loadingText: 'Encrypting & Uploading...',
                onPressed: _upload,
              ),

              if (_pickedFile != null) ...[
                const SizedBox(height: 12),
                TextButton(
                  onPressed: _isUploading
                      ? null
                      : () => setState(() {
                            _pickedFile = null;
                            _pickedFileName = null;
                            _pickedFileSize = null;
                          }),
                  child: const Text(
                    'Choose a different file',
                    style: TextStyle(color: AppColors.textMuted),
                  ),
                ),
              ],
              const SizedBox(height: 36),
            ],
          ),
        ),
      ),
    );
  }

  Widget _visibilityChoice({
    required String label,
    required IconData icon,
    required bool selected,
    required Color activeColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: selected
              ? activeColor.withValues(alpha: 0.15)
              : AppColors.inputField,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? activeColor : AppColors.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? activeColor : AppColors.textSecondary,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: selected ? activeColor : AppColors.textSecondary,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPickerPrompt() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 68,
          height: 68,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.primary.withValues(alpha: 0.1),
            border: Border.all(
              color: AppColors.primary.withValues(alpha: 0.35),
              width: 1.4,
            ),
          ),
          child: const Icon(
            Icons.upload_file_rounded,
            color: AppColors.primary,
            size: 32,
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Tap to select a file',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'PDF, images, documents, spreadsheets\nand more supported',
          style: TextStyle(color: AppColors.textMuted, fontSize: 12),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildFilePreview() {
    final ext = (_pickedFileName ?? '').split('.').last.toUpperCase();
    final size =
        _pickedFileSize != null ? FileUtils.formatBytes(_pickedFileSize!) : '';
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 66,
          height: 66,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.success.withValues(alpha: 0.12),
            border: Border.all(
              color: AppColors.success.withValues(alpha: 0.45),
              width: 1.5,
            ),
          ),
          child: const Icon(
            Icons.check_circle_rounded,
            color: AppColors.success,
            size: 34,
          ),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            _pickedFileName ?? '',
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _pill(ext, AppColors.primary),
            if (size.isNotEmpty) ...[
              const SizedBox(width: 8),
              _pill(size, AppColors.accent),
            ],
          ],
        ),
      ],
    );
  }

  Widget _pill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        text,
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }
}
