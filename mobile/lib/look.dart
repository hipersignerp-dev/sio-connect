import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'theme.dart';

/// Appearance chosen in Settings: light (default) / dark / follow the phone, and text size.
class Look {
  static final changes = ValueNotifier<int>(0);
  static String get mode => Api.prefs.getString('theme_mode') ?? 'light';
  static double get textScale => Api.prefs.getDouble('text_scale') ?? 1.0;

  static void apply() {
    final phoneDark = WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark;
    SioColors.dark = mode == 'dark' || (mode == 'system' && phoneDark);
  }

  static Future<void> set({String? theme, double? scale}) async {
    if (theme != null) await Api.prefs.setString('theme_mode', theme);
    if (scale != null) await Api.prefs.setDouble('text_scale', scale);
    apply();
    changes.value++;
    // The navigator keeps its screens across the theme switch, so redraw every one of them in the new colours.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      void redraw(Element e) {
        e.markNeedsBuild();
        e.visitChildren(redraw);
      }
      WidgetsBinding.instance.rootElement?.visitChildren(redraw);
    });
  }
}
