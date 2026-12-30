import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app_localizations.dart';
import '../../../core/firebase_service.dart';
import '../../../core/lao_regions.dart';
import '../../../core/quick_job_triple_map_builder.dart';
import '../../../core/theme.dart';
import '../../../core/translation_mapper.dart';
import '../../../data/firestore_schema.dart';
import '../../../services/auth_service.dart';
import '../../../services/firebase_service.dart';
import 'section_title_style.dart';

/// v13.9: 급구 표시는 [pickQuickJobI18nForDisplay](힐링 포함) — EN/LO 한글 숨김 유지.
class QuickJobsSection extends StatefulWidget {
  const QuickJobsSection({
    super.key,
    required this.firebaseService,
  });

  final FirebaseService firebaseService;

  @override
  State<QuickJobsSection> createState() => _QuickJobsSectionState();
}

class _QuickJobsSectionState extends State<QuickJobsSection> {
  final List<Map<String, dynamic>> _localJobs = <Map<String, dynamic>>[];
  Stream<List<Map<String, dynamic>>>? _jobsStream;

  Future<List<Map<String, dynamic>>>? _quickJobsCachedFuture;
  String _quickJobsCachedAuthKey = '\u0000';

  @override
  void initState() {
    super.initState();
    _jobsStream = widget.firebaseService.watchQuickJobs();
  }

  // ignore: unused_element
  Future<List<Map<String, dynamic>>> _quickJobsFutureForCurrentAuth() {
    final key = auth.currentUser?.uid ?? '';
    if (_quickJobsCachedFuture == null || _quickJobsCachedAuthKey != key) {
      _quickJobsCachedAuthKey = key;
      _quickJobsCachedFuture = widget.firebaseService.getQuickJobs();
    }
    return _quickJobsCachedFuture!;
  }

  void _invalidateQuickJobsRemoteCache() {
    _quickJobsCachedFuture = null;
    _quickJobsCachedAuthKey = '\u0000';
  }

  /// 라오 문자(ລາວ) 포함 시 Noto Sans Lao 폴백.
  TextStyle _qjTextStyle({
    double fontSize = 13,
    FontWeight? fontWeight,
    Color? color,
  }) {
    return TextStyle(
      fontFamilyFallback: AppTheme.notoSansLaoFallback,
      letterSpacing: 0.1,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
    );
  }

  static const List<Map<String, String>> _mockQuickJobs = [
    {
      'titleKey': 'job_title_restaurant_server',
      'locKey': 'location_near_vientiane_hall',
      'salaryKey': 'salary_15k_per_hour',
      'detailKey': 'job_detail_restaurant_server',
    },
    {
      'titleKey': 'job_title_simple_labor',
      'locKey': 'location_near_that_luang',
      'salaryKey': 'salary_negotiable',
      'detailKey': 'job_detail_simple_labor',
    },
    {
      'titleKey': 'job_title_cafe_part_time',
      'locKey': 'location_downtown',
      'salaryKey': 'salary_12k_per_hour',
      'detailKey': 'job_detail_cafe_part_time',
    },
    {
      'titleKey': 'job_title_event_staff',
      'locKey': 'location_downtown',
      'salaryKey': 'salary_negotiable',
      'detailKey': 'job_detail_event_staff',
    },
    {
      'titleKey': 'job_title_logistics',
      'locKey': 'location_near_that_luang',
      'salaryKey': 'salary_15k_per_hour',
      'detailKey': 'job_detail_logistics',
    },
    {
      'titleKey': 'job_title_promotion',
      'locKey': 'location_downtown',
      'salaryKey': 'salary_12k_per_hour',
      'detailKey': 'job_detail_promotion',
    },
  ];

  static const int _sampleBaseCreatedAt = 1;

  /// Zero-Pending: String·오염 맵을 읽는 즉시 heal → Pending/한글 슬롯 오염 차단.
  Map<String, dynamic> _healedTripleForDisplay(dynamic field) {
    return Map<String, dynamic>.from(healQuickJobI18nField(field));
  }

