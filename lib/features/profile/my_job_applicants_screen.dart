// =============================================================================
// 내 공고 지원자 목록 화면 — Phase 1-2
// 구인자가 본인 공고에 달린 지원자를 확인하는 화면
// =============================================================================
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/app_localizations.dart';
import '../../core/firebase_service.dart';
import '../../core/theme.dart';
import '../../data/firestore_schema.dart';
import '../../services/firebase_service.dart';
import '../jobs/job_display.dart';

class MyJobApplicantsScreen extends ConsumerWidget {
  const MyJobApplicantsScreen({
    super.key,
    this.jobId,
    this.jobTitle,
  });
  final String? jobId;
  final String? jobTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentUser = auth.currentUser;

    if (currentUser == null) {
      return Scaffold(
        appBar: AppBar(
          title: Text((jobId != null && jobId!.isNotEmpty)
              ? (jobTitle ?? context.l10n('my_job_posts'))
              : context.l10n('my_job_posts')),
          centerTitle: true,
        ),
        body: Center(
          child: Text(
            context.l10n('login_required'),
            style: const TextStyle(fontSize: 16, color: Color(0xFF6B7280)),
          ),
        ),
      );
    }

    // 공고 목록 모드
    if (jobId == null || jobId!.isEmpty) {
      return Scaffold(
        backgroundColor: const Color(0xFFF8F9FA),
        appBar: AppBar(title: Text(context.l10n('my_job_posts'))),
        body: _MyPostsList(key: ValueKey(currentUser.uid), uid: currentUser.uid),
      );
    }

    // 지원자 목록 모드
    final stream = FirebaseService().watchJobApplicants(jobId!);

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: Text(jobTitle ?? context.l10n('my_job_posts')),
        centerTitle: true,
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: stream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: AppTheme.primary),
            );
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          final applications = snapshot.data ?? [];
          if (applications.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.inbox_outlined, size: 64, color: Colors.grey.shade400),
                  const SizedBox(height: 16),
                  Text(
                    context.l10n('no_applicants'),
                    style: TextStyle(fontSize: 16, color: Colors.grey.shade500),
                  ),
                ],
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: applications.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) => _ApplicantCard(app: applications[index]),
          );
        },
      ),
    );
  }
}

/// 내가 올린 공고 목록: 모집중 먼저, 마감은 뒤로.
class _MyPostsList extends StatefulWidget {
  const _MyPostsList({super.key, required this.uid});

  final String uid;

  @override
  State<_MyPostsList> createState() => _MyPostsListState();
}

class _MyPostsListState extends State<_MyPostsList> {
  late final Stream<List<Map<String, dynamic>>> _posts =
      FirebaseService().watchMyPostedJobs(widget.uid);
  late final Stream<Map<String, int>> _applicantCounts =
      FirebaseService().watchApplicantCounts(widget.uid);

  static DateTime? _deadlineOf(Map<String, dynamic> job) {
    final raw = job[JobFields.deadlineAt];
    return raw is Timestamp ? raw.toDate() : null;
  }

  Widget _message(String text) => Center(
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16, height: 1.5, color: AppTheme.textSecondary),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _posts,
      builder: (context, snapshot) {
        if (snapshot.hasError) return _message(context.l10n('jobs_load_failed'));
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final posts = snapshot.data!;
        if (posts.isEmpty) return _message(context.l10n('my_posts_empty'));
        final sorted = [
          ...posts.where((p) => !isJobExpired(_deadlineOf(p))),
          ...posts.where((p) => isJobExpired(_deadlineOf(p))),
        ];
        return StreamBuilder<Map<String, int>>(
          stream: _applicantCounts,
          builder: (context, counts) => ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: sorted.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final post = sorted[index];
              return _MyPostCard(
                post: post,
                deadline: _deadlineOf(post),
                // 아직 못 읽었으면 null: 0명이라고 잘못 보여 주지 않는다.
                applicantCount: counts.hasData ? (counts.data![post['documentId']] ?? 0) : null,
              );
            },
          ),
        );
      },
    );
  }
}

class _MyPostCard extends StatelessWidget {
  const _MyPostCard({required this.post, required this.deadline, required this.applicantCount});

  final Map<String, dynamic> post;
  final DateTime? deadline;
  final int? applicantCount;

  static String _date(DateTime d) =>
      '${d.year}.${d.month.toString().padLeft(2, '0')}.${d.day.toString().padLeft(2, '0')}';

  static String _dateTime(DateTime d) =>
      '${_date(d)} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    final title = jobText(context, post, 'title');
    final place = jobPlaceLine(post, jobText(context, post, 'loc'), lang);
    final postedRaw = post[JobFields.createdAt];
    final posted = postedRaw is Timestamp ? postedRaw.toDate() : null;
    final expired = isJobExpired(deadline);
    final dates = [
      if (posted != null) '${context.l10n('posted_at')} ${_date(posted)}',
      if (deadline != null) '${context.l10n('deadline_label')} ${_dateTime(deadline!)}',
    ].join(' · ');
    const infoStyle = TextStyle(fontSize: 13, height: 1.5, color: AppTheme.textSecondary);

