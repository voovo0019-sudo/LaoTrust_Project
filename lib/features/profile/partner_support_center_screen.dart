// =============================================================================
// v1.3: 신뢰 검문소 — 라오트러스트 파트너 지원 (신분증·자격증·포트폴리오 업로드)
// 지사장님 검수 파이프라인 연동 시 Firestore/Cloud Functions 참고.
// =============================================================================

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import '../../core/app_localizations.dart';
import '../../core/firebase_service.dart';
import '../../firebase_options.dart';
import 'package:firebase_storage/firebase_storage.dart';
import '../../core/theme.dart';

const String partnerSupportCenterRouteName = '/partner-support-center';

class PartnerSupportCenterScreen extends StatefulWidget {
  const PartnerSupportCenterScreen({super.key});

  @override
  State<PartnerSupportCenterScreen> createState() => _PartnerSupportCenterScreenState();
}

class _PartnerSupportCenterScreenState extends State<PartnerSupportCenterScreen> {
  final ImagePicker _picker = ImagePicker();

  XFile? _idImage;
  XFile? _certImage;
  final List<XFile> _portfolioImages = <XFile>[];

  String? _idDownloadUrl;
  String? _certDownloadUrl;
  final List<String> _portfolioDownloadUrls = <String>[];

  bool _isUploading = false;

  bool get _idUploaded => _idImage != null;
  bool get _certUploaded => _certImage != null;
  bool get _portfolioUploaded => _portfolioImages.isNotEmpty;

  bool get _canSubmitForReview => _idUploaded || _certUploaded || _portfolioUploaded;

  String? get _uid => auth.currentUser?.uid;

  Reference _refFor({required String type, int? index}) {
    final uid = _uid ?? 'anonymous';
    final ts = DateTime.now().millisecondsSinceEpoch;
    late final FirebaseStorage storage;
    if (kIsWeb) {
      final webBucket = DefaultFirebaseOptions.web.storageBucket;
      storage = (webBucket != null && webBucket.isNotEmpty)
          ? FirebaseStorage.instanceFor(bucket: webBucket)
          : FirebaseStorage.instance;
    } else {
      storage = FirebaseStorage.instance;
    }
    if (type == 'portfolio') {
      final i = index ?? _portfolioImages.length;
      return storage.ref('partner_support/$uid/portfolio_${i}_$ts.jpg');
    }
    return storage.ref('partner_support/$uid/${type}_$ts.jpg');
  }

