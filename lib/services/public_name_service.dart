import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_localizations.dart';
import '../core/firebase_service.dart';
import '../core/theme.dart';
import '../data/firestore_schema.dart';

// 상대방(구인자·지원자·채팅 상대)에게 보이는 이름.
// 처음 지원하거나 공고를 올릴 때 한 번만 묻는다. 구글의 성은 본인 확인 없이 내보내지 않는다.

String _givenNameKey(String uid) => 'google_given_name_$uid';

/// 구글 로그인 직후 호출: 성을 뺀 이름을 이 기기에만 적어 둔다(이름 칸을 미리 채우는 용도).
Future<void> rememberGoogleGivenName(UserCredential credential) async {
  final uid = credential.user?.uid;
  final givenName = credential.additionalUserInfo?.profile?['given_name']?.toString().trim() ?? '';
  if (uid == null || givenName.isEmpty) return;
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(_givenNameKey(uid), givenName);
}

/// 이름이 이미 있으면 묻지 않고 true. 없으면 확인 창을 띄우고, 저장하면 true / 취소하면 false.
/// 이름이 있는지 확인하지 못했을 때는 기존 이름을 덮어쓰지 않도록 묻지 않고 true.
Future<bool> ensurePublicName(BuildContext context) async {
  final user = auth.currentUser;
  if (!isFirebaseEnabled || user == null) return true;

  String suggestion = user.displayName?.trim() ?? '';
  try {
    final doc = await firestore
        .collection(kColUsers)
        .doc(user.uid)
        .get()
        .timeout(const Duration(seconds: 5));
    final saved = doc.data()?[UserFields.displayName]?.toString().trim() ?? '';
    if (saved.isNotEmpty || doc.metadata.isFromCache) return true;
    final prefs = await SharedPreferences.getInstance();
    suggestion = prefs.getString(_givenNameKey(user.uid)) ?? suggestion;
  } catch (_) {
    return true;
  }
  if (!context.mounted) return false;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (_) => _PublicNameDialog(uid: user.uid, suggestion: suggestion),
  );
  return confirmed == true;
}

class _PublicNameDialog extends StatefulWidget {
  const _PublicNameDialog({required this.uid, required this.suggestion});

  final String uid;
  final String suggestion;

  @override
  State<_PublicNameDialog> createState() => _PublicNameDialogState();
}

class _PublicNameDialogState extends State<_PublicNameDialog> {
  late final TextEditingController _controller = TextEditingController(text: widget.suggestion);
  bool _saving = false;
  String? _errorKey;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _controller.text.trim();
    if (name.isEmpty) {
      setState(() => _errorKey = 'public_name_required');
      return;
    }
    setState(() {
      _saving = true;
      _errorKey = null;
    });
    try {
      await firestore.collection(kColUsers).doc(widget.uid).set({
        UserFields.displayName: name,
        UserFields.updatedAt: FieldValue.serverTimestamp(),
      }, SetOptions(merge: true)).timeout(const Duration(seconds: 10));
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _errorKey = 'quick_job_save_failed';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final errorKey = _errorKey;
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusCard)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.l10n('public_name_title'),
                style: const TextStyle(
                  fontSize: 18,
                  height: 1.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: AppTheme.space12),
              TextField(
                controller: _controller,
                maxLength: 30,
                enabled: !_saving,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _save(),
                decoration: InputDecoration(
                  errorText: errorKey == null ? null : context.l10n(errorKey),
                ),
              ),
              const SizedBox(height: AppTheme.space4),
              Text(
                context.l10n('public_name_help'),
                style: const TextStyle(fontSize: 14, height: 1.5, color: AppTheme.textSecondary),
              ),
              const SizedBox(height: AppTheme.space16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          context.l10n('public_name_continue'),
                          style: TextStyle(fontFamilyFallback: AppTheme.notoSansLaoFallback),
                        ),
                ),
              ),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: _saving ? null : () => Navigator.of(context).pop(false),
                  child: Text(context.l10n('quick_job_dialog_cancel')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
