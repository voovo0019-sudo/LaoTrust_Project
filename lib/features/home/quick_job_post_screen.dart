// =============================================================================
// v1.3: 급구 알바 구인 등록 UI — [알바 구인+] 진입
// v7.5: 인증 가드, 위치 타임아웃, 수정 모드, Firestore 완료 후 즉시 복귀.
// 디자인: 곡률 28px, 로얄 네이비 #1E293B.
// =============================================================================

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/app_localizations.dart';
import '../../core/firebase_service.dart';
import '../../core/translation_mapper.dart';
import '../../core/country_phone_codes.dart';
import '../../core/fixed_salary_phrases.dart';
import '../../core/lao_regions.dart';
import '../../core/location_service.dart';
import '../../data/firestore_schema.dart';
import '../../services/auth_service.dart';
import '../../services/public_name_service.dart';
import '../../shared/widgets/region_picker_sheet.dart';
import '../universal_wizard/steps/wizard_common.dart';
import '../../core/theme.dart';

const String quickJobPostRouteName = '/quick-job-post';
const Color _bgGray = Color(0xFFF8FAFC);

class QuickJobPostScreen extends StatefulWidget {
  const QuickJobPostScreen({
    super.key,
    this.editDocumentId,
    this.initialTitle = '',
    this.initialLocation = '',
    this.initialSalary = '',
    this.initialDetail = '',
    this.initialDeadline,
    this.initialContact = '',
    this.initialJobType,
    this.initialRegionId,
  });

  final String? editDocumentId;
  final String initialTitle;
  final String initialLocation;
  final String initialSalary;
  final String initialDetail;
  final DateTime? initialDeadline;
  final String initialContact;
  final String? initialJobType;
  final String? initialRegionId;

  bool get isEditMode => editDocumentId != null && editDocumentId!.isNotEmpty;

  @override
  State<QuickJobPostScreen> createState() => _QuickJobPostScreenState();
}

