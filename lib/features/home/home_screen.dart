// 메인 탭 진입: `features/home/home_screen.dart`에서 re-export. v7.5 실시간 알바는 QuickJobsSection.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:lao_trust/services/firebase_service.dart';
import 'package:go_router/go_router.dart';
import '../../core/app_localizations.dart';
import '../../core/location_service.dart';
import '../../core/providers/radar_provider.dart';
import '../home/components/welcome_banner.dart';
import '../home/components/category_grid.dart';
import '../home/components/quick_jobs.dart';
import '../home/components/section_title_style.dart';
import '../home/components/radar_scanning_widget.dart';
import '../profile/widgets/commander_verified_badge.dart';
import '../../core/theme.dart';
import '../../core/firebase_service.dart';
import '../../data/firestore_schema.dart';

/// 홈 화면: 3단계(메인 카테고리 → 세부 종목 → 증상 선택) + 급구 알바 카드
/// 상단바 푸른색 #1E3A8A, 언어(한/라오/영) PopupMenuButton, 설정·알림 아이콘.
enum HomeView { main, subCategory, symptoms, cleaningOptions, otherSummary }

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({
    super.key,
    this.locale,
    this.onLocaleChanged,
  });

  final Locale? locale;
  final ValueChanged<Locale>? onLocaleChanged;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final FirebaseService _firebaseService = FirebaseService();

  HomeView _currentView = HomeView.main;
  // Keep selections as stable ids/keys (not localized labels).
  String _selectedCategoryKey = '';
  String _selectedSubCategoryId = '';

  // Cleaning 카테고리 전용: 2단계 선택 후 3단계(S/M/L) 진입
  String _selectedCleaningSubCategoryId = '';
  String _selectedCleaningSubCategoryLabelKey = '';
  String _selectedCleaningSize = '';
  String _selectedCleaningHouseType = '';

  // 경비/배달/기타 등 2단계 선택 후 요약 화면용
  String _selectedOtherSubCategoryLabelKey = '';

  // 증상도 표시 문자열이 아닌 키로 보관 (다국어 100% 변환 보장)
  final List<String> _selectedSymptomKeys = [];
  final TextEditingController _etcController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();

  bool _shownDefaultLocationInfo = false;
  final ScrollController _scrollController = ScrollController();

  /// 레이더 강제 제어: 위저드 복귀 시 result==true 이면 여기서 시퀀스 구동
  bool _isSearching = false;
  bool _isRadarComplete = false;
  Timer? _radarCompleteTimer;
  Timer? _radarResetTimer;
  Timer? _wizardRadarTimer;

  static const String _symptomOtherKey = 'symptom_other';

  // 서브카테고리 ID(언어 독립) -> 증상 키 리스트
  final Map<String, List<String>> _symptomKeyData = {
    'ac': ['symptom_ac_no_cold_air', 'symptom_ac_noise', 'symptom_ac_water_sound', 'symptom_ac_not_cool', _symptomOtherKey],
    'household': ['symptom_household_power', 'symptom_household_noise', 'symptom_household_stopped', 'symptom_household_broken', _symptomOtherKey],
    'electric': ['symptom_electric_breaker', 'symptom_electric_burn_smell', 'symptom_electric_flicker', 'symptom_electric_leak', _symptomOtherKey],
    'plumbing': ['symptom_plumbing_leak', 'symptom_plumbing_clog', 'symptom_plumbing_backflow', 'symptom_plumbing_low_pressure', _symptomOtherKey],
  };

  @override
  void initState() {
    super.initState();
    _initLocation();

    // radarProvider 구독 추가
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.listenManual(radarProvider, (prev, next) {
        if (prev != null && next > prev) {
          _triggerRadar(); // 기존 레이더 표시 함수 호출
        }
      });
    });
  }

  void _triggerRadar() {
    if (!mounted) return;
    _radarCompleteTimer?.cancel();
    _radarResetTimer?.cancel();
    setState(() {
      _isSearching = true;
      _isRadarComplete = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        final targetOffset =
            _scrollController.position.maxScrollExtent * 0.35;
        _scrollController.animateTo(
          targetOffset,
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeInOut,
        );
      }
    });
    _radarCompleteTimer = Timer(const Duration(milliseconds: 4500), () {
      if (!mounted) return;
      setState(() => _isRadarComplete = true);
    });
    _radarResetTimer = Timer(const Duration(milliseconds: 6500), () {
      if (!mounted) return;
      setState(() {
        _isSearching = false;
        _isRadarComplete = false;
      });
    });
  }

  Future<void> _initLocation() async {
    final (loc, usedDefault) = await getUserLocationOrDefault();
    if (!mounted) return;
    // ExpertCard 내부에서 거리 계산을 수행하므로, 여기서는 권한 안내만 유지한다.
    if (usedDefault && !_shownDefaultLocationInfo) {
      _shownDefaultLocationInfo = true;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n('location_permission_denied_vientiane_default'),
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    _radarCompleteTimer?.cancel();
    _radarResetTimer?.cancel();
    _wizardRadarTimer?.cancel();
    _etcController.dispose();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: _buildAppBar(),
      body: PopScope(
        canPop: _currentView == HomeView.main,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop) _goBack();
        },
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: _buildCurrentBody(),
        ),
      ),
    );
  }

  void _goBack() {
    setState(() {
      if (_currentView == HomeView.cleaningOptions) {
        _currentView = HomeView.subCategory;
      } else if (_currentView == HomeView.otherSummary) {
        _currentView = HomeView.subCategory;
      } else if (_currentView == HomeView.symptoms) {
        _currentView = HomeView.subCategory;
      } else if (_currentView == HomeView.subCategory) {
        _currentView = HomeView.main;
      }
    });
  }

  /// 3단계 [다음 단계로] 클릭 시: 신청 완료 알림창 후 메인 복귀.
  /// 확장성 코드 매립:
  /// - [결제 시스템] 연동: 여기서 결제 단계 화면으로 이동하거나, 결제 API 호출 전 상태 저장.
  /// - [GPS 위치 정보] 연동: 신청 전/후 사용자 위치 수집 및 서버 전송 로직 추가.
  /// - [회원가입] 연동: 비로그인 사용자일 경우 로그인/회원가입 유도 후 신청 완료 처리.
  void _onStep3Submit() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(context.l10n('application_complete_title')),
        content: Text(context.l10n('application_complete_message')),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              setState(() {
                _currentView = HomeView.main;
                _selectedCategoryKey = '';
                _selectedSubCategoryId = '';
                _selectedCleaningSubCategoryId = '';
                _selectedCleaningSubCategoryLabelKey = '';
                _selectedOtherSubCategoryLabelKey = '';
                _selectedSymptomKeys.clear();
                _etcController.clear();
              });
            },
            child: Text(context.l10n('confirm')),
          ),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    final bool isMain = _currentView == HomeView.main;
    return AppBar(
      backgroundColor: AppTheme.background,
      foregroundColor: AppTheme.textPrimary,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      toolbarHeight: 56,
      automaticallyImplyLeading: false,
      titleSpacing: 0,
      shape: const Border(bottom: BorderSide(color: AppTheme.line)),
      title: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppTheme.contentMaxWidth + 40),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                if (!isMain)
                  IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new, size: 20, color: AppTheme.textPrimary),
                    tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                    onPressed: _goBack,
                  ),
                Expanded(
                  child: isMain
                      ? _buildLogo(context)
                      : Text(
                          context.l10n(_selectedCategoryKey),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                ),
                if (isMain) _buildAccountActions(context),
                if (widget.onLocaleChanged != null) _buildLanguageMenu(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// A안 v2 로고: 파란 둥근 타일 + 흰색 체크 방패 + 앱 이름(번역 키 app_bar_title)
  Widget _buildLogo(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: AppTheme.primary,
              borderRadius: BorderRadius.circular(9),
            ),
            child: const Icon(Icons.verified_user, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              context.l10n('app_bar_title'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
                color: AppTheme.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 로그아웃 상태: 로그인 버튼 / 로그인 상태: 전문가 계정(user_type == expert)에게만 수신함 버튼
  Widget _buildAccountActions(BuildContext context) {
    return StreamBuilder(
      stream: auth.authStateChanges(),
      builder: (context, authSnapshot) {
        final user = authSnapshot.data;
        if (user == null || user.isAnonymous) {
          return _HomeAccountStatusAction(
            onLoginTap: () {
              context.push('/login');
            },
          );
        }
        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: firestore.collection(kColUsers).doc(user.uid).snapshots(),
          builder: (context, userSnapshot) {
            final data = userSnapshot.data?.data();
            final bool isExpert = data?[UserFields.userType] == kUserTypeExpert;
            if (!isExpert) return const SizedBox.shrink();
            return IconButton(
              icon: const Icon(Icons.move_to_inbox_outlined, color: AppTheme.textPrimary),
              tooltip: context.l10n('expert_inbox_title'),
              onPressed: () {
                context.push('/expert_inbox');
              },
            );
          },
        );
      },
    );
  }

  /// 언어 선택: 지구본 + 현재 언어 코드 알약 (선택지·동작은 기존 그대로)
  Widget _buildLanguageMenu(BuildContext context) {
    final String code = Localizations.localeOf(context).languageCode.toUpperCase();
    return PopupMenuButton<Locale>(
      tooltip: context.l10n('language'),
      color: Colors.white,
      onSelected: widget.onLocaleChanged!,
      itemBuilder: (context) => [
        PopupMenuItem(value: const Locale('ko'), child: Text(context.l10n('lang_ko'))),
        PopupMenuItem(value: const Locale('lo'), child: Text(context.l10n('lang_lo'))),
        PopupMenuItem(value: const Locale('en'), child: Text(context.l10n('lang_en'))),
      ],
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        margin: const EdgeInsets.only(left: 4),
        decoration: BoxDecoration(
          border: Border.all(color: AppTheme.line),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.public, size: 18, color: AppTheme.textPrimary),
            const SizedBox(width: 6),
            Text(
              code,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCurrentBody() {
    switch (_currentView) {
      case HomeView.main:
        return _buildMainContent();
      case HomeView.subCategory:
        return _buildSubCategoryContent();
      case HomeView.symptoms:
        return _buildSymptomContent();
      case HomeView.cleaningOptions:
        return _buildCleaningOptionsContent();
      case HomeView.otherSummary:
        return _buildOtherSummaryContent();
    }
  }

  Widget _buildMainContent() {
    return Column(
      key: const ValueKey('main'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_currentView == HomeView.main)
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppTheme.contentMaxWidth),
              child: const WelcomeBanner(),
            ),
          ),
        Expanded(
          child: SingleChildScrollView(
            controller: _scrollController,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.only(left: 20, right: 20, top: 0, bottom: 8),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: AppTheme.contentMaxWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 8),
                    _buildSearchBar(context),
                    const SizedBox(height: 20),
                    Text(
                      context.l10n('section_expert_headline'),
                      style: const TextStyle(
                        fontSize: 22.0,
                        height: 1.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      context.l10n('section_expert_services'),
                      style: kHomeSectionTitleTextStyle,
                    ),
                    const SizedBox(height: 10),
                    CategoryGrid(
                      onCategorySelected: (labelKey) => _openWizard(labelKey),
                    ),
                    const SizedBox(height: 24),
                    _buildNearbyExpertsSection(),
                    const SizedBox(height: 16),
                    QuickJobsSection(firebaseService: _firebaseService),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        ),
        // 사령관 지침: [적용] 버튼 영구 제거 — 하단 여백은 알바 섹션·도트 배치에 활용
      ],
    );
  }

  /// 셋째 지침: 위저드 이동 함수 — result==true 시 레이더 강제 구동
  Future<void> _openWizard(String categoryKey) async {
    final result = await context.push<dynamic>(
      '/wizard',
      extra: <String, dynamic>{
        'categoryKey': categoryKey,
      },
    );
    if (result == true || result == 'showRadar') {
      setState(() => _isSearching = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          final targetOffset = _scrollController.position.maxScrollExtent * 0.35;
          _scrollController.animateTo(
            targetOffset,
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeInOut,
          );
        }
      });
      _wizardRadarTimer?.cancel();
      _wizardRadarTimer = Timer(const Duration(seconds: 3), () {
        if (!mounted) return;
        setState(() {
          _isSearching = false;
        });
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28)),
            content: Text(context.l10n('radar_complete_delivered')),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(context.l10n('confirm')),
              ),
            ],
          ),
        );
      });
    }
  }

  Widget _buildNearbyExpertsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.l10n('experts_nearby_title'),
          style: kHomeSectionTitleTextStyle,
        ),
        const SizedBox(height: 4),
        if (_isSearching)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RadarScanningWidget(
                    size: 280,
                    isComplete: _isRadarComplete,
                    stageLabels: [
                      context.l10n('radar_stage_1km'),
                      context.l10n('radar_stage_3km'),
                      context.l10n('radar_stage_5km_plus'),
                    ],
                  ),
                ],
              ),
            ),
          )
        else
          _NearbyExpertsSectionBody(),
      ],
    );
  }

  Widget _buildSearchBar(BuildContext context) {
    final BorderRadius radius = BorderRadius.circular(AppTheme.radiusInput);
    return Material(
      color: AppTheme.surfaceSubtle,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: const BorderSide(color: AppTheme.inputBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openSearchDialog(context),
        child: SizedBox(
          height: AppTheme.searchHeight,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppTheme.space16),
            child: Row(
              children: [
                const Icon(Icons.search, color: AppTheme.textSecondary, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    context.l10n('search_placeholder'),
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 15,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    softWrap: false,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openSearchDialog(BuildContext context) {
    _searchController.text = '';

    final cityKeys = <String>[
      'city_vientiane',
      'city_luang_prabang',
      'city_pakse',
      'city_savannakhet',
    ];
    final recommendedKeys = <String>[
      'search_keyword_move',
      'search_keyword_cleaning',
      'search_keyword_repair',
    ];

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.l10n('search_ready_title')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.l10n('search_ready_body')),
            const SizedBox(height: 12),
            TextField(
              controller: _searchController,
              autofocus: true,
              decoration: InputDecoration(
                hintText: context.l10n('search_placeholder'),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (v) {
                if (_isMoveQuery(context, v)) {
                  Navigator.of(ctx).pop();
                  _goToCleaningSubCategory();
                }
              },
              onSubmitted: (v) {
                Navigator.of(ctx).pop();
                _handleSearchQuery(v);
              },
            ),
            const SizedBox(height: 16),
            Text(context.l10n('search_recommended'), style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final k in recommendedKeys)
                  ActionChip(
                    label: Text(context.l10n(k)),
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _handleSearchQuery(context.l10n(k));
                    },
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(context.l10n('search_city_hint'), style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final k in cityKeys)
                  FilterChip(
                    label: Text(context.l10n(k)),
                    selected: false,
                    onSelected: (_) {},
                  ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(context.l10n('confirm')),
          ),
        ],
      ),
    );
  }

  void _handleSearchQuery(String query) {
    if (_isMoveQuery(context, query)) {
      _goToCleaningSubCategory();
      return;
    }
    if (_isAcQuery(query)) {
      _showAcChoiceDialog();
      return;
    }
    // 현재는 “준비 중” 단계로만 안내. (요구: AlertDialog 또는 추천어 노출)
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(context.l10n('search_not_ready_yet')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(context.l10n('confirm')),
          ),
        ],
      ),
    );
  }

  bool _isMoveQuery(BuildContext context, String raw) {
    final q = raw.toLowerCase();
    final trigger = context.l10n('search_keyword_move_trigger').toLowerCase();
    return q.contains(trigger) || q.contains('\uC774\uC0AC') || q.contains('moving') || q.contains('move') || q.contains('ຍ້າຍ');
  }

  bool _isAcQuery(String raw) {
    final q = raw.toLowerCase();
    return q.contains('\uC5D0\uC5B4\uCEE8') ||
        q.contains('aircon') ||
        q.contains('air conditioner') ||
        q.contains('ac ') ||
        q == 'ac' ||
        q.contains('ແອກ');
  }

  void _showAcChoiceDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.l10n('search_ac_choice_title')),
        content: Text(context.l10n('search_ac_choice_message')),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              setState(() {
                _selectedCategoryKey = 'expert_repair';
                _selectedSubCategoryId = 'ac';
                _selectedSymptomKeys.clear();
                _etcController.clear();
                _currentView = HomeView.symptoms;
              });
            },
            child: Text(context.l10n('search_ac_choice_repair')),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              setState(() {
                _selectedCategoryKey = 'expert_cleaning';
                _selectedCleaningSubCategoryId = 'appliance';
                _selectedCleaningSubCategoryLabelKey = 'sub_cleaning_appliance';
                _selectedCleaningSize = '';
                _selectedCleaningHouseType = '';
                _currentView = HomeView.cleaningOptions;
              });
            },
            child: Text(context.l10n('search_ac_choice_cleaning')),
          ),
        ],
      ),
    );
  }

  void _goToCleaningSubCategory() {
    setState(() {
      _selectedCategoryKey = 'expert_cleaning';
      _selectedCleaningSubCategoryId = '';
      _selectedCleaningSubCategoryLabelKey = '';
      _selectedOtherSubCategoryLabelKey = '';
      _currentView = HomeView.subCategory;
    });
  }

  /// v44.0 복구: 전 카테고리 2단계(소분류) 리스트. 수리 로직은 기존 유지.
  static List<Map<String, String>> _getSubCategoryItems(String categoryKey) {
    switch (categoryKey) {
      case 'expert_repair':
        return [
          {'id': 'ac', 'labelKey': 'service_ac'},
          {'id': 'household', 'labelKey': 'service_household'},
          {'id': 'electric', 'labelKey': 'service_electric'},
          {'id': 'plumbing', 'labelKey': 'service_plumbing'},
        ];
      case 'expert_cleaning':
        return [
          {'id': 'move_in', 'labelKey': 'sub_cleaning_move_in'},
          {'id': 'house_cleaning', 'labelKey': 'sub_cleaning_house'},
          {'id': 'restaurant_cafe', 'labelKey': 'sub_cleaning_restaurant_cafe'},
          {'id': 'appliance', 'labelKey': 'sub_cleaning_appliance'},
          {'id': 'bedding', 'labelKey': 'sub_cleaning_bedding'},
          {'id': 'regular_visit', 'labelKey': 'sub_cleaning_regular_visit'},
        ];
      case 'expert_business':
        return [
          {'id': 'translate_docs', 'labelKey': 'sub_business_translate'},
          {'id': 'interpret', 'labelKey': 'sub_business_interpret'},
        ];
      case 'expert_moving':
        return [
          {'id': 'small', 'labelKey': 'sub_moving_small'},
          {'id': 'home', 'labelKey': 'sub_moving_home'},
          {'id': 'cargo', 'labelKey': 'sub_moving_cargo'},
        ];
      case 'expert_beauty':
        return [
          {'id': 'general', 'labelKey': 'sub_beauty_general'},
        ];
      case 'expert_tutoring':
        return [
          {'id': 'lang', 'labelKey': 'sub_tutor_lang'},
          {'id': 'it', 'labelKey': 'sub_tutor_it'},
          {'id': 'music', 'labelKey': 'sub_tutor_music'},
        ];
      case 'expert_events':
        return [
          {'id': 'party', 'labelKey': 'sub_events_party'},
          {'id': 'photo_video', 'labelKey': 'sub_events_photo_video'},
          {'id': 'catering', 'labelKey': 'sub_events_catering'},
        ];
      case 'expert_vehicle':
        return [
          {'id': 'repair', 'labelKey': 'sub_vehicle_repair'},
          {'id': 'rental', 'labelKey': 'sub_vehicle_rental'},
        ];
      case 'expert_interior':
        return [
          {'id': 'partial', 'labelKey': 'sub_interior_partial'},
          {'id': 'remodel', 'labelKey': 'sub_interior_remodel'},
        ];
      default:
        return [{'id': 'general', 'labelKey': 'symptom_other'}];
    }
  }

  Widget _buildSubCategoryContent() {
    final subItems = _getSubCategoryItems(_selectedCategoryKey);
    final isRepair = _selectedCategoryKey == 'expert_repair';

    return Padding(
      key: ValueKey('sub_$_selectedCategoryKey'),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n('repair_subcategory_title'),
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            context.l10n(_selectedCategoryKey),
            style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 20),
          Expanded(
            child: ListView.separated(
              itemCount: subItems.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final item = subItems[index];
                final String id = item['id']!;
                final String labelKey = item['labelKey']!;
                return ListTile(
                  tileColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(28),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  title: Text(
                    context.l10n(labelKey),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  trailing: const Icon(
                    Icons.arrow_forward_ios,
                    size: 14,
                    color: Color(0xFF1E3A8A),
                  ),
                  onTap: () {
                    setState(() {
                      if (isRepair) {
                        _selectedSubCategoryId = id;
                        _selectedSymptomKeys.clear();
                        _etcController.clear();
                        _currentView = HomeView.symptoms;
                      } else if (_selectedCategoryKey == 'expert_cleaning') {
                        _selectedCleaningSubCategoryId = id;
                        _selectedCleaningSubCategoryLabelKey = labelKey;
                        _selectedCleaningSize = '';
                        _selectedCleaningHouseType = '';
                        _currentView = HomeView.cleaningOptions;
                      } else {
                        _selectedOtherSubCategoryLabelKey = labelKey;
                        _currentView = HomeView.otherSummary;
                      }
                    });
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOtherSummaryContent() {
    return SingleChildScrollView(
      key: const ValueKey('other_summary'),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n(_selectedCategoryKey),
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
              color: Color(0xFF7C3AED),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            context.l10n(_selectedOtherSubCategoryLabelKey),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 30),
          SizedBox(
            width: double.infinity,
            height: 60,
            child: ElevatedButton(
              onPressed: _onStep3Submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF7C3AED),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28),
                ),
              ),
              child: Text(
                context.l10n('next_step'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSymptomContent() {
    // 수리만 증상 선택. 청소는 2단계 선택 후 cleaningOptions으로 직행하므로 여기 오지 않음.
    final symptomKeys = _symptomKeyData[_selectedSubCategoryId] ?? [_symptomOtherKey];
    final String questionKey = switch (_selectedSubCategoryId) {
      'ac' => 'repair_question_ac',
      'household' => 'repair_question_household',
      'electric' => 'repair_question_electric',
      'plumbing' => 'repair_question_plumbing',
      _ => 'repair_question_generic',
    };

    return SingleChildScrollView(
      key: const ValueKey('symptoms'),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                context.l10n('repair_step_label'),
                style: const TextStyle(
                  color: Color(0xFF7C3AED),
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: const LinearProgressIndicator(
                    value: 0.33,
                    minHeight: 6,
                    backgroundColor: Colors.white,
                    color: Color(0xFF7C3AED),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 30),
          Text(
            context.l10n(questionKey),
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Text(
            context.l10n('repair_select_all_hint'),
            style: TextStyle(color: Colors.grey.shade600),
          ),
          const SizedBox(height: 25),
          ...symptomKeys.map((symptomKey) {
            final isSelected = _selectedSymptomKeys.contains(symptomKey);
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: isSelected
                      ? const Color(0xFF7C3AED)
                      : Colors.transparent,
                  width: 2,
                ),
              ),
              child: CheckboxListTile(
                title: Text(
                  context.l10n(symptomKey),
                  style: const TextStyle(fontWeight: FontWeight.w500),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                value: isSelected,
                activeColor: const Color(0xFF7C3AED),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28),
                ),
                onChanged: (val) {
                  setState(() {
                    if (val == true) {
                      _selectedSymptomKeys.add(symptomKey);
                    } else {
                      _selectedSymptomKeys.remove(symptomKey);
                    }
                  });
                },
              ),
            );
          }),
          if (_selectedSymptomKeys.contains(_symptomOtherKey))
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: TextField(
                controller: _etcController,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: context.l10n('repair_other_hint'),
                  fillColor: Colors.white,
                  filled: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(28),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.all(20),
                ),
              ),
            ),
          const SizedBox(height: 30),
          SizedBox(
            width: double.infinity,
            height: 60,
            child: ElevatedButton(
              onPressed: _selectedSymptomKeys.isNotEmpty ? _onStep3Submit : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF7C3AED),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28),
                ),
              ),
              child: Text(
                context.l10n('next_step'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // 급구 알바 섹션 및 매핑 로직은 분리된 컴포넌트로 이동됨.

  /// Cleaning 카테고리 전용 3뎁스: 공간 크기(S/M/L) + 주거 형태 버튼 (2단계 선택 후에만 진입)
  Widget _buildCleaningOptionsContent() {
    return SingleChildScrollView(
      key: ValueKey('cleaning_options_$_selectedCleaningSubCategoryId'),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                context.l10n('repair_step_label'),
                style: const TextStyle(
              color: Color(0xFF7C3AED),
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: const LinearProgressIndicator(
                    value: 0.33,
                    minHeight: 6,
                    backgroundColor: Colors.white,
                color: Color(0xFF7C3AED),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 30),
          if (_selectedCleaningSubCategoryLabelKey.isNotEmpty)
            Text(
              context.l10n(_selectedCleaningSubCategoryLabelKey),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          if (_selectedCleaningSubCategoryLabelKey.isNotEmpty)
            const SizedBox(height: 8),
          Text(
            context.l10n('expert_cleaning'),
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Text(
            context.l10n('repair_select_all_hint'),
            style: TextStyle(color: Colors.grey.shade600),
          ),
          const SizedBox(height: 25),
          Text(
            context.l10n('cleaning_size_s'),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildCleaningChoiceChip(
                labelKey: 'cleaning_size_s',
                isSelected: _selectedCleaningSize == 'S',
                onTap: () => setState(() => _selectedCleaningSize = 'S'),
              ),
              _buildCleaningChoiceChip(
                labelKey: 'cleaning_size_m',
                isSelected: _selectedCleaningSize == 'M',
                onTap: () => setState(() => _selectedCleaningSize = 'M'),
              ),
              _buildCleaningChoiceChip(
                labelKey: 'cleaning_size_l',
                isSelected: _selectedCleaningSize == 'L',
                onTap: () => setState(() => _selectedCleaningSize = 'L'),
              ),
            ],
          ),
          const SizedBox(height: 30),
          Text(
            context.l10n('cleaning_house_studio'),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildCleaningChoiceChip(
                labelKey: 'cleaning_house_studio',
                isSelected: _selectedCleaningHouseType == 'studio',
                onTap: () => setState(() => _selectedCleaningHouseType = 'studio'),
              ),
              _buildCleaningChoiceChip(
                labelKey: 'cleaning_house_1br',
                isSelected: _selectedCleaningHouseType == '1br',
                onTap: () => setState(() => _selectedCleaningHouseType = '1br'),
              ),
              _buildCleaningChoiceChip(
                labelKey: 'cleaning_house_2br',
                isSelected: _selectedCleaningHouseType == '2br',
                onTap: () => setState(() => _selectedCleaningHouseType = '2br'),
              ),
              _buildCleaningChoiceChip(
                labelKey: 'cleaning_house_house',
                isSelected: _selectedCleaningHouseType == 'house',
                onTap: () => setState(() => _selectedCleaningHouseType = 'house'),
              ),
            ],
          ),
          const SizedBox(height: 30),
          SizedBox(
            width: double.infinity,
            height: 60,
            child: ElevatedButton(
              onPressed: (_selectedCleaningSize.isNotEmpty && _selectedCleaningHouseType.isNotEmpty)
                  ? _onStep3Submit
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF7C3AED),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28),
                ),
              ),
              child: Text(
                context.l10n('next_step'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCleaningChoiceChip({
    required String labelKey,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: ChoiceChip(
          label: Text(
            context.l10n(labelKey),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          selected: isSelected,
          selectedColor: const Color(0xFF7C3AED),
          labelStyle: TextStyle(
            color: isSelected ? Colors.white : Colors.black,
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
          onSelected: (_) => onTap(),
        ),
      ),
    );
  }
}

class _HomeAccountStatusAction extends StatelessWidget {
  const _HomeAccountStatusAction({required this.onLoginTap});
  final VoidCallback onLoginTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onLoginTap,
      tooltip: context.l10n('home_phone_login_short'),
      icon: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.account_circle_outlined, color: Color(0xFF1E293B)),
          const SizedBox(width: 4),
          Text(
            context.l10n('home_phone_login_short'),
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: const Color(0xFF1E293B),
                  fontWeight: FontWeight.w600,
                ) ??
                const TextStyle(
                  color: Color(0xFF1E293B),
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
          ),
        ],
      ),
    );
  }
}

class _NearbyExpertsSectionBody extends StatefulWidget {
  @override
  State<_NearbyExpertsSectionBody> createState() =>
      _NearbyExpertsSectionBodyState();
}

class _NearbyExpertsSectionBodyState
    extends State<_NearbyExpertsSectionBody> {
  
  // 카테고리별 아이콘 매핑
  IconData _iconForCategory(String category, String? subCategory) {
    switch (subCategory) {
      case 'ac': return Icons.ac_unit;
      case 'plumbing': return Icons.plumbing;
      case 'electric': return Icons.electrical_services;
      case 'household': return Icons.home_repair_service;
      default:
        switch (category) {
          case 'expert_repair': return Icons.build;
          case 'expert_cleaning': return Icons.cleaning_services;
          case 'expert_moving': return Icons.local_shipping;
          case 'expert_beauty': return Icons.face;
          case 'expert_tutoring': return Icons.school;
          case 'expert_events': return Icons.celebration;
          case 'expert_vehicle': return Icons.directions_car;
          case 'expert_interior': return Icons.chair;
          case 'expert_business': return Icons.translate;
          default: return Icons.person;
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = Localizations.localeOf(context)
        .languageCode.toLowerCase().startsWith('ko')
        ? 'ko'
        : Localizations.localeOf(context)
            .languageCode.toLowerCase().startsWith('lo')
            ? 'lo'
            : 'en';

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('experts')
          .where('isAvailable', isEqualTo: true)
          .limit(5)
          .snapshots(),
      builder: (context, snapshot) {
        // 로딩 중
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Center(
              child: CircularProgressIndicator(
                color: AppTheme.primary,
                strokeWidth: 2,
              ),
            ),
          );
        }

        // 에러
        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Center(
              child: Text(
                context.l10n('experts_nearby_empty'),
                style: const TextStyle(color: AppTheme.textSecondary),
              ),
            ),
          );
        }

        // 데이터 없음
        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Center(
              child: Text(
                context.l10n('experts_nearby_empty'),
                style: const TextStyle(color: AppTheme.textSecondary),
              ),
            ),
          );
        }

        // 전문가 카드 목록
        return Column(
          children: docs.map((doc) {
            final data = doc.data() as Map<String, dynamic>;
            final name = (data['name_$lang'] as String?)
                ?? (data['name_ko'] as String?)
                ?? 'Expert';
            final category = data['category'] as String? ?? '';
            final subCategory = data['subCategory'] as String? ?? '';
            final lat = (data['latitude'] as num?)?.toDouble() ?? 17.9757;
            final lng = (data['longitude'] as num?)?.toDouble() ?? 102.6331;
            final isVerified = data['isVerified'] as bool? ?? false;

            return ExpertCard(
              name: name,
              expertLocation: LocationPoint(lat, lng),
              icon: _iconForCategory(category, subCategory),
              subtitle: context.l10n('experts_nearby_subtitle'),
              categoryLabel: category.isNotEmpty ? context.l10n(category) : null,
              onRequestQuote: category.isNotEmpty
                  ? () {
                      context.push(
                        '/wizard',
                        extra: <String, dynamic>{
                          'categoryKey': category,
                        },
                      );
                    }
                  : null,
              commanderApproved: isVerified,
              onTap: () {
                context.push(
                  '/expert_detail',
                  extra: <String, dynamic>{
                    'expertId': doc.id,
                    'data': data,
                  },
                );
              },
            );
          }).toList(),
        );
      },
    );
  }
}

