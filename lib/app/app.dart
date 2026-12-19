import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../core/diag.dart';
import '../features/auth/login_screen.dart';
import '../features/shell/cat_shell.dart';
import '../state/cat_controller.dart';
import '../widgets/common.dart';
import 'theme.dart';

class ChizenCatManagerApp extends StatefulWidget {
  const ChizenCatManagerApp({super.key});

  @override
  State<ChizenCatManagerApp> createState() => _ChizenCatManagerAppState();
}

class _ChizenCatManagerAppState extends State<ChizenCatManagerApp> {
  late final CatController _controller;

  @override
  void initState() {
    super.initState();
    _controller = CatController();
    Diag.log('app: initState');
    _controller.start();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CatScope(
      controller: _controller,
      child: MaterialApp(
        title: 'CHIZEN Cat Manager',
        debugShowCheckedModeBanner: false,
        theme: buildAdminTheme(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        scrollBehavior: const _CatScrollBehavior(),
        home: const _RootGate(),
      ),
    );
  }
}

class _CatScrollBehavior extends MaterialScrollBehavior {
  const _CatScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        ...super.dragDevices,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
      };
}

class _RootGate extends StatelessWidget {
  const _RootGate();

  @override
  Widget build(BuildContext context) {
    final c = CatScope.of(context);

    if (c.me != null && c.status == CatStatus.ready) {
      return const CatShell();
    }

    if (c.status == CatStatus.noCategory) {
      return MessageScreen(
        icon: '🏷️',
        title: 'لم يتم تعيين قسم لحسابك',
        message:
            'حسابك مسجّل كمدير قسم، لكن لم يُعيَّن له قسم بعد.\nتواصل مع المدير العام لتعيين القسم (assignedCategory) ثم أعد المحاولة.',
        actionLabel: '🔄 إعادة المحاولة',
        onAction: c.retry,
        secondaryLabel: 'تسجيل الخروج',
        onSecondary: c.signOut,
      );
    }

    if (c.status == CatStatus.failure) {
      return MessageScreen(
        icon: c.me == null ? '⚠️' : '📡',
        title: 'تعذر تحميل البيانات',
        message: c.dataError ?? 'حدث خطأ غير متوقع',
        actionLabel: '🔄 إعادة المحاولة',
        onAction: c.retry,
        secondaryLabel: 'تسجيل الخروج',
        onSecondary: c.signOut,
      );
    }

    if (c.status == CatStatus.signedOut && c.me == null) {
      return const LoginScreen();
    }

    if (c.status == CatStatus.loading && c.me != null) {
      return const BootScreen(message: 'جاري تحميل بيانات القسم...');
    }

    return const BootScreen(message: 'جاري تهيئة تطبيق مدير القسم...');
  }
}
