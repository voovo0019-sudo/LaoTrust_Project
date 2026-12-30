import 'package:flutter/widgets.dart';

import '../../core/app_localizations.dart';
import '../../core/firebase_service.dart';
import '../../core/lao_regions.dart';
import '../../core/quick_job_triple_map_builder.dart';
import '../../data/firestore_schema.dart';

/// 공고의 화면 표시용 장소: 지역 이름 뒤에 자세한 위치([detail])를 붙인다.
/// 지역이 없는 예전 공고는 [detail]만 보인다. 홈과 일자리 탭이 함께 쓴다.
String jobPlaceLine(Map<String, dynamic> job, String detail, String lang) {
  final region = laoRegionFullName(job[JobFields.regionId]?.toString() ?? '', lang);
  if (region.isEmpty) return detail;
  final m = job['locMap'] ?? job[JobFields.locationI18n];
  final hasDetail = m is Map && m.values.any((v) => v.toString().trim().isNotEmpty);
  return hasDetail && detail.isNotEmpty ? '$region · $detail' : region;
}

/// 공고 한 항목을 지금 언어로 읽는다. [part]는 title / loc / salary / detail.
/// 견본 공고는 번역 키(titleKey 등), 실제 공고는 세 언어 묶음(titleMap 등)을 쓴다.
String jobText(BuildContext context, Map<String, dynamic> job, String part) {
  final key = job['${part}Key'];
  if (key != null) return context.l10n(key.toString().trim());
  const storedNames = {
    'title': JobFields.titleI18n,
    'loc': JobFields.locationI18n,
    'salary': JobFields.salaryI18n,
    'detail': JobFields.descriptionI18n,
  };
  final stored = job['${part}Map'] ?? job[storedNames[part]];
  if (stored == null) return '';
  return pickQuickJobI18nForDisplay(
    healQuickJobI18nField(stored),
    Localizations.localeOf(context).languageCode,
    context,
  );
}

/// 지금 로그인한 사람이 올린 공고인지.
bool isMyJob(Map<String, dynamic> job) {
  final uid = auth.currentUser?.uid;
  return uid != null && job['isSample'] != true && job[JobFields.employerId]?.toString() == uid;
}

bool isJobExpired(DateTime? deadline) => deadline != null && deadline.isBefore(DateTime.now());