class ExpertCard extends StatefulWidget {
  const ExpertCard({
    super.key,
    required this.name,
    required this.expertLocation,
    required this.icon,
    required this.subtitle,
    required this.onTap,
    this.commanderApproved = false,
    this.partnerSerialId,
    this.photoUrl,
    this.distanceKm,
    this.categoryLabel,
    this.onRequestQuote,
  });

  final String name;
  final LocationPoint expertLocation;
  final IconData icon;
  final String subtitle;
  final VoidCallback onTap;
  final bool commanderApproved;
  final String? partnerSerialId;
  final String? photoUrl;
  /// 미제공 시 내부에서 계산
  final double? distanceKm;
  /// 전문가 분야 이름 (번역된 글자). 없으면 표시하지 않음
  final String? categoryLabel;
  /// 견적 요청 버튼을 눌렀을 때 동작. 없으면 버튼 대신 화살표 표시
  final VoidCallback? onRequestQuote;

  @override
  State<ExpertCard> createState() => _ExpertCardState();
}

class _ExpertCardState extends State<ExpertCard> {
  double? _distanceKm;
  bool _isCalculating = true;

  @override
  void initState() {
    super.initState();
    if (widget.distanceKm != null) {
      _distanceKm = widget.distanceKm;
      _isCalculating = false;
    } else {
      _calcDistance();
    }
  }