  String _displayJobTitle(BuildContext context, Map<String, dynamic> job) {
    if (job['titleKey'] != null) {
      return context.l10n(job['titleKey']!.toString().trim());
    }
    final lang = Localizations.localeOf(context).languageCode;
    final tm = job['titleMap'] ?? job[JobFields.titleI18n];
    if (tm != null) {
      return pickQuickJobI18nForDisplay(_healedTripleForDisplay(tm), lang, context);
    }
    final raw = (job['title']?.toString() ?? '').trim();
    if (raw.isEmpty) return '';
    return pickQuickJobI18nForDisplay(
      TranslationMapper.legacyTitleScalarToDisplayTriple(raw, lang),
      lang,
      context,
    );
  }

  String _displayJobLocation(BuildContext context, Map<String, dynamic> job) {
    if (job['locKey'] != null) {
      return context.l10n(job['locKey']!.toString());
    }
    final lang = Localizations.localeOf(context).languageCode;
    final m = job['locMap'] ?? job[JobFields.locationI18n];
    if (m != null) {
      return pickQuickJobI18nForDisplay(_healedTripleForDisplay(m), lang, context);
    }
    final raw = (job['loc']?.toString() ?? '').trim();
    if (raw.isEmpty) return '';
    return pickQuickJobI18nForDisplay(
      TranslationMapper.legacyLocationScalarToDisplayTriple(raw, lang),
      lang,
      context,
    );
  }

  /// 화면 표시용 장소: 지역 이름 뒤에 자세한 위치를 붙인다. 지역이 없는 예전 공고는 [detail]만.
  String _placeLine(BuildContext context, Map<String, dynamic> job, String detail) {
    final lang = Localizations.localeOf(context).languageCode;
    final region = laoRegionFullName(job[JobFields.regionId]?.toString() ?? '', lang);
    if (region.isEmpty) return detail;
    final m = job['locMap'] ?? job[JobFields.locationI18n];
    final hasDetail = m is Map && m.values.any((v) => v.toString().trim().isNotEmpty);
    return hasDetail && detail.isNotEmpty ? '$region · $detail' : region;
  }

  String _displayJobSalary(BuildContext context, Map<String, dynamic> job) {
    if (job['salaryKey'] != null) {
      return context.l10n(job['salaryKey']!.toString());
    }
    final lang = Localizations.localeOf(context).languageCode;
    final m = job['salaryMap'] ?? job[JobFields.salaryI18n];
    if (m != null) {
      return pickQuickJobI18nForDisplay(_healedTripleForDisplay(m), lang, context);
    }
    final raw = (job['salary']?.toString() ?? '').trim();
    if (raw.isEmpty) return '';
    return pickQuickJobI18nForDisplay(
      TranslationMapper.legacySalaryScalarToDisplayTriple(raw, lang),
      lang,
      context,
    );
  }

  String _displayJobDetail(BuildContext context, Map<String, dynamic> job) {
    if (job['detailKey'] != null) {
      return context.l10n(job['detailKey']!.toString().trim());
    }
    final lang = Localizations.localeOf(context).languageCode;
    final m = job['detailMap'] ?? job[JobFields.descriptionI18n];
    if (m != null) {
      return pickQuickJobI18nForDisplay(_healedTripleForDisplay(m), lang, context);
    }
    final raw = (job['detail']?.toString() ?? '').trim();
    if (raw.isEmpty) return '';
    return pickQuickJobI18nForDisplay(
      TranslationMapper.legacyDetailScalarToDisplayTriple(raw, lang),
      lang,
      context,
    );
  }

  final ScrollController _jobsScrollController = ScrollController();
  double _jobsScrollStep = 252;

