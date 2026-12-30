import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';

import '../../core/app_localizations.dart';
import '../../core/firebase_service.dart';
import '../../core/theme.dart';
import '../../core/translation_mapper.dart';
import '../../data/firestore_schema.dart';
import '../../services/public_name_service.dart';
import 'job_display.dart';

/// 공고 상세 + 지원하기. 홈의 급구 알바와 일자리 탭이 함께 쓴다.
Future<void> showJobDetailDialog(BuildContext context, Map<String, dynamic> job) {
  return showDialog<void>(context: context, builder: (_) => _JobDetailDialog(job: job));
}

String _uiText(String key, String lang) =>
    kQuickJobUiText[key]?[lang] ?? kQuickJobUiText[key]?['en'] ?? '';

Widget _dialogFrame({required double padding, required Widget child}) {
  return Dialog(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusCard)),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: SingleChildScrollView(padding: EdgeInsets.all(padding), child: child),
    ),
  );
}

class _JobDetailDialog extends StatefulWidget {
  const _JobDetailDialog({required this.job});

  final Map<String, dynamic> job;

  @override
  State<_JobDetailDialog> createState() => _JobDetailDialogState();
}

class _JobDetailDialogState extends State<_JobDetailDialog> {
  bool _applying = false;

  DateTime? get _deadline {
    final raw = widget.job['deadlineAt'];
    if (raw is DateTime) return raw;
    if (raw is Timestamp) return raw.toDate();
    if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw);
    return null;
  }

  Future<void> _apply() async {
    final job = widget.job;
    final lang = Localizations.localeOf(context).languageCode;
    final navigator = Navigator.of(context);
    final hostContext = navigator.context;
    final messenger = ScaffoldMessenger.of(context);
    final failedText = context.l10n('quick_job_save_failed');

    void closeWith(String text) {
      navigator.pop();
      messenger.showSnackBar(SnackBar(content: Text(text)));
    }

    if (job['isSample'] == true) return closeWith(_uiText('apply_sample_job', lang));
    final user = auth.currentUser;
    if (user == null) return closeWith(_uiText('apply_login_required', lang));
    if (isMyJob(job)) return closeWith(_uiText('apply_own_job', lang));
    final jobId = job['documentId']?.toString() ?? '';
    if (jobId.isEmpty) return closeWith(failedText);

    setState(() => _applying = true);
    try {
      final applications = FirebaseFirestore.instance.collection(kColApplications);
      final existing = await applications
          .where(ApplicationFields.jobId, isEqualTo: jobId)
          .where(ApplicationFields.applicantId, isEqualTo: user.uid)
          .limit(1)
          .get()
          .timeout(const Duration(seconds: 10));
      if (!mounted) return;
      if (existing.docs.isNotEmpty) return closeWith(_uiText('apply_already', lang));

      final named = await ensurePublicName(context);
      if (!mounted) return;
      if (!named) {
        setState(() => _applying = false);
        return;
      }

      await applications.add({
        ApplicationFields.jobId: jobId,
        ApplicationFields.applicantId: user.uid,
        ApplicationFields.employerId: job[JobFields.employerId]?.toString() ?? '',
        ApplicationFields.jobTitleI18n: Map<String, dynamic>.from(
            job['titleMap'] as Map? ?? const {'ko': '', 'en': '', 'lo': ''}),
        ApplicationFields.status: kAppStatusPending,
        ApplicationFields.createdAt: FieldValue.serverTimestamp(),
      }).timeout(const Duration(seconds: 10));
    } catch (e) {
      if (kDebugMode) debugPrint('지원 저장 실패: $e');
      if (mounted) closeWith(failedText);
      return;
    }
    if (!mounted) return;
    navigator.pop();
    if (!hostContext.mounted) return;
    await showDialog<void>(
      context: hostContext,
      builder: (_) => _AppliedDialog(contact: job['contact']?.toString() ?? ''),
    );
  }

  @override
  Widget build(BuildContext context) {
    final job = widget.job;
    final lang = Localizations.localeOf(context).languageCode;
    final deadline = _deadline;
    final expired = isJobExpired(deadline);
    final hoursLeft =
        deadline == null ? null : deadline.difference(DateTime.now()).inMinutes / 60.0;
    final urgent = hoursLeft != null && hoursLeft < 3;
    String two(int n) => n.toString().padLeft(2, '0');

    return _dialogFrame(
      padding: 20,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            jobText(context, job, 'title'),
            style: const TextStyle(
              fontSize: 18,
              height: 1.5,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
          if (hoursLeft != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppTheme.surfaceSubtle,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.access_time,
                    size: 13,
                    color: urgent ? AppTheme.danger : AppTheme.textSecondary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    expired
                        ? context.l10n('job_deadline_passed')
                        : context
                            .l10n('job_deadline_left')
                            .replaceAll('{h}', hoursLeft.toStringAsFixed(0)),
                    style: TextStyle(
                      fontSize: 12,
                      color: urgent ? AppTheme.danger : AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.primarySoft,
              borderRadius: BorderRadius.circular(AppTheme.radiusCard),
            ),
            child: Column(
              children: [
                Text(
                  _uiText('wage_label', lang),
                  style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                ),
                const SizedBox(height: 2),
                Text(
                  jobText(context, job, 'salary'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 22,
                    height: 1.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.primary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (deadline != null)
            _InfoRow(
              icon: Icons.calendar_today_outlined,
              text: '${deadline.year}-${two(deadline.month)}-${two(deadline.day)} '
                  '${two(deadline.hour)}:${two(deadline.minute)}',
            ),
          _InfoRow(
            icon: Icons.location_on_outlined,
            text: '${context.l10n('location')}: '
                '${jobPlaceLine(job, jobText(context, job, 'loc'), lang)}',
          ),
          _InfoRow(
            icon: Icons.assignment_outlined,
            text: '${context.l10n('detail')}: ${jobText(context, job, 'detail')}',
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(context.l10n('quick_job_dialog_cancel')),
              ),
              const Spacer(),
              if (isMyJob(job))
                Text(
                  context.l10n('job_own_post'),
                  style: const TextStyle(fontSize: 14, color: AppTheme.textSecondary),
                )
              else
                ElevatedButton(
                  onPressed: expired || _applying ? null : _apply,
                  child: _applying
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          expired
                              ? context.l10n('job_deadline_passed')
                              : _uiText('apply_now', lang),
                          style: TextStyle(fontFamilyFallback: AppTheme.notoSansLaoFallback),
                        ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 16, color: AppTheme.textSecondary),
          ),
          const SizedBox(width: 6),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 14, height: 1.5))),
        ],
      ),
    );
  }
}

class _AppliedDialog extends StatelessWidget {
  const _AppliedDialog({required this.contact});

  final String contact;

  @override
  Widget build(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    return _dialogFrame(
      padding: 24,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(color: AppTheme.primarySoft, shape: BoxShape.circle),
            child: const Icon(Icons.check_circle_outline, color: AppTheme.primary, size: 36),
          ),
          const SizedBox(height: 16),
          Text(
            _uiText('apply_success_title', lang),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 22,
              height: 1.5,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _uiText('apply_success_body', lang),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, height: 1.5, color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 16),
          if (contact.isEmpty)
            Text(
              _uiText('apply_no_contact', lang),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, height: 1.5, color: AppTheme.textSecondary),
            )
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.primarySoft,
                borderRadius: BorderRadius.circular(AppTheme.radiusCard),
              ),
              child: Column(
                children: [
                  Text(
                    _uiText('apply_contact_label', lang),
                    style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.phone_outlined, size: 16, color: AppTheme.primary),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          contact,
                          style: const TextStyle(
                            fontSize: 16,
                            height: 1.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                context.l10n('confirm'),
                style: TextStyle(fontFamilyFallback: AppTheme.notoSansLaoFallback),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