    return Material(
      color: AppTheme.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        side: const BorderSide(color: AppTheme.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(
          '/my_job_applicants',
          extra: {'jobId': post['documentId'], 'jobTitle': title},
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.space16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            title.isEmpty ? '-' : title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              height: 1.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppTheme.space8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            color: expired ? AppTheme.surfaceSubtle : AppTheme.successBg,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            context.l10n(expired ? 'job_deadline_passed' : 'job_status_open'),
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.5,
                              fontWeight: FontWeight.w700,
                              color: expired ? AppTheme.textSecondary : AppTheme.successText,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (place.isNotEmpty) Text(place, style: infoStyle),
                    if (dates.isNotEmpty) Text(dates, style: infoStyle),
                    if (applicantCount != null)
                      Text(
                        context
                            .l10n('my_posts_applicants')
                            .replaceAll('{n}', '$applicantCount'),
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          fontWeight: FontWeight.w700,
                          color: applicantCount! > 0 ? AppTheme.primary : AppTheme.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppTheme.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

class _ApplicantCard extends StatefulWidget {
  const _ApplicantCard({required this.app});
  final Map<String, dynamic> app;

  @override
  State<_ApplicantCard> createState() => _ApplicantCardState();
}

class _ApplicantCardState extends State<_ApplicantCard> {
  bool _updating = false;
  late Future<String?> _applicantName;

  @override
  void initState() {
    super.initState();
    _loadApplicantName();
  }

  @override
  void didUpdateWidget(covariant _ApplicantCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 새 지원자가 끼어들어 줄이 밀려도 이름과 지원 내용이 어긋나지 않게 한다.
    if (oldWidget.app['applicantId'] != widget.app['applicantId']) _loadApplicantName();
  }

  void _loadApplicantName() {
    _applicantName =
        FirebaseService().getUserDisplayName(widget.app['applicantId']?.toString() ?? '');
  }

  Future<void> _updateStatus(String newStatus) async {
    final documentId = widget.app['documentId']?.toString() ?? '';
    final jobId = widget.app['jobId']?.toString() ?? '';
    final jobTitleI18n = Map<String, dynamic>.from(
        widget.app['jobTitleI18n'] as Map? ?? {'ko': '', 'en': '', 'lo': ''});
    final employerId = widget.app['employerId']?.toString() ?? '';
    final applicantId = widget.app['applicantId']?.toString() ?? '';

    if (documentId.isEmpty || _updating) return;
    setState(() => _updating = true);
    try {
      // 1. 지원 상태 업데이트 (상태 변경 시각도 함께 기록 → 지원자 배지 기준)
      await FirebaseFirestore.instance
          .collection(kColApplications)
          .doc(documentId)
          .update({
        ApplicationFields.status: newStatus,
        ApplicationFields.statusUpdatedAt: FieldValue.serverTimestamp(),
      });

      // 2. 수락 시 채팅방 자동 생성
      if (newStatus == kAppStatusAccepted &&
          jobId.isNotEmpty &&
          employerId.isNotEmpty &&
          applicantId.isNotEmpty) {
        await FirebaseService().createChatRoom(
          jobId: jobId,
          jobTitleI18n: jobTitleI18n,
          employerId: employerId,
          applicantId: applicantId,
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n('status_update_success'))),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = widget.app['status']?.toString() ?? kAppStatusPending;
    final createdAtRaw = widget.app['createdAt'];
    DateTime? createdAt;
    if (createdAtRaw is Timestamp) {
      createdAt = createdAtRaw.toDate();
    } else if (createdAtRaw is int && createdAtRaw > 0) {
      createdAt = DateTime.fromMillisecondsSinceEpoch(createdAtRaw);
    }
    final dateStr = createdAt != null ? _MyPostCard._dateTime(createdAt) : '';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.person_outline, color: AppTheme.primary, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FutureBuilder<String?>(
                      future: _applicantName,
                      builder: (context, snapshot) {
                        final name = snapshot.data?.trim() ?? '';
                        final loading = snapshot.connectionState != ConnectionState.done;
                        return Text(
                          loading
                              ? ''
                              : (name.isEmpty ? context.l10n('applicant_name_unset') : name),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamilyFallback: AppTheme.notoSansLaoFallback,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textPrimary,
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${context.l10n('applied_at')}: $dateStr',
                      style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _StatusBadge(status: status, context: context),
            ],
          ),
          if (status == kAppStatusPending) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _updating ? null : () => _updateStatus(kAppStatusRejected),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF991B1B),
                      side: const BorderSide(color: Color(0xFFFEE2E2)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    ),
                    child: Text(context.l10n('reject_button')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _updating ? null : () => _updateStatus(kAppStatusAccepted),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    ),
                    child: _updating
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : Text(context.l10n('accept_button')),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status, required this.context});
  final String status;
  final BuildContext context;

  @override
  Widget build(BuildContext context) {
    Color bgColor;
    Color textColor;
    String label;

    switch (status) {
      case kAppStatusAccepted:
        bgColor = const Color(0xFFDCFCE7);
        textColor = const Color(0xFF166534);
        label = context.l10n('applicant_status_accepted');
        break;
      case kAppStatusRejected:
        bgColor = const Color(0xFFFEE2E2);
        textColor = const Color(0xFF991B1B);
        label = context.l10n('applicant_status_rejected');
        break;
      default:
        bgColor = const Color(0xFFFEF9C3);
        textColor = const Color(0xFF854D0E);
        label = context.l10n('applicant_status_pending');
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: textColor),
      ),
    );
  }
}
