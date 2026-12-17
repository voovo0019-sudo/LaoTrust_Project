import 'package:flutter/material.dart';
import '../../../core/app_localizations.dart';
import '../../../core/firebase_service.dart';
import '../../../core/theme.dart';

/// 홈 큰 제목 (A안 v2, 2026-12-17)
/// 로그인 상태이고 이름이 있으면: "{이름}님, 무엇을 도와드릴까요?" (번역 키 home_greeting_named)
/// 로그아웃이거나 이름이 없으면: "어떤 도움이 필요하세요?" (번역 키 section_expert_headline)
/// 이름 찾는 순서는 이전 판 그대로: 전화번호 끝 4자리 → Google 표시 이름 → 이메일 앞부분
class WelcomeBanner extends StatelessWidget {
  const WelcomeBanner({super.key});

  static const TextStyle _headlineStyle = TextStyle(
    fontSize: 22.0,
    height: 1.5,
    fontWeight: FontWeight.w700,
    color: AppTheme.textPrimary,
  );

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: auth.authStateChanges(),
      builder: (context, snapshot) {
        final user = snapshot.data;
        String name = '';
        if (user != null) {
          final phone = user.phoneNumber ?? '';
          final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
          if (digits.length >= 4) {
            name = digits.substring(digits.length - 4);
          } else {
            final displayName = user.displayName?.trim() ?? '';
            final email = user.email ?? '';
            final emailPrefix = email.contains('@') ? email.split('@').first : email;
            name = displayName.isNotEmpty ? displayName : emailPrefix;
          }
        }

        final String text = name.isNotEmpty
            ? context.l10n('home_greeting_named').replaceAll('{name}', name)
            : context.l10n('section_expert_headline');

        return Text(text, style: _headlineStyle);
      },
    );
  }
}
