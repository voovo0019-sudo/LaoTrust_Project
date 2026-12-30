import 'package:flutter/material.dart';

import '../../core/app_localizations.dart';
import '../../core/lao_regions.dart';
import 'option_picker_sheet.dart';

/// 지역 고르기 창.
/// 결과: null = 고르지 않고 닫음 / '' = 전체([allowAll]일 때만) / 그 외 = 지역 id.
Future<String?> showRegionPickerSheet(
  BuildContext context, {
  String? selectedId,
  bool allowAll = false,
}) {
  final lang = Localizations.localeOf(context).languageCode;
  return showOptionPickerSheet(
    context,
    title: context.l10n('job_region_select'),
    searchHint: context.l10n('job_region_search_hint'),
    emptyText: context.l10n('job_region_no_result'),
    selectedId: selectedId,
    allLabel: allowAll ? context.l10n('job_region_all') : null,
    options: [
      for (final id in kLaoRegions.keys)
        PickerOption(
          id: id,
          label: id == 'LA-VT'
              ? context.l10n('job_region_whole').replaceAll('{name}', laoRegionName(id, lang))
              : laoRegionName(id, lang),
          indent: laoRegionParentId(id) != null,
          // 수도 이름으로 찾으면 그 안의 구도 함께 나온다.
          searchTerms: [
            ...kLaoRegions[id]!.values,
            ...?kLaoRegions[laoRegionParentId(id)]?.values,
          ],
        ),
    ],
  );
}