class _QuickJobPostScreenState extends State<QuickJobPostScreen> {
  late final TextEditingController _titleController;
  late final TextEditingController _locationController;
  late final TextEditingController _salaryController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _contactController;
  late DateTime _deadline;
  bool _saving = false;
  bool _isLoading = false;
  String? _selectedJobType;
  String _selectedCountryCode = '+856';
  String? _selectedRegionId;
  bool _regionMissing = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.initialTitle);
    _locationController = TextEditingController(text: widget.initialLocation);
    _salaryController = TextEditingController(text: widget.initialSalary);
    _descriptionController = TextEditingController(text: widget.initialDetail);
    _contactController = TextEditingController(text: _splitInitialContact());
    if (kQuickJobCatalog.containsKey(widget.initialJobType)) {
      _selectedJobType = widget.initialJobType;
    } else if (widget.isEditMode) {
      // 직종 목록이 생기기 전 공고: 적어 둔 제목을 그대로 살린다.
      _selectedJobType = 'other';
    }
    if (kLaoRegions.containsKey(widget.initialRegionId)) {
      _selectedRegionId = widget.initialRegionId;
    }
    _deadline = widget.initialDeadline ?? DateTime.now().add(const Duration(hours: 24));
    WidgetsBinding.instance.addPostFrameCallback((_) => _primeAuthOnEntry());
  }

  /// 저장된 연락처("+856 2012345678")를 국가번호와 번호로 나눈다. 국가번호는 바로 반영한다.
  String _splitInitialContact() {
    final contact = widget.initialContact.trim();
    for (final item in kCountryPhoneCodes) {
      final code = item['code']!;
      if (contact.startsWith('$code ')) {
        _selectedCountryCode = code;
        return contact.substring(code.length).trim();
      }
    }
    return contact;
  }

  String _contactForSave() {
    final contact = _contactController.text.trim();
    if (contact.isEmpty || contact.startsWith('+')) return contact;
    return '$_selectedCountryCode $contact';
  }

  Future<void> _pickRegion() async {
    final picked = await showRegionPickerSheet(context, selectedId: _selectedRegionId);
    if (picked == null || !mounted) return;
    setState(() {
      _selectedRegionId = picked;
      _regionMissing = false;
    });
  }

  Future<void> _primeAuthOnEntry() async {
    await finalizeAppAuthState();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _titleController.dispose();
    _locationController.dispose();
    _salaryController.dispose();
    _descriptionController.dispose();
    _contactController.dispose();
    super.dispose();
  }

  Future<void> _showLoginRequiredDialog() async {
    final goProfile = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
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
    if (!mounted) return;
    if (goProfile == true) {
      setPostLoginRedirect(
        '/quick_job_post',
        <String, dynamic>{
          'documentId': widget.editDocumentId,
          'title': _titleController.text,
          'location': _locationController.text,
          'salary': _salaryController.text,
          'detail': _descriptionController.text,
          'deadline': _deadline,
          'contact': _contactForSave(),
          'jobType': _selectedJobType,
          'regionId': _selectedRegionId,
        },
      );
      context.push('/login');
    }
  }

  Future<void> _submit() async {
    await finalizeAppAuthState();
    if (!mounted) return;
    if (isFirebaseEnabled) {
      if (!hasRecognizedUserSession) {
        await _showLoginRequiredDialog();
        return;
      }
    }

    if (_saving) return;
    if (_selectedRegionId == null) {
      setState(() => _regionMissing = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n('job_region_required'))),
      );
      return;
    }
    setState(() {
      _saving = true;
      _isLoading = true;
    });

    try {
      if (!widget.isEditMode) {
        final named = await ensurePublicName(context);
        if (!named || !mounted) return;
      }
      final selectedType = _selectedJobType ?? 'other';
      final isOtherJob = selectedType == 'other';
      final title = isOtherJob ? _titleController.text.trim() : '';
      final locText = _locationController.text.trim();
      final salary = _salaryController.text.trim();
      final detail = _descriptionController.text.trim();

      final sourceLang = Localizations.localeOf(context).languageCode;
      final fixedSalary = fixedSalaryTriple(salary);
      final inputData = <String, String>{
        if (isOtherJob) 'title': title,
        'location': locText,
        if (fixedSalary == null) 'salary': salary,
        'detail': detail,
      };

      // ✅ 번역 시도 - 최대 6초, 실패해도 원문 저장
      Map<String, Map<String, String>> bundled;
      try {
        final tResult = await TranslationMapper.translateAllFieldsStrict(
          inputData,
          sourceLanguageCode: sourceLang,
        ).timeout(const Duration(seconds: 6));

        bundled = tResult.bundle ??
            {
              for (final k in inputData.keys)
                k: {'ko': inputData[k]!, 'en': inputData[k]!, 'lo': inputData[k]!},
            };
      } catch (e) {
        if (kDebugMode) debugPrint('_submit: 번역 실패 → 원문 저장: $e');
        bundled = {
          for (final k in inputData.keys)
            k: {'ko': inputData[k]!, 'en': inputData[k]!, 'lo': inputData[k]!},
        };
      }

      if (fixedSalary != null) bundled['salary'] = fixedSalary;

      if (!isOtherJob) {
        final catalogEntry = kQuickJobCatalog[selectedType];
        bundled['title'] = catalogEntry != null
            ? Map<String, String>.from(catalogEntry)
            : {'ko': selectedType, 'en': selectedType, 'lo': selectedType};
      }

      if (!mounted) return;

      // ✅ 위치 정보
      final (p, _) = await getUserLocationOrDefault()
          .timeout(const Duration(seconds: 2), onTimeout: () => (kVientianeCityHall, true));
      final geo = GeoPoint(p.latitude, p.longitude);

      // ✅ Firestore 저장
      if (isFirebaseEnabled) {
        final payload = <String, dynamic>{
          JobFields.titleI18n: bundled['title']!,
          JobFields.locationI18n: bundled['location']!,
          JobFields.salaryI18n: bundled['salary']!,
          JobFields.descriptionI18n: bundled['detail']!,
          JobFields.jobType: selectedType,
          JobFields.regionId: _selectedRegionId,
          JobFields.locationGeo: geo,
          JobFields.deadlineAt: Timestamp.fromDate(_deadline),
          JobFields.createdAt: FieldValue.serverTimestamp(),
          JobFields.employerId: employerIdForCurrentSession() ?? '',
          JobFields.status: 'open',
          'contact': _contactForSave(),
        };

        if (widget.isEditMode && widget.editDocumentId != null) {
          FirebaseFirestore.instance
              .collection(kColJobs)
              .doc(widget.editDocumentId!)
              // 수정해도 처음 등록한 날짜는 그대로 둔다.
              .update({...payload}..remove(JobFields.createdAt))
              .catchError((e) {
            if (kDebugMode) debugPrint('Firestore 수정 백그라운드 에러: $e');
          });
        } else {
          final docRef = FirebaseFirestore.instance
              .collection(kColJobs)
              .doc();
          try {
            await docRef.set(payload)
                .timeout(const Duration(seconds: 5));
          } catch (e) {
            if (kDebugMode) debugPrint('Firestore 저장 오류: $e');
          }
          if (mounted) {
            final localEntry = <String, dynamic>{
              ...payload,
              'documentId': docRef.id,
              'isSample': false,
              JobFields.titleI18n: bundled['title']!,
              JobFields.locationI18n: bundled['location']!,
              JobFields.salaryI18n: bundled['salary']!,
              JobFields.descriptionI18n: bundled['detail']!,
              'deadlineAt': _deadline,
            };
            Navigator.of(context).pop({
              '_firebaseHandled': false,
              ...localEntry,
            });
            return;
          }
        }
      }

      if (mounted) Navigator.of(context).pop({'_firebaseHandled': true});
    } catch (e) {
      if (kDebugMode) debugPrint('_submit 최종 에러: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n('error_save_failed'))),
        );
      }
    } finally {
      // ✅ 무조건 실행 - 로딩 해제
      if (mounted) {
        setState(() {
          _saving = false;
          _isLoading = false;
        });
      }
    }
  }

  // 오프라인 급구 흐름 보존용 (향후 복구 시 사용).
  // ignore: unused_element
  Map<String, dynamic> _buildOfflineResult() {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final title = _titleController.text.trim();
    final locText = _locationController.text.trim();
    final salary = _salaryController.text.trim();
    final detail = _descriptionController.text.trim();
    final sl = Localizations.localeOf(context).languageCode;
    final fb = TranslationMapper.fallbackAllFields(
      title.isEmpty ? context.l10n('quick_job_default_title') : title,
      locText.isEmpty ? context.l10n('quick_job_default_location') : locText,
      salary.isEmpty ? context.l10n('salary_negotiable') : salary,
      detail,
      sl,
    );
    return <String, dynamic>{
      'titleMap': fb[0],
      'locMap': fb[1],
      'salaryMap': fb[2],
      'detailMap': fb[3],
      'deadlineAt': _deadline,
      'createdAt': nowMs,
      'tag': 'quick_job_tag_part_time',
    };
  }

  @override
  Widget build(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    return Scaffold(
      backgroundColor: _bgGray,
      appBar: AppBar(
        title: Text(
          widget.isEditMode
              ? context.l10n('quick_job_post_edit_title')
              : context.l10n('quick_job_post_title'),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── 직무 선택 카드 ──
            _buildSectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSectionLabel(
                    kQuickJobUiText['jobtype_label']?[lang] ?? 'Job type',
                    Icons.work_outline,
                  ),
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: () async {
                      final selected = await showModalBottomSheet<String>(
                        context: context,
                        isScrollControlled: true,
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                        ),
                        builder: (ctx) {
                          final sheetLang = Localizations.localeOf(ctx).languageCode;
                          return SafeArea(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox(height: 12),
                                Container(
                                  width: 40,
                                  height: 4,
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade300,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxHeight: MediaQuery.of(ctx).size.height * 0.6,
                                  ),
                                  child: ListView(
                                    shrinkWrap: true,
                                    children: kQuickJobCatalog.entries.map((e) {
                                      return ListTile(
                                        title: Text(
                                          e.value[sheetLang] ?? e.value['en'] ?? e.key,
                                        ),
                                        onTap: () => Navigator.of(ctx).pop(e.key),
                                      );
                                    }).toList(),
                                  ),
                                ),
                                const SizedBox(height: 8),
                              ],
                            ),
                          );
                        },
                      );
                      if (selected != null && mounted) {
                        setState(() {
                          _selectedJobType = selected;
                          if (selected != 'other') _titleController.clear();
                        });
                      }
                    },
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: _selectedJobType != null
                              ? AppTheme.primary
                              : Colors.grey.shade300,
                          width: _selectedJobType != null ? 2 : 1,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        color: _selectedJobType != null
                            ? AppTheme.primary.withValues(alpha: 0.05)
                            : Colors.white,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      child: Row(
                        children: [
                          Icon(
                            Icons.badge_outlined,
                            size: 18,
                            color: _selectedJobType != null
                                ? AppTheme.primary
                                : Colors.grey.shade400,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _selectedJobType == null
                                  ? (kQuickJobUiText['select_job_type']?[lang] ?? 'Select job type')
                                  : (kQuickJobCatalog[_selectedJobType!]?[lang] ?? _selectedJobType!),
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: _selectedJobType != null
                                    ? FontWeight.w600
                                    : FontWeight.normal,
                                color: _selectedJobType == null
                                    ? Colors.grey.shade500
                                    : AppTheme.primary,
                              ),
                            ),
                          ),
                          Icon(
                            Icons.keyboard_arrow_down,
                            color: _selectedJobType != null
                                ? AppTheme.primary
                                : Colors.grey.shade400,
                          ),
                        ],
                      ),
                    ),
                  ),
                  // ② 기타 제목 입력칸
                  if (_selectedJobType == 'other') ...[
                    const SizedBox(height: 16),
                    TextField(
                      controller: _titleController,
                      autofocus: true,
                      decoration: InputDecoration(
                        labelText: context.l10n('quick_job_field_title'),
                        hintText: context.l10n('quick_job_title_hint'),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(color: AppTheme.primary, width: 2),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            // ── 근무 정보 카드 ──
            _buildSectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSectionLabel(
                    context.l10n('job_filter_region'),
                    Icons.map_outlined,
                  ),
                  const SizedBox(height: 10),
                  _buildRegionField(lang),
                  const SizedBox(height: 20),
                  _buildSectionLabel(
                    context.l10n('job_place_detail'),
                    Icons.location_on_outlined,
                  ),
                  const SizedBox(height: 10),
                  _buildStyledField(
                    controller: _locationController,
                    hint: context.l10n('quick_job_location_hint'),
                    prefixIcon: Icons.location_on_outlined,
                  ),
                  const SizedBox(height: 20),
                  _buildSectionLabel(
                    context.l10n('quick_job_field_salary'),
                    Icons.payments_outlined,
                  ),
                  const SizedBox(height: 10),
                  _buildStyledField(
                    controller: _salaryController,
                    hint: context.l10n('quick_job_salary_hint'),
                    prefixIcon: Icons.payments_outlined,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // ── 상세 정보 카드 ──
            _buildSectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSectionLabel(
                    context.l10n('quick_job_field_detail'),
                    Icons.description_outlined,
                  ),
                  const SizedBox(height: 10),
                  _buildStyledField(
                    controller: _descriptionController,
                    hint: context.l10n('quick_job_detail_hint'),
                    maxLines: 4,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _buildSectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSectionLabel(
                    kQuickJobUiText['contact_label']?[lang] ?? 'Contact',
                    Icons.phone_outlined,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      StatefulBuilder(
                        builder: (ctx, setDropState) {
                          return GestureDetector(
                            onTap: () async {
                              final selected = await showModalBottomSheet<String>(
                                context: context,
                                isScrollControlled: true,
                                backgroundColor: Colors.transparent,
                                builder: (sheetCtx) {
                                  return Container(
                                    decoration: const BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const SizedBox(height: 12),
                                        Container(
                                          width: 40,
                                          height: 4,
                                          decoration: BoxDecoration(
                                            color: Colors.grey.shade300,
                                            borderRadius: BorderRadius.circular(2),
                                          ),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                                          child: Row(
                                            children: [
                                              Container(
                                                padding: const EdgeInsets.all(8),
                                                decoration: BoxDecoration(
                                                  color: AppTheme.primary.withValues(alpha: 0.1),
                                                  borderRadius: BorderRadius.circular(12),
                                                ),
                                                child: const Icon(Icons.public, color: AppTheme.primary, size: 20),
                                              ),
                                              const SizedBox(width: 12),
                                              const Text(
                                                'Country Code',
                                                style: TextStyle(
                                                  fontSize: 17,
                                                  fontWeight: FontWeight.bold,
                                                  color: AppTheme.textPrimary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const Divider(height: 1),
                                        ConstrainedBox(
                                          constraints: BoxConstraints(
                                            maxHeight: MediaQuery.of(sheetCtx).size.height * 0.5,
                                          ),
                                          child: ListView.builder(
                                            shrinkWrap: true,
                                            itemCount: kCountryPhoneCodes.length,
                                            itemBuilder: (_, i) {
                                              final item = kCountryPhoneCodes[i];
                                              final isSelected = item['code'] == _selectedCountryCode;
                                              return ListTile(
                                                leading: Text(
                                                  item['flag'] ?? '',
                                                  style: const TextStyle(fontSize: 24),
                                                ),
                                                title: Text(
                                                  '${item['name']} (${item['code']})',
                                                  style: TextStyle(
                                                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                                    color: isSelected ? AppTheme.primary : AppTheme.textPrimary,
                                                  ),
                                                ),
                                                trailing: isSelected
                                                    ? const Icon(Icons.check_circle, color: AppTheme.primary)
                                                    : null,
                                                onTap: () => Navigator.of(sheetCtx).pop(item['code']),
                                              );
                                            },
                                          ),
                                        ),
                                        SizedBox(height: MediaQuery.of(sheetCtx).padding.bottom + 16),
                                      ],
                                    ),
                                  );
                                },
                              );
                              if (selected != null) {
                                setState(() => _selectedCountryCode = selected);
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                              decoration: BoxDecoration(
                                color: _bgGray,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: Colors.grey.shade200),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    kCountryPhoneCodes.firstWhere(
                                      (e) => e['code'] == _selectedCountryCode,
                                      orElse: () => kCountryPhoneCodes[0],
                                    )['flag'] ?? '🌏',
                                    style: const TextStyle(fontSize: 20),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    _selectedCountryCode,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(Icons.keyboard_arrow_down, size: 18, color: Colors.grey.shade600),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildStyledField(
                          controller: _contactController,
                          hint: kCountryPhoneCodes.firstWhere(
                            (e) => e['code'] == _selectedCountryCode,
                            orElse: () => kCountryPhoneCodes[0],
                          )['hint'] ?? 'Phone number',
                          prefixIcon: Icons.phone_outlined,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // ── 마감일 카드 ──
            _buildSectionCard(
              child: Row(
                children: [
                  const Icon(Icons.calendar_today_outlined, color: AppTheme.primary, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.l10n('quick_job_deadline_title'),
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textPrimary,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${_deadline.year}-${_deadline.month.toString().padLeft(2, '0')}-${_deadline.day.toString().padLeft(2, '0')} ${_deadline.hour.toString().padLeft(2, '0')}:${_deadline.minute.toString().padLeft(2, '0')}',
                          style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      // 1단계: 날짜 선택
                      final pickedDate = await showDatePicker(
                        context: context,
                        initialDate: _deadline,
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 30)),
                      );
                      if (pickedDate == null || !mounted) return;
                      // 2단계: 드럼 시간 선택
                      if (!context.mounted) return;
                      final initialTime =
                          '${_deadline.hour.toString().padLeft(2, '0')}:${_deadline.minute.toString().padLeft(2, '0')}';
                      final pickedTime = await showTimePickerDrum(
                        context,
                        initialTime: initialTime,
                      );
                      if (!mounted) return;
                      if (pickedTime != null) {
                        final parts = pickedTime.split(':');
                        final h = int.tryParse(parts[0]) ?? _deadline.hour;
                        final m = int.tryParse(parts[1]) ?? _deadline.minute;
                        setState(() {
                          _deadline = DateTime(
                            pickedDate.year,
                            pickedDate.month,
                            pickedDate.day,
                            h,
                            m,
                          );
                        });
                      } else {
                        setState(() {
                          _deadline = DateTime(
                            pickedDate.year,
                            pickedDate.month,
                            pickedDate.day,
                            _deadline.hour,
                            _deadline.minute,
                          );
                        });
                      }
                    },
                    style: TextButton.styleFrom(foregroundColor: AppTheme.primary),
                    child: Text(context.l10n('quick_job_deadline_pick_date')),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            // ── 등록 버튼 ──
            Container(
              decoration: BoxDecoration(
                color: AppTheme.primary,
                borderRadius: BorderRadius.circular(28),
              ),
              child: ElevatedButton(
                onPressed: (_saving || _isLoading) ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(28),
                  ),
                ),
                child: (_saving || _isLoading)
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.check_circle_outline, color: Colors.white, size: 20),
                          const SizedBox(width: 8),
                          Text(
                            widget.isEditMode
                                ? context.l10n('quick_job_post_save_edit')
                                : context.l10n('quick_job_post_submit'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 17,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  // ── 섹션 카드 래퍼 ──
  Widget _buildSectionCard({required Widget child, Color? accentColor}) {
    final color = accentColor ?? AppTheme.primary;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
          BoxShadow(
            color: color.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: SizedBox(width: double.infinity, child: child),
      ),
    );
  }

  // ── 섹션 라벨 (아이콘 + 텍스트) ──
  Widget _buildSectionLabel(String label, IconData icon) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: AppTheme.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 15, color: AppTheme.primary),
        ),
        const SizedBox(width: 10),
        Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
            fontSize: 15,
          ),
        ),
      ],
    );
  }

  // ── 지역 고르기 칸 (필수) ──
  Widget _buildRegionField(String lang) {
    final id = _selectedRegionId;
    final Color borderColor = _regionMissing
        ? AppTheme.danger
        : (id != null ? AppTheme.primary : Colors.grey.shade300);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: _pickRegion,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: id != null ? AppTheme.primary.withValues(alpha: 0.05) : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor, width: id != null || _regionMissing ? 2 : 1),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    id == null
                        ? context.l10n('job_region_select')
                        : laoRegionFullName(id, lang),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: id != null ? FontWeight.w600 : FontWeight.normal,
                      color: id != null ? AppTheme.primary : AppTheme.textSecondary,
                    ),
                  ),
                ),
                Icon(
                  Icons.keyboard_arrow_down,
                  color: id != null ? AppTheme.primary : Colors.grey.shade400,
                ),
              ],
            ),
          ),
        ),
        if (_regionMissing) ...[
          const SizedBox(height: 6),
          Text(
            context.l10n('job_region_required'),
            style: const TextStyle(fontSize: 12, height: 1.5, color: AppTheme.danger),
          ),
        ],
      ],
    );
  }

  // ── 스타일 통일 TextField ──
  Widget _buildStyledField({
    required TextEditingController controller,
    String? hint,
    int maxLines = 1,
    IconData? prefixIcon,
  }) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
        prefixIcon: prefixIcon != null
            ? Icon(prefixIcon, color: AppTheme.primary.withValues(alpha: 0.6), size: 18)
            : null,
        filled: true,
        fillColor: _bgGray,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.grey.shade200),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.grey.shade200),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppTheme.primary, width: 2),
        ),
        contentPadding: EdgeInsets.symmetric(
          horizontal: prefixIcon != null ? 8 : 16,
          vertical: 14,
        ),
      ),
    );
  }
}
