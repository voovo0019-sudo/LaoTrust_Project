import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app_localizations.dart';
import '../../../core/firebase_service.dart';
import '../../../core/quick_job_triple_map_builder.dart';
import '../../../core/theme.dart';
import '../../../core/translation_mapper.dart';
import '../../../data/firestore_schema.dart';
import '../../../services/auth_service.dart';
import '../../../services/firebase_service.dart';
import '../../jobs/job_detail_dialog.dart';
import '../../jobs/job_display.dart';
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
                            onTap: () => showJobDetailDialog(context, job),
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
                                          jobPlaceLine(job, location, lang),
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
                                        onPressed: expired ? null : () => showJobDetailDialog(context, job),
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

