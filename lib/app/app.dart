import 'package:material_ui/material_ui.dart';

import '../config/app_config.dart';
import '../l10n/lang.dart';
import '../ui/screens/home_screen.dart';
import '../ui/theme/app_theme.dart';
import 'app_state.dart';

class TailorApp extends StatelessWidget {
  const TailorApp({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) => AppScope(
    state: state,
    child: Builder(
      builder: (context) {
        final lang = context.lang;
        return MaterialApp(
          title: context.t(AppConfig.appName),
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          themeMode: ThemeMode.light,
          locale: Locale(lang.name),
          supportedLocales: [for (final l in Lang.values) Locale(l.name)],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const HomeScreen(),
        );
      },
    ),
  );
}
