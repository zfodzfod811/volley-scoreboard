import 'package:material_ui/material_ui.dart';

import 'logic/match_controller.dart';
import 'ui/screens/scoreboard_screen.dart';
import 'ui/theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const VolleyScoreboardApp());
}

class VolleyScoreboardApp extends StatefulWidget {
  const VolleyScoreboardApp({super.key, this.controller});

  final MatchController? controller;

  @override
  State<VolleyScoreboardApp> createState() => _VolleyScoreboardAppState();
}

class _VolleyScoreboardAppState extends State<VolleyScoreboardApp> {
  late final MatchController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? MatchController();
    _controller.initialize();
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final isDark = _controller.state.settings.darkMode;
        final textDirection = _controller.language.textDirection;
        return MaterialApp(
          title: 'Volley Score',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
          builder: (context, child) {
            return Directionality(
              textDirection: textDirection,
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: ScoreboardScreen(controller: _controller),
        );
      },
    );
  }
}