  void _scrollJobsBy(double delta) {
    if (!_jobsScrollController.hasClients) return;
    final position = _jobsScrollController.position;
    final double target = (position.pixels + delta).clamp(position.minScrollExtent, position.maxScrollExtent);
    _jobsScrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  Widget _jobsArrowButton({required IconData icon, required String tooltip, required VoidCallback? onTap}) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppTheme.background,
        shape: const CircleBorder(side: BorderSide(color: AppTheme.line)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, color: onTap == null ? AppTheme.inputBorder : AppTheme.textPrimary),
          ),
        ),
      ),
    );
  }

  Widget _buildJobsArrows(BuildContext context) {
    return AnimatedBuilder(
      animation: _jobsScrollController,
      builder: (context, _) {
        bool canPrevious = false;
        bool canNext = true;
        if (_jobsScrollController.hasClients && _jobsScrollController.position.hasContentDimensions) {
          final position = _jobsScrollController.position;
          canPrevious = position.pixels > position.minScrollExtent + 1;
          canNext = position.pixels < position.maxScrollExtent - 1;
        }
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _jobsArrowButton(
              icon: Icons.chevron_left,
              tooltip: MaterialLocalizations.of(context).previousPageTooltip,
              onTap: canPrevious ? () => _scrollJobsBy(-_jobsScrollStep) : null,
            ),
            const SizedBox(width: AppTheme.space8),
            _jobsArrowButton(
              icon: Icons.chevron_right,
              tooltip: MaterialLocalizations.of(context).nextPageTooltip,
              onTap: canNext ? () => _scrollJobsBy(_jobsScrollStep) : null,
            ),
          ],
        );
      },
    );
  }

  Widget _dialogBody({required double padding, required Widget child}) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: SingleChildScrollView(
        padding: EdgeInsets.all(padding),
        child: child,
      ),
    );
  }

  int _createdAtMillis(dynamic v) {
    if (v is Timestamp) return v.millisecondsSinceEpoch;
    if (v is DateTime) return v.millisecondsSinceEpoch;
    if (v is int) return v;
    if (v is num) return v.toInt();
    return 0;
  }

  bool _isOwnJob(Map<String, dynamic> job) {
    if (job['isSample'] == true) return false;
    final docId = job['documentId']?.toString();
    if (docId == null || docId.isEmpty) return false;
    final ownerKey = employerIdForCurrentSession();
    if (ownerKey == null) return false;
    return job['employerId']?.toString() == ownerKey;
  }

  Future<void> _promptLoginRequired(BuildContext context) async {
    final goProfile = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusCard)),
        title: Text(context.l10n('quick_job_login_required_title')),
        content: Text(context.l10n('quick_job_login_required_message')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(context.l10n('quick_job_dialog_cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(context.l10n('quick_job_go_to_profile')),
          ),
        ],
      ),
    );
    if (!context.mounted) return;
    if (goProfile == true) {
      setPostLoginRedirect('/quick_job_post');
      context.push('/login');
    }
  }

  Future<void> _deleteJobAfterConfirm(BuildContext context, String documentId) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusCard)),
        title: Text(context.l10n('quick_job_delete_confirm_title')),
        content: Text(context.l10n('quick_job_delete_confirm_message')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(context.l10n('quick_job_dialog_cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppTheme.danger),
            child: Text(context.l10n('quick_job_delete_action')),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await widget.firebaseService.deleteQuickJobDocument(documentId);
      _localJobs.removeWhere((e) => e['documentId'] == documentId);
      if (context.mounted) {
        _invalidateQuickJobsRemoteCache();
        setState(() {});
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n('quick_job_save_failed'))),
        );
      }
    }
  }

  void _openEditJob(
    BuildContext context, {
    required Map<String, dynamic> job,
    required String title,
    required String location,
    required String salary,
    required String detail,
    required DateTime deadlineAt,
  }) {
    context.push(
      '/quick_job_post',
      extra: <String, dynamic>{
        'documentId': job['documentId'],
        'title': title,
        'location': location,
        'salary': salary,
        'detail': detail,
        'deadline': deadlineAt,
        'contact': job['contact']?.toString() ?? '',
        'jobType': (job['tag'] ?? job[JobFields.jobType])?.toString(),
        'regionId': job[JobFields.regionId]?.toString(),
      },
    );
  }

  @override
  void dispose() {
    _jobsScrollController.dispose();
    super.dispose();
  }

  /// 상세 모달: Pending 문구 대신 ko·en 등 안전한 표시값.
  String _safeDisplay(dynamic fieldValue, String currentLang) {
    if (fieldValue == null) return '';

    if (fieldValue is Map) {
      final localized = fieldValue[currentLang]?.toString().trim() ?? '';
      if (localized.isNotEmpty) return localized;
      final ko = fieldValue['ko']?.toString().trim() ?? '';
      if (ko.isNotEmpty) return ko;
      final en = fieldValue['en']?.toString().trim() ?? '';
      return en;
    }

    final s = fieldValue.toString().trim();
    if (s.isEmpty) return '';
    if (s.toLowerCase().contains('pending')) return '';
    return s;
  }

  void _showQuickJobDetailsDialog({
    required BuildContext context,
    required Map<String, dynamic> job,
  }) {
    showDialog(
      context: context,
      builder: (ctx) {
        final lang = Localizations.localeOf(ctx).languageCode;
        final titleLine = job['titleKey'] != null
            ? ctx.l10n(job['titleKey']!.toString().trim())
            : _safeDisplay(job['titleMap'] ?? job[JobFields.titleI18n] ?? job['title'], lang);
        final locationLine = job['locKey'] != null
            ? ctx.l10n(job['locKey']!.toString())
            : _safeDisplay(job['locMap'] ?? job[JobFields.locationI18n] ?? job['loc'], lang);
        final salaryLine = job['salaryKey'] != null
            ? ctx.l10n(job['salaryKey']!.toString())
            : _safeDisplay(job['salaryMap'] ?? job[JobFields.salaryI18n] ?? job['salary'], lang);
        final detailLine = job['detailKey'] != null
            ? ctx.l10n(job['detailKey']!.toString().trim())
            : _safeDisplay(job['detailMap'] ?? job[JobFields.descriptionI18n] ?? job['detail'], lang);
        DateTime? dl;
        final tRaw = job['deadlineAt'];
        if (tRaw is DateTime) {
          dl = tRaw;
        } else if (tRaw is Timestamp) {
          dl = tRaw.toDate();
        } else if (tRaw is int) {
          dl = DateTime.fromMillisecondsSinceEpoch(tRaw);
        }
        final remaining = dl?.difference(DateTime.now());
        final remH = remaining != null ? remaining.inMinutes / 60.0 : null;
        final urgent = remH != null && remH < 3;
        final deadlineText = remaining == null
            ? ''
            : (remaining.isNegative
                ? ctx.l10n('job_deadline_passed')
                : ctx.l10n('job_deadline_left').replaceAll('{h}', remH!.toStringAsFixed(0)));
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusCard)),
          child: _dialogBody(
            padding: 20,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titleLine, style: const TextStyle(fontSize: 18, height: 1.5, fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
                if (deadlineText.isNotEmpty) ...[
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
                        Icon(Icons.access_time, size: 13, color: urgent ? AppTheme.danger : AppTheme.textSecondary),
                        const SizedBox(width: 4),
                        Text(deadlineText, style: TextStyle(fontSize: 12, color: urgent ? AppTheme.danger : AppTheme.textSecondary)),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: AppTheme.primarySoft, borderRadius: BorderRadius.circular(AppTheme.radiusCard)),
                  child: Column(
                    children: [
                      Text(kQuickJobUiText['wage_label']?[lang] ?? 'Pay', style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                      const SizedBox(height: 2),
                      Text(salaryLine, textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, height: 1.5, fontWeight: FontWeight.w700, color: AppTheme.primary)),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                // 마감일시 표시 (dl이 있을 때만)
                if (dl != null) ...[
                  Row(
                    children: [
                      const Icon(Icons.calendar_today_outlined, size: 16, color: AppTheme.textSecondary),
                      const SizedBox(width: 6),
                      Text(
                        '${dl.year}-${dl.month.toString().padLeft(2, '0')}-${dl.day.toString().padLeft(2, '0')} ${dl.hour.toString().padLeft(2, '0')}:${dl.minute.toString().padLeft(2, '0')}',
                        style: _qjTextStyle(fontSize: 14, color: AppTheme.textSecondary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
                Row(
                  children: [
                    const Icon(Icons.location_on_outlined, size: 16, color: AppTheme.textSecondary),
                    const SizedBox(width: 6),
                    Expanded(child: Text('${ctx.l10n('location')}: ${_placeLine(ctx, job, locationLine)}', style: _qjTextStyle(fontSize: 14))),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.assignment_outlined, size: 16, color: AppTheme.textSecondary),
                    const SizedBox(width: 6),
                    Expanded(child: Text('${ctx.l10n('detail')}: $detailLine', style: _qjTextStyle(fontSize: 14))),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: Text(ctx.l10n('quick_job_dialog_cancel')),
                    ),
                    const Spacer(),
                    ElevatedButton(
                      onPressed: () async {
                        final lang = Localizations.localeOf(ctx).languageCode;

                        // 샘플 공고 차단
                        if (job['isSample'] == true) {
                          Navigator.of(ctx).pop();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(kQuickJobUiText['apply_sample_job']?[lang] ?? 'This is a sample listing.'),
                              duration: const Duration(seconds: 3),
                            ),
                          );
                          return;
                        }

                        // ① 로그인 확인
                        final currentUser = auth.currentUser;
                        if (currentUser == null) {
                          Navigator.of(ctx).pop();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(kQuickJobUiText['apply_login_required']?[lang] ?? 'Please login')),
                          );
                          return;
                        }

                        // ② 본인 공고 확인
                        final employerId = job[JobFields.employerId]?.toString() ?? '';
                        if (employerId == currentUser.uid) {
                          Navigator.of(ctx).pop();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(kQuickJobUiText['apply_own_job']?[lang] ?? 'Cannot apply to your own job')),
                          );
                          return;
                        }

                        // ③ 중복 지원 확인
                        final jobId = job['documentId']?.toString() ?? '';
                        if (jobId.isNotEmpty) {
                          final existing = await FirebaseFirestore.instance
                              .collection(kColApplications)
                              .where(ApplicationFields.jobId, isEqualTo: jobId)
                              .where(ApplicationFields.applicantId, isEqualTo: currentUser.uid)
                              .limit(1)
                              .get();
                          if (existing.docs.isNotEmpty) {
                            if (ctx.mounted) {
                              Navigator.of(ctx).pop();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(kQuickJobUiText['apply_already']?[lang] ?? 'Already applied')),
                              );
                            }
                            return;
                          }
                        }

                        // ④ Firestore applications 저장
                        try {
                          await FirebaseFirestore.instance
                              .collection(kColApplications)
                              .add({
                            ApplicationFields.jobId: jobId,
                            ApplicationFields.applicantId: currentUser.uid,
                            ApplicationFields.employerId: employerId,
                            ApplicationFields.jobTitleI18n: Map<String, dynamic>.from(
                                job['titleMap'] as Map? ?? {'ko': '', 'en': '', 'lo': ''}),
                            ApplicationFields.status: kAppStatusPending,
                            ApplicationFields.createdAt: FieldValue.serverTimestamp(),
                          });
                        } catch (e) {
                          if (ctx.mounted) {
                            Navigator.of(ctx).pop();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Error: $e')),
                            );
                          }
                          return;
                        }

                        // ⑤ 구인자 연락처 가져오기
                        final contact = job['contact']?.toString() ?? '';

                        // ⑥ 완료 다이얼로그
                        if (ctx.mounted) {
                          Navigator.of(ctx).pop();
                          await showDialog<void>(
                            context: context,
                            builder: (dCtx) {
                              final dLang = Localizations.localeOf(dCtx).languageCode;
                              return Dialog(
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusCard)),
                                child: _dialogBody(
                                  padding: 24,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 64,
                                        height: 64,
                                        decoration: const BoxDecoration(
                                          color: AppTheme.primarySoft,
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(Icons.check_circle_outline, color: AppTheme.primary, size: 36),
                                      ),
                                      const SizedBox(height: 16),
                                      Text(
                                        kQuickJobUiText['apply_success_title']?[dLang] ?? 'Applied! 🎉',
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(fontSize: 22, height: 1.5, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        kQuickJobUiText['apply_success_body']?[dLang] ?? 'The employer will contact you soon 😊',
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(fontSize: 14, height: 1.5, color: AppTheme.textSecondary),
                                      ),
                                      if (contact.isNotEmpty) ...[
                                        const SizedBox(height: 16),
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
                                                kQuickJobUiText['apply_contact_label']?[dLang] ?? 'Employer Contact',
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
                                                      style: const TextStyle(fontSize: 16, height: 1.5, fontWeight: FontWeight.w700, color: AppTheme.primary),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      ] else ...[
                                        const SizedBox(height: 16),
                                        Text(
                                          kQuickJobUiText['apply_no_contact']?[dLang] ?? 'No contact info',
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(fontSize: 14, height: 1.5, color: AppTheme.textSecondary),
                                        ),
                                      ],
                                      const SizedBox(height: 20),
                                      SizedBox(
                                        width: double.infinity,
                                        child: ElevatedButton(
                                          onPressed: () => Navigator.of(dCtx).pop(),
                                          child: Text(
                                            dCtx.l10n('confirm'),
                                            style: _qjTextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          );
                        }
                      },
                      child: Text(
                        kQuickJobUiText['apply_now']?[lang] ?? 'Apply now',
                        style: _qjTextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                context.l10n('section_quick_jobs'),
                style: kHomeSectionTitleTextStyle,
              ),
            ),
            _buildJobsArrows(context),
          ],
        ),
        const SizedBox(height: AppTheme.space8),
        _buildPremiumPostCard(context),
        const SizedBox(height: 10),
        StreamBuilder(
          stream: auth.authStateChanges(),
          builder: (context, __) {
            return StreamBuilder<List<Map<String, dynamic>>>(
              stream: _jobsStream,
              builder: (context, snapshot) {
            final remote = snapshot.data ?? const <Map<String, dynamic>>[];

            // 서버 목록에 올라온 공고는 임시 카드를 치워 같은 공고가 두 번 보이지 않게 한다.
            final remoteIds = remote.map((e) => e['documentId']).toSet();
            _localJobs.removeWhere((e) => remoteIds.contains(e['documentId']));

            final realJobs = <Map<String, dynamic>>[
              ..._localJobs.map((e) => {...e, 'isSample': false}),
              ...remote.map((e) => {...e, 'isSample': false}),
            ];

            realJobs.sort((a, b) {
              final aNum = _createdAtMillis(a['createdAt']);
              final bNum = _createdAtMillis(b['createdAt']);
              return bNum.compareTo(aNum);
            });

            final sampleJobs = _mockQuickJobs.asMap().entries.map((entry) {
              final i = entry.key;
              final m = entry.value;
              return <String, dynamic>{
                'titleKey': m['titleKey'],
                'locKey': m['locKey'],
                'salaryKey': m['salaryKey'],
                'detailKey': m['detailKey'],
                'isSample': true,
                'createdAt': _sampleBaseCreatedAt + i,
              };
            }).toList();

            final allJobs = <Map<String, dynamic>>[
              ...realJobs,
              ...sampleJobs,
            ];
            final DateTime nowForSort = DateTime.now();
            bool isExpiredJob(Map<String, dynamic> j) {
              final t = j['deadlineAt'];
              DateTime? d;
              if (t is DateTime) {
                d = t;
              } else if (t is Timestamp) {
                d = t.toDate();
              } else if (t is int) {
                d = DateTime.fromMillisecondsSinceEpoch(t);
              }
              return d != null && d.isBefore(nowForSort);
            }

            final jobs = <Map<String, dynamic>>[
              ...allJobs.where((j) => !isExpiredJob(j)),
              ...allJobs.where(isExpiredJob),
            ];
            return LayoutBuilder(
              builder: (context, constraints) {
                final bool wide = constraints.maxWidth >= 900;
                final double cardWidth = wide
                    ? (constraints.maxWidth - AppTheme.space12 * 2) / 3
                    : 240.0;
                _jobsScrollStep = cardWidth + AppTheme.space12;
                final Widget jobList = SizedBox(
                  height: 252,
                  child: ListView.separated(
                    controller: _jobsScrollController,
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.zero,
                    itemCount: jobs.length,
                    separatorBuilder: (context, index) => const SizedBox(width: AppTheme.space12),
                    itemBuilder: (context, index) {
                      final job = jobs[index];
                      final bool isSample = job['isSample'] == true;
                      DateTime? deadlineAt;
                      if (job['deadlineAt'] != null) {
                        final t = job['deadlineAt'];
                        if (t is DateTime) {
                          deadlineAt = t;
                        } else if (t is Timestamp) {
                          deadlineAt = t.toDate();
                        } else if (t is int) {
                          deadlineAt = DateTime.fromMillisecondsSinceEpoch(t);
                        }
                      }
                      if (deadlineAt == null && isSample) {
                        deadlineAt = DateTime.now().add(Duration(hours: 2 + (index % 6) * 3));
                      } else {
                        deadlineAt ??= DateTime.now().add(Duration(hours: 2 + index * 3));
                      }
                      final DateTime deadlineResolved = deadlineAt;
                      final now = DateTime.now();
                      final remaining = deadlineResolved.difference(now);
                      const totalHours = 24.0;
                      final remainingHours = remaining.inMinutes / 60.0;
                      final progress = (remainingHours / totalHours).clamp(0.0, 1.0);
                      final bool expired = remaining.isNegative;
                      final title = _displayJobTitle(context, job);
                      final location = _displayJobLocation(context, job);
                      final salary = _displayJobSalary(context, job);
                      final detail = _displayJobDetail(context, job);
                      final bool ownJob = _isOwnJob(job);
                      final lang = Localizations.localeOf(context).languageCode;

                      return SizedBox(
                        width: cardWidth,
                        child: Material(
                          color: AppTheme.background,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                            side: const BorderSide(color: AppTheme.line),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => _showQuickJobDetailsDialog(context: context, job: job),
                            child: Padding(
                              padding: const EdgeInsets.all(AppTheme.space16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: expired ? AppTheme.surfaceSubtle : AppTheme.successBg,
                                          borderRadius: BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          expired
                                              ? context.l10n('job_deadline_passed')
                                              : (kQuickJobUiText['recruiting']?[lang] ?? 'Recruiting'),
                                          style: _qjTextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: expired ? AppTheme.textSecondary : AppTheme.successText,
                                          ),
                                        ),
                                      ),
                                      if (!expired) ...[
                                        const SizedBox(width: 8),
                                        Flexible(
                                          child: Text(
                                            context.t('job_deadline_left').replaceAll('{h}', remainingHours.toStringAsFixed(0)),
                                            style: _qjTextStyle(
                                              fontSize: 12,
                                              color: remainingHours < 3 ? AppTheme.danger : AppTheme.textSecondary,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    title,
                                    style: _qjTextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: AppTheme.textPrimary),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    salary,
                                    style: _qjTextStyle(fontWeight: FontWeight.w700, fontSize: 17, color: AppTheme.primary),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      const Icon(Icons.location_on_outlined, size: 14, color: AppTheme.textSecondary),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          _placeLine(context, job, location),
                                          style: _qjTextStyle(fontSize: 12, color: AppTheme.textSecondary),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const Spacer(),
                                  if (ownJob)
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        IconButton(
                                          icon: const Icon(Icons.edit_outlined, color: AppTheme.textSecondary, size: 20),
                                          tooltip: context.l10n('quick_job_edit_action'),
                                          onPressed: () => _openEditJob(context, job: job, title: title, location: location, salary: salary, detail: detail, deadlineAt: deadlineResolved),
                                        ),
                                        IconButton(
                                          icon: const Icon(Icons.delete_outline, color: AppTheme.textSecondary, size: 20),
                                          tooltip: context.l10n('quick_job_delete_action'),
                                          onPressed: () {
                                            final id = job['documentId']?.toString();
                                            if (id != null && id.isNotEmpty) _deleteJobAfterConfirm(context, id);
                                          },
                                        ),
                                      ],
                                    )
                                  else
                                    SizedBox(
                                      width: double.infinity,
                                      child: ElevatedButton(
                                        onPressed: expired ? null : () => _showQuickJobDetailsDialog(context: context, job: job),
                                        child: Text(
                                          expired
                                              ? context.l10n('job_deadline_passed')
                                              : (kQuickJobUiText['apply_now']?[lang] ?? 'Apply now'),
                                          style: _qjTextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                                        ),
                                      ),
                                    ),
                                  const SizedBox(height: 8),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: LinearProgressIndicator(
                                      value: progress,
                                      minHeight: 3,
                                      backgroundColor: AppTheme.line,
                                      valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.primary),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                );
                return jobList;
              },
            );
                  },
                );
              },
            ),
      ],
    );
  }

  Widget _buildPremiumPostCard(BuildContext context) {
    return StreamBuilder(
      stream: auth.authStateChanges(),
      builder: (context, __) {
        return InkWell(
          borderRadius: BorderRadius.circular(AppTheme.radiusCard),
          onTap: () async {
            await finalizeAppAuthState();
            if (!context.mounted) return;
            if (isFirebaseEnabled && !hasRecognizedUserSession) {
              await _promptLoginRequired(context);
              return;
            }
            final result = await context.push('/quick_job_post');
            if (!context.mounted) return;
            if (result is Map<String, dynamic> && result['_firebaseHandled'] == true) {
              await Future.delayed(const Duration(milliseconds: 3000));
              if (!context.mounted) return;
              _invalidateQuickJobsRemoteCache();
              setState(() {});
              await Future.delayed(const Duration(milliseconds: 1000));
              if (!context.mounted) return;
              _invalidateQuickJobsRemoteCache();
              setState(() {});
              return;
            }
            if (result is Map<String, dynamic>) {
              setState(() {
                _localJobs.insert(0, {...result, 'isSample': false});
              });
            }
          },
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: AppTheme.space16, vertical: AppTheme.space12),
            decoration: BoxDecoration(
              color: AppTheme.surfaceSubtle,
              borderRadius: BorderRadius.circular(AppTheme.radiusCard),
              border: Border.all(color: AppTheme.line, width: 1.0),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(
                    color: AppTheme.primary,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.add, color: Colors.white, size: 22),
                ),
                const SizedBox(width: AppTheme.space12),
                Expanded(
                  child: Text(
                    context.l10n('quick_job_post_card_title'),
                    style: _qjTextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Icon(Icons.chevron_right, color: AppTheme.textSecondary),
              ],
            ),
          ),
        );
      },
    );
  }
}