  Future<String?> _uploadToStorage(XFile file, {required String type, int? index}) async {
    if (!isFirebaseEnabled) return null;
    // Auth 사전 검증
    final user = auth.currentUser;
    if (user == null || user.isAnonymous) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n('partner_upload_failed')),
            backgroundColor: Colors.red,
          ),
        );
      }
      return null;
    }
    final ref = _refFor(type: type, index: index);
    final metadata = SettableMetadata(contentType: 'image/jpeg');
    try {
      if (kIsWeb) {
        final bytes = await file.readAsBytes();
        await ref.putData(bytes, metadata).timeout(const Duration(seconds: 15));
      } else {
        await ref.putFile(File(file.path), metadata).timeout(const Duration(seconds: 15));
      }
      return await ref.getDownloadURL().timeout(const Duration(seconds: 10));
    } catch (e) {
      debugPrint('[Storage] partner upload failed: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n('partner_upload_failed')),
            backgroundColor: Colors.red,
          ),
        );
      }
      return null;
    }
  }

  Future<void> _deleteFromStorageByUrl(String? url) async {
    if (!isFirebaseEnabled) return;
    if (url == null || url.isEmpty) return;
    try {
      final ref = FirebaseStorage.instance.refFromURL(url);
      await ref.delete();
    } catch (_) {
      // Ignore: file may already be deleted or URL invalid.
    }
  }

  void _toggleOffIfUploaded(String type) {
    setState(() {
      if (type == 'id') {
        _idImage = null;
        _idDownloadUrl = null;
      }
      if (type == 'cert') {
        _certImage = null;
        _certDownloadUrl = null;
      }
      if (type == 'portfolio') {
        _portfolioImages.clear();
        _portfolioDownloadUrls.clear();
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.l10n('partner_upload_removed')),
        backgroundColor: AppTheme.primary,
      ),
    );
  }

  /// 위저드와 동일: 네이티브 피커만 await, 로컬 프리뷰는 즉시 setState. 스토리지 업로드는 백그라운드.
  Future<void> _pickFromGallery(String type) async {
    if (type == 'portfolio') {
      final remaining = (5 - _portfolioImages.length).clamp(0, 5);
      if (remaining <= 0) return;
      final images = await _picker.pickMultiImage(imageQuality: 85);
      if (!mounted) return;
      if (images.isEmpty) return;
      final picked = images.take(remaining).toList();
      setState(() => _portfolioImages.addAll(picked));
      if (isFirebaseEnabled) {
        for (final f in picked) {
          final idx = _portfolioImages.indexOf(f);
          _uploadToStorage(f, type: 'portfolio', index: idx).then((url) {
            if (!mounted || url == null) return;
            setState(() => _portfolioDownloadUrls.add(url));
          });
        }
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n('partner_upload_success')),
          backgroundColor: AppTheme.primary,
        ),
      );
      return;
    }
    final image = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (!mounted) return;
    if (image == null) return;
    if (type == 'id') {
      setState(() => _idImage = image);
      _uploadToStorage(image, type: 'id').then((url) {
        if (!mounted || url == null) return;
        setState(() => _idDownloadUrl = url);
      });
    } else if (type == 'cert') {
      setState(() => _certImage = image);
      _uploadToStorage(image, type: 'cert').then((url) {
        if (!mounted || url == null) return;
        setState(() => _certDownloadUrl = url);
      });
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.l10n('partner_upload_success')),
        backgroundColor: AppTheme.primary,
      ),
    );
  }

  Future<void> _pickFromCamera(String type) async {
    if (type == 'portfolio' && _portfolioImages.length >= 5) return;
    final image = await _picker.pickImage(source: ImageSource.camera, imageQuality: 85);
    if (!mounted) return;
    if (image == null) return;
    if (type == 'id') {
      setState(() => _idImage = image);
      _uploadToStorage(image, type: 'id').then((url) {
        if (!mounted || url == null) return;
        setState(() => _idDownloadUrl = url);
      });
    } else if (type == 'cert') {
      setState(() => _certImage = image);
      _uploadToStorage(image, type: 'cert').then((url) {
        if (!mounted || url == null) return;
        setState(() => _certDownloadUrl = url);
      });
    } else if (type == 'portfolio') {
      setState(() => _portfolioImages.add(image));
      final idx = _portfolioImages.length - 1;
      _uploadToStorage(image, type: 'portfolio', index: idx).then((url) {
        if (!mounted || url == null) return;
        setState(() => _portfolioDownloadUrls.add(url));
      });
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.l10n('partner_upload_success')),
        backgroundColor: AppTheme.primary,
      ),
    );
  }

  Future<void> _showPickMenu(String type) async {
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: Text(context.l10n('partner_pick_gallery')),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pickFromGallery(type);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: Text(context.l10n('partner_pick_camera')),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pickFromCamera(type);
                },
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(context.l10n('confirm')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _thumb(XFile file, {required VoidCallback onRemove}) {
    final img = kIsWeb ? Image.network(file.path, fit: BoxFit.cover) : Image.file(File(file.path), fit: BoxFit.cover);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(width: 44, height: 44, child: img),
        ),
        Positioned(
          right: -6,
          top: -6,
          child: InkWell(
            onTap: onRemove,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppTheme.primary, width: 1.2),
              ),
              child: const Icon(Icons.close, size: 14, color: AppTheme.primary),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n('partner_support_center_title')),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildInfoCard(),
            const SizedBox(height: 24),
            _buildUploadSection(
              context.l10n('partner_upload_id'),
              context.l10n('partner_upload_id_hint'),
              Icons.badge,
              _idUploaded,
              type: 'id',
            ),
            const SizedBox(height: 16),
            _buildUploadSection(
              context.l10n('partner_upload_cert'),
              context.l10n('partner_upload_cert_hint'),
              Icons.card_membership,
              _certUploaded,
              type: 'cert',
            ),
            const SizedBox(height: 16),
            _buildUploadSection(
              context.l10n('partner_upload_portfolio'),
              context.l10n('partner_upload_portfolio_hint'),
              Icons.photo_library,
              _portfolioUploaded,
              type: 'portfolio',
            ),
            const SizedBox(height: 32),
            if (_canSubmitForReview)
              ElevatedButton(
                onPressed: _isUploading
                    ? null
                    : () async {
                        final scaffoldMessenger = ScaffoldMessenger.of(context); // await 전에 저장
                        final navigator = Navigator.of(context); // await 전에 저장
                        final l10n = context.l10n; // await 전에 저장
                        // 업로드 완료 여부 확인
                        final hasLocal = _idImage != null ||
                            _certImage != null ||
                            _portfolioImages.isNotEmpty;
                        final hasUploaded = _idDownloadUrl != null ||
                            _certDownloadUrl != null ||
                            _portfolioDownloadUrls.isNotEmpty;

                        if (hasLocal && !hasUploaded) {
                          // 로컬엔 있는데 Storage엔 없음 = 업로드 실패 상태
                          // 재시도
                          setState(() => _isUploading = true);
                          try {
                            if (_idImage != null && _idDownloadUrl == null) {
                              final url =
                                  await _uploadToStorage(_idImage!, type: 'id');
                              if (mounted && url != null) {
                                setState(() => _idDownloadUrl = url);
                              }
                            }
                            if (_certImage != null &&
                                _certDownloadUrl == null) {
                              final url = await _uploadToStorage(_certImage!,
                                  type: 'cert');
                              if (mounted && url != null) {
                                setState(() => _certDownloadUrl = url);
                              }
                            }
                            if (_portfolioImages.isNotEmpty &&
                                _portfolioDownloadUrls.isEmpty) {
                              for (var i = 0;
                                  i < _portfolioImages.length;
                                  i++) {
                                final url = await _uploadToStorage(
                                    _portfolioImages[i],
                                    type: 'portfolio',
                                    index: i);
                                if (mounted && url != null) {
                                  setState(
                                      () => _portfolioDownloadUrls.add(url));
                                }
                              }
                            }
                          } finally {
                            if (mounted) {
                              setState(() => _isUploading = false);
                            }
                          }
                          // 재시도 후에도 실패면 안내
                          final stillFailed = _idDownloadUrl == null &&
                              _certDownloadUrl == null &&
                              _portfolioDownloadUrls.isEmpty;
                          if (stillFailed && mounted) {
                            scaffoldMessenger.showSnackBar(
                              SnackBar(
                                content: Text(l10n('partner_upload_failed')),
                                backgroundColor: Colors.red,
                              ),
                            );
                            return;
                          }
                        }
                        if (!context.mounted) return;
                        showDialog(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(28),
                            ),
                            content: Text(
                                l10n('partner_review_complete_message')),
                            actions: [
                              TextButton(
                                onPressed: () {
                                  Navigator.of(ctx).pop();
                                  navigator.popUntil((route) => route.isFirst);
                                },
                                child: Text(l10n('confirm')),
                              ),
                            ],
                          ),
                        );
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(28),
                  ),
                ),
                child: _isUploading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : Text(context.l10n('partner_submit_for_review')),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppTheme.primary.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, color: AppTheme.primary, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              context.l10n('partner_support_center_info'),
              style: const TextStyle(
                color: AppTheme.primary,
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUploadSection(
    String title,
    String hint,
    IconData icon,
    bool uploaded,
    {required String type}
  ) {
    final preview = switch (type) {
      'id' => _idImage,
      'cert' => _certImage,
      _ => null,
    };
    return InkWell(
      onTap: () {
        if (uploaded) {
          _toggleOffIfUploaded(type);
          return;
        }
        _showPickMenu(type);
      },
      borderRadius: BorderRadius.circular(28),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: AppTheme.primary.withValues(alpha: 0.06),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppTheme.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: AppTheme.primary, size: 26),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    hint,
                    style: TextStyle(
                      color: Colors.grey.shade600,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            if (type == 'portfolio' && _portfolioImages.isNotEmpty)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final f in _portfolioImages.take(2))
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: _thumb(
                        f,
                        onRemove: () {
                          final idx = _portfolioImages.indexOf(f);
                          String? urlToDelete;
                          if (idx >= 0 && idx < _portfolioDownloadUrls.length) {
                            urlToDelete = _portfolioDownloadUrls[idx];
                          }
                          setState(() {
                            _portfolioImages.remove(f);
                            if (idx >= 0 && idx < _portfolioDownloadUrls.length) {
                              _portfolioDownloadUrls.removeAt(idx);
                            }
                          });
                          _deleteFromStorageByUrl(urlToDelete);
                          if (_portfolioImages.isEmpty) _toggleOffIfUploaded('portfolio');
                        },
                      ),
                    ),
                  if (_portfolioImages.length > 2)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Text(
                        '+${_portfolioImages.length - 2}',
                        style: const TextStyle(color: AppTheme.textPrimary, fontWeight: FontWeight.bold),
                      ),
                    ),
                ],
              )
            else if (preview != null)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: _thumb(
                  preview,
                  onRemove: () {
                    final urlToDelete = type == 'id' ? _idDownloadUrl : _certDownloadUrl;
                    _toggleOffIfUploaded(type);
                    _deleteFromStorageByUrl(urlToDelete);
                  },
                ),
              )
            else
              const Icon(Icons.upload_file, color: AppTheme.primary, size: 26),
          ],
        ),
      ),
    );
  }
}