  Future<void> _calcDistance() async {
    setState(() => _isCalculating = true);
    final (userLoc, _) = await getUserLocationOrDefault();
    final km = distanceInKm(userLoc, widget.expertLocation);
    if (!mounted) return;
    setState(() {
      _distanceKm = km;
      _isCalculating = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final distanceText = _isCalculating
        ? context.l10n('distance_calculating')
        : context
            .l10n('distance_from_me')
            .replaceAll('{km}', (_distanceKm ?? 0).toStringAsFixed(1));

    Widget avatar = CircleAvatar(
      radius: 24,
      backgroundColor: AppTheme.primarySoft,
      child: widget.photoUrl != null && widget.photoUrl!.isNotEmpty
          ? ClipOval(
              child: Image.network(widget.photoUrl!, fit: BoxFit.cover, width: 48, height: 48),
            )
          : Icon(widget.icon, color: AppTheme.primary, size: 24),
    );
    if (widget.commanderApproved) {
      avatar = Stack(
        clipBehavior: Clip.none,
        children: [
          avatar,
          const Positioned(
            right: -2,
            bottom: -2,
            child: CommanderVerifiedBadgeChip(size: 20),
          ),
        ],
      );
    }

    final String? categoryLabel = widget.categoryLabel;
    final BorderRadius radius = BorderRadius.circular(AppTheme.radiusCard);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppTheme.background,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: const BorderSide(color: AppTheme.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
            child: Row(
              children: [
                avatar,
                const SizedBox(width: AppTheme.space12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.name,
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          if (categoryLabel != null && categoryLabel.isNotEmpty) ...[
                            Flexible(
                              child: Text(
                                categoryLabel,
                                style: const TextStyle(
                                  fontSize: 12,
                                  height: 1.5,
                                  color: AppTheme.textSecondary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 6),
                              child: Text(
                                '·',
                                style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                              ),
                            ),
                          ],
                          const Icon(Icons.location_on_outlined, size: 14, color: AppTheme.textSecondary),
                          const SizedBox(width: 2),
                          Flexible(
                            child: Text(
                              distanceText,
                              style: const TextStyle(
                                fontSize: 12,
                                height: 1.5,
                                color: AppTheme.textSecondary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (widget.onRequestQuote != null)
                  OutlinedButton(
                    onPressed: widget.onRequestQuote,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    child: Text(
                      context.l10n('expert_card_request_quote'),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        fontFamilyFallback: AppTheme.notoSansLaoFallback,
                      ),
                      maxLines: 1,
                    ),
                  )
                else
                  const Icon(Icons.chevron_right, color: AppTheme.textSecondary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
