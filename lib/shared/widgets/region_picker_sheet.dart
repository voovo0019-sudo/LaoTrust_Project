import 'package:flutter/material.dart';

import '../../core/app_localizations.dart';
import '../../core/lao_regions.dart';
import '../../core/theme.dart';

/// 아래에서 올라오는 지역 고르기 창.
/// 결과: null = 고르지 않고 닫음 / '' = 전체([allowAll]일 때만) / 그 외 = 지역 id.
Future<String?> showRegionPickerSheet(
  BuildContext context, {
  String? selectedId,
  bool allowAll = false,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppTheme.background,
    constraints: const BoxConstraints(maxWidth: 560),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppTheme.radiusCard)),
    ),
    builder: (_) => _RegionPickerSheet(selectedId: selectedId, allowAll: allowAll),
  );
}

class _RegionPickerSheet extends StatefulWidget {
  const _RegionPickerSheet({required this.selectedId, required this.allowAll});

  final String? selectedId;
  final bool allowAll;

  @override
  State<_RegionPickerSheet> createState() => _RegionPickerSheetState();
}

class _RegionPickerSheetState extends State<_RegionPickerSheet> {
  String _query = '';

  static String _normalize(String s) => s.toLowerCase().replaceAll(' ', '');

  bool _matches(String id) {
    final q = _normalize(_query);
    if (q.isEmpty) return true;
    // 어느 언어로 적어도 찾는다. 수도 이름으로 찾으면 그 안의 구도 함께 나온다.
    final parent = laoRegionParentId(id);
    return <String>[
      ...kLaoRegions[id]!.values,
      if (parent != null) ...kLaoRegions[parent]!.values,
    ].any((name) => _normalize(name).contains(q));
  }

  Widget _row({required String id, required String label, bool indent = false}) {
    final selected = (widget.selectedId ?? '') == id;
    return ListTile(
      contentPadding: EdgeInsets.only(left: indent ? 40 : 20, right: 20),
      title: Text(
        label,
        style: TextStyle(
          fontSize: 15,
          height: 1.5,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
          color: selected ? AppTheme.primary : AppTheme.textPrimary,
        ),
      ),
      trailing: selected ? const Icon(Icons.check, color: AppTheme.primary) : null,
      onTap: () => Navigator.of(context).pop(id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    final ids = kLaoRegions.keys.where(_matches).toList();
    final showAll = widget.allowAll && _query.trim().isEmpty;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.7,
        child: Column(
          children: [
            Text(
              context.l10n('job_region_select'),
              style: const TextStyle(
                fontSize: 18,
                height: 1.5,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: TextField(
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: context.l10n('job_region_search_hint'),
                  prefixIcon: const Icon(Icons.search, color: AppTheme.textSecondary),
                ),
              ),
            ),
            Expanded(
              child: ids.isEmpty
                  ? Center(
                      child: Text(
                        context.l10n('job_region_no_result'),
                        style: const TextStyle(color: AppTheme.textSecondary),
                      ),
                    )
                  : ListView(
                      children: [
                        if (showAll) _row(id: '', label: context.l10n('job_region_all')),
                        for (final id in ids)
                          _row(
                            id: id,
                            label: id == 'LA-VT'
                                ? context
                                    .l10n('job_region_whole')
                                    .replaceAll('{name}', laoRegionName(id, lang))
                                : laoRegionName(id, lang),
                            indent: laoRegionParentId(id) != null,
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
