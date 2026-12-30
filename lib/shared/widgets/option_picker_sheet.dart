import 'package:flutter/material.dart';

import '../../core/theme.dart';

/// 고르기 창의 한 줄. [searchTerms]에 여러 언어 이름을 넣으면 어느 언어로도 찾힌다.
class PickerOption {
  const PickerOption({
    required this.id,
    required this.label,
    required this.searchTerms,
    this.indent = false,
  });

  final String id;
  final String label;
  final List<String> searchTerms;
  final bool indent;
}

/// 검색용 글자 정리: 대소문자와 띄어쓰기 차이를 무시한다.
String normalizeForSearch(String s) => s.toLowerCase().replaceAll(RegExp(r'\s+'), '');

/// 아래에서 올라오는 검색 가능한 고르기 창. 고르지 않고 닫으면 null.
/// [allLabel]을 주면 맨 위에 '전체' 줄이 생기고, 그 줄의 결과는 빈 글자('')다.
Future<String?> showOptionPickerSheet(
  BuildContext context, {
  required String title,
  required String searchHint,
  required String emptyText,
  required List<PickerOption> options,
  String? selectedId,
  String? allLabel,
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
    builder: (_) => _OptionPickerSheet(
      title: title,
      searchHint: searchHint,
      emptyText: emptyText,
      options: options,
      selectedId: selectedId ?? '',
      allLabel: allLabel,
    ),
  );
}

class _OptionPickerSheet extends StatefulWidget {
  const _OptionPickerSheet({
    required this.title,
    required this.searchHint,
    required this.emptyText,
    required this.options,
    required this.selectedId,
    required this.allLabel,
  });

  final String title;
  final String searchHint;
  final String emptyText;
  final List<PickerOption> options;
  final String selectedId;
  final String? allLabel;

  @override
  State<_OptionPickerSheet> createState() => _OptionPickerSheetState();
}

class _OptionPickerSheetState extends State<_OptionPickerSheet> {
  String _query = '';

  Widget _row({required String id, required String label, bool indent = false}) {
    final selected = widget.selectedId == id;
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
    final q = normalizeForSearch(_query);
    final shown = widget.options
        .where((o) => q.isEmpty || o.searchTerms.any((t) => normalizeForSearch(t).contains(q)))
        .toList();
    final allLabel = widget.allLabel;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.7,
        child: Column(
          children: [
            Text(
              widget.title,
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
                  hintText: widget.searchHint,
                  prefixIcon: const Icon(Icons.search, color: AppTheme.textSecondary),
                ),
              ),
            ),
            Expanded(
              child: shown.isEmpty
                  ? Center(
                      child: Text(
                        widget.emptyText,
                        style: const TextStyle(color: AppTheme.textSecondary),
                      ),
                    )
                  : ListView(
                      children: [
                        if (allLabel != null && q.isEmpty) _row(id: '', label: allLabel),
                        for (final o in shown) _row(id: o.id, label: o.label, indent: o.indent),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
