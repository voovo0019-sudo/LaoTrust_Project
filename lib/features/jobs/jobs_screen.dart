// =============================================================================
// 일자리 탭: 등록된 실제 공고 목록 + 검색 + 지역·직종 고르기
// 공고는 홈의 급구 알바와 같은 저장소(jobs)를 실시간으로 읽는다.
// =============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_localizations.dart';
import '../../core/firebase_service.dart';
import '../../core/lao_regions.dart';
import '../../core/providers/providers.dart';
import '../../core/theme.dart';
import '../../core/translation_mapper.dart';
import '../../data/firestore_schema.dart';
import '../../services/firebase_service.dart';
import '../../shared/widgets/option_picker_sheet.dart';
import '../../shared/widgets/region_picker_sheet.dart';
import 'job_detail_dialog.dart';
import 'job_display.dart';

class JobsScreen extends ConsumerStatefulWidget {
  const JobsScreen({super.key});
  static const String routeName = '/jobs';

  @override
  ConsumerState<JobsScreen> createState() => _JobsScreenState();
}

class _JobsScreenState extends ConsumerState<JobsScreen> {
  final TextEditingController _searchController = TextEditingController();
  late Stream<List<Map<String, dynamic>>> _jobs;
  final _authChanges = auth.authStateChanges();
  String _query = '';
  String? _regionId;
  String? _jobType;

