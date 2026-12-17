import 'package:flutter/material.dart';

import '../../../core/app_localizations.dart';
import '../../../core/theme.dart';

/// v6.0 — 9대 전문가 서비스 카테고리 타일 (A안 v2, 2026-12-17)
/// 옅은 바탕 타일 + 선 아이콘 + 강조색 하나. 휴대폰 3열 · 넓은 화면 9열.
/// 카테고리 순서 · 번역 키 · onCategorySelected 동작은 v5.0 그대로.
/// 아이콘은 다음 단계에서 lucide_icons_flutter로 교체 예정 (지금은 Material outlined).
class CategoryGrid extends StatelessWidget {
  const CategoryGrid({
    super.key,
    required this.onCategorySelected,
  });

  final ValueChanged<String> onCategorySelected;

  static const List<(String, IconData)> _services = [
    ('expert_cleaning', Icons.cleaning_services_outlined),
    ('expert_moving', Icons.local_shipping_outlined),
    ('expert_repair', Icons.build_outlined),
    ('expert_interior', Icons.home_work_outlined),
    ('expert_business', Icons.translate),
    ('expert_beauty', Icons.spa_outlined),
    ('expert_tutoring', Icons.menu_book_outlined),
    ('expert_events', Icons.celebration_outlined),
    ('expert_vehicle', Icons.directions_car_filled_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool wide = constraints.maxWidth >= 900;
        final int columns = wide ? 9 : 3;
        final double gap = wide ? AppTheme.space12 : 10;

        return GridView.builder(
          padding: EdgeInsets.zero,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: gap,
            crossAxisSpacing: gap,
            mainAxisExtent: AppTheme.tileHeight,
          ),
          itemCount: _services.length,
          itemBuilder: (context, index) {
            final (String labelKey, IconData icon) = _services[index];
            final BorderRadius radius = BorderRadius.circular(AppTheme.radiusTile);

            return Material(
              color: AppTheme.surfaceSubtle,
              borderRadius: radius,
              child: InkWell(
                onTap: () => onCategorySelected(labelKey),
                borderRadius: radius,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        icon,
                        color: AppTheme.primary,
                        size: 28,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        context.l10n(labelKey),
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          fontWeight: FontWeight.w500,
                          color: AppTheme.textPrimary,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
