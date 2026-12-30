import '../../core/lao_regions.dart';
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