  @override
  void initState() {
    super.initState();
    _jobs = FirebaseService().watchQuickJobs();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool get _hasFilter => _query.trim().isNotEmpty || _regionId != null || _jobType != null;

  void _resetFilters() {
    _searchController.clear();
    setState(() {
      _query = '';
      _regionId = null;
      _jobType = null;
    });
  }

  /// 직종 목록이 생기기 전 공고는 '기타'로 본다.
  String _typeOf(Map<String, dynamic> job) {
    final type = job['tag']?.toString() ?? '';
    return kQuickJobCatalog.containsKey(type) ? type : 'other';
  }

  String _typeLabel(String type, String lang) => type == 'other'
      ? context.l10n('category_other')
      : (kQuickJobCatalog[type]?[lang] ?? kQuickJobCatalog[type]?['en'] ?? type);

  /// 모집중이고 고른 조건에 맞는 공고만. 마감 공고는 홈의 급구 알바에서만 보인다.
  bool _matches(Map<String, dynamic> job) {
    if (isJobExpired(job['deadlineAt'] as DateTime?)) return false;
    final regionId = job[JobFields.regionId]?.toString() ?? '';
    if (_regionId != null && !laoRegionMatches(regionId, _regionId!)) return false;
    final type = _typeOf(job);
    if (_jobType != null && type != _jobType) return false;
    final q = normalizeForSearch(_query);
    if (q.isEmpty) return true;
    // 세 언어를 모두 뒤져, 공고를 올린 사람과 찾는 사람의 언어가 달라도 찾힌다.
    return <Object?>[
      for (final key in const ['titleMap', 'locMap', 'detailMap'])
        if (job[key] is Map) ...(job[key] as Map).values,
      ...?kLaoRegions[regionId]?.values,
      ...?kLaoRegions[laoRegionParentId(regionId)]?.values,
      ...?kQuickJobCatalog[type]?.values,
    ].any((text) => normalizeForSearch(text.toString()).contains(q));
  }

  Future<void> _pickRegion() async {
    final picked = await showRegionPickerSheet(context, selectedId: _regionId, allowAll: true);
    if (picked == null || !mounted) return;
    setState(() => _regionId = picked.isEmpty ? null : picked);
  }

  Future<void> _pickJobType() async {
    final lang = Localizations.localeOf(context).languageCode;
    final picked = await showOptionPickerSheet(
      context,
      title: context.l10n('job_type_select'),
      searchHint: context.l10n('job_type_search_hint'),
      emptyText: context.l10n('job_type_no_result'),
      allLabel: context.l10n('job_type_all'),
      selectedId: _jobType,
      options: [
        for (final e in kQuickJobCatalog.entries)
          PickerOption(
            id: e.key,
            label: _typeLabel(e.key, lang),
            searchTerms: e.value.values.toList(),
          ),
      ],
    );
    if (picked == null || !mounted) return;
    setState(() => _jobType = picked.isEmpty ? null : picked);
  }

  @override
  Widget build(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => ref.read(currentTabProvider.notifier).goHome(),
        ),
        title: Text(context.l10n('jobs')),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppTheme.contentMaxWidth),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Column(
                  children: [
                    TextField(
                      controller: _searchController,
                      onChanged: (v) => setState(() => _query = v),
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: context.l10n('jobs_search_hint'),
                        prefixIcon: const Icon(Icons.search, color: AppTheme.textSecondary),
                        suffixIcon: _query.isEmpty
                            ? null
                            : IconButton(
                                icon: const Icon(Icons.close, color: AppTheme.textSecondary),
                                tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _query = '');
                                },
                              ),
                      ),
                    ),
                    const SizedBox(height: AppTheme.space8),
                    Row(
                      children: [
                        Expanded(
                          child: _FilterButton(
                            label: _regionId == null
                                ? context.l10n('job_region_all')
                                : laoRegionName(_regionId!, lang),
                            active: _regionId != null,
                            onPressed: _pickRegion,
                          ),
                        ),
                        const SizedBox(width: AppTheme.space8),
                        Expanded(
                          child: _FilterButton(
                            label: _jobType == null
                                ? context.l10n('job_type_all')
                                : _typeLabel(_jobType!, lang),
                            active: _jobType != null,
                            onPressed: _pickJobType,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: StreamBuilder<List<Map<String, dynamic>>>(
                  stream: _jobs,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return _MessageView(
                        text: context.l10n('jobs_load_failed'),
                        actionLabel: context.l10n('retry'),
                        onAction: () => setState(() => _jobs = FirebaseService().watchQuickJobs()),
                      );
                    }
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final found = snapshot.data!.where(_matches).toList();
                    if (found.isEmpty) {
                      return _MessageView(
                        text: context.l10n(_hasFilter ? 'jobs_empty_filtered' : 'jobs_empty'),
                        actionLabel: _hasFilter ? context.l10n('jobs_filter_reset') : null,
                        onAction: _resetFilters,
                      );
                    }
                    // 로그인이 바뀌면 '내가 올린 공고' 표시도 바로 바뀌게 한다.
                    return StreamBuilder(
                      stream: _authChanges,
                      builder: (context, _) => _buildList(found),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildList(List<Map<String, dynamic>> jobs) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 900 ? 3 : (constraints.maxWidth >= 600 ? 2 : 1);
        final rows = (jobs.length / columns).ceil();
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          itemCount: rows + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: AppTheme.space8),
                child: Text(
                  context.l10n('jobs_count').replaceAll('{n}', '${jobs.length}'),
                  style: const TextStyle(fontSize: 14, height: 1.5, color: AppTheme.textSecondary),
                ),
              );
            }
            final start = (index - 1) * columns;
            return Padding(
              padding: const EdgeInsets.only(bottom: AppTheme.space12),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var c = 0; c < columns; c++) ...[
                      if (c > 0) const SizedBox(width: AppTheme.space12),
                      Expanded(
                        child: start + c < jobs.length
                            ? _JobCard(job: jobs[start + c])
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _FilterButton extends StatelessWidget {
  const _FilterButton({required this.label, required this.active, required this.onPressed});

  final String label;
  final bool active;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppTheme.primary : AppTheme.textPrimary;
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        backgroundColor: active ? AppTheme.primarySoft : AppTheme.background,
        side: BorderSide(color: active ? AppTheme.primary : AppTheme.inputBorder),
        padding: const EdgeInsets.symmetric(horizontal: 12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamilyFallback: AppTheme.notoSansLaoFallback,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const Icon(Icons.keyboard_arrow_down, size: 20),
        ],
      ),
    );
  }
}

class _MessageView extends StatelessWidget {
  const _MessageView({required this.text, required this.actionLabel, required this.onAction});

  final String text;
  final String? actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, height: 1.5, color: AppTheme.textSecondary),
            ),
            if (actionLabel != null) ...[
              const SizedBox(height: AppTheme.space12),
              TextButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

class _JobCard extends StatelessWidget {
  const _JobCard({required this.job});

  final Map<String, dynamic> job;

  @override
  Widget build(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    final salary = jobText(context, job, 'salary');
    final place = jobPlaceLine(job, jobText(context, job, 'loc'), lang);
    final deadline = job['deadlineAt'];
    final hoursLeft =
        deadline is DateTime ? deadline.difference(DateTime.now()).inMinutes / 60.0 : null;
    final mine = isMyJob(job);
    void openDetail() => showJobDetailDialog(context, job);

    return Material(
      color: AppTheme.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        side: const BorderSide(color: AppTheme.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: openDetail,
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.space16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppTheme.successBg,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      kQuickJobUiText['recruiting']?[lang] ?? 'Recruiting',
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.successText,
                      ),
                    ),
                  ),
                  if (hoursLeft != null) ...[
                    const SizedBox(width: AppTheme.space8),
                    Flexible(
                      child: Text(
                        context
                            .l10n('job_deadline_left')
                            .replaceAll('{h}', hoursLeft.toStringAsFixed(0)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.5,
                          color: hoursLeft < 3 ? AppTheme.danger : AppTheme.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              Text(
                jobText(context, job, 'title'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  height: 1.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
              if (salary.isNotEmpty)
                Text(
                  salary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    height: 1.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.primary,
                  ),
                ),
              if (place.isNotEmpty) ...[
                const SizedBox(height: AppTheme.space4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 3),
                      child: Icon(Icons.location_on_outlined, size: 14, color: AppTheme.textSecondary),
                    ),
                    const SizedBox(width: AppTheme.space4),
                    Expanded(
                      child: Text(
                        place,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const Spacer(),
              const SizedBox(height: AppTheme.space12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: mine ? null : openDetail,
                  child: Text(
                    mine
                        ? context.l10n('job_own_post')
                        : (kQuickJobUiText['apply_now']?[lang] ?? 'Apply now'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamilyFallback: AppTheme.notoSansLaoFallback),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
