// =============================================================================
// LoginScreen: /login 라우트 → Google 로그인 직접 실행
// 화면이 다시 그려져도 로그인은 한 번만 실행한다.
// 실패하면 홈으로 돌아가면서 실패 안내를 보여준다. (사용자가 직접 닫으면 안내 없음)
// =============================================================================
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/app_localizations.dart';
import '../../core/theme.dart';
import '../../core/translation_mapper.dart';
import '../../services/auth_service.dart';
import '../../services/google_auth_service.dart';

const String loginScreenRouteName = '/login';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _startGoogleLogin());
  }

  Future<void> _startGoogleLogin() async {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final errorText = context.l10n('google_login_error');
    try {
      final credential = await signInWithGoogle();
      if (!mounted) return;
      if (credential == null) {
        context.go('/main');
        return;
      }
      schedulePostLoginNavigationAfterAuth(
        sheetContext: context,
        closeSheet: () {},
        popToAppRoot: true,
      );
    } catch (e) {
      debugPrint('GOOGLE_LOGIN_ERROR: $e');
      if (!mounted) return;
      context.go('/main');
      messenger.showSnackBar(SnackBar(content: Text(errorText)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final code = Localizations.localeOf(context).languageCode;
    final lang = code.startsWith('ko')
        ? 'ko'
        : code.startsWith('lo')
            ? 'lo'
            : 'en';

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(color: AppTheme.primary),
            const SizedBox(height: 24),
            Text(
              kStaticUiTripleByMessageKey['google_login_loading']?[lang] ?? 'Signing in...',
              style: const TextStyle(fontSize: 14, color: AppTheme.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
