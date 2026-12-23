import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

const purple = Color(0xff6a5ae0),
    violet = Color(0xff8b6dff),
    lilac = Color(0xffe9dfff),
    ink = Color(0xff171339);
const gradient = LinearGradient(
  colors: [Color(0xff7950d5), purple, Color(0xff4b27ce)],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);
late SharedPreferences prefs;
final appearance = ValueNotifier(0);
bool get ar => prefs.getBool('ar') ?? false;
bool get dark => prefs.getBool('dark') ?? false;
String t(String en, String arabic) => ar ? arabic : en;
Future<void> change(String key, bool value) async {
  await prefs.setBool(key, value);
  appearance.value++;
}

SystemUiOverlayStyle systemBars(bool night) => SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarBrightness: night ? Brightness.dark : Brightness.light,
  statusBarIconBrightness: night ? Brightness.light : Brightness.dark,
  systemNavigationBarColor: night
      ? const Color(0xff100e20)
      : const Color(0xfff7f3ff),
  systemNavigationBarIconBrightness: night ? Brightness.light : Brightness.dark,
  systemNavigationBarContrastEnforced: false,
);
Widget themedBars(BuildContext context, Widget? child) =>
    AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemBars(Theme.of(context).brightness == Brightness.dark),
      child: ColoredBox(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: child!,
      ),
    );

ThemeData theme(bool night) {
  final surface = night ? const Color(0xff242039) : Colors.white;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: purple,
        brightness: night ? Brightness.dark : Brightness.light,
      ).copyWith(
        surface: surface,
        onSurface: night ? Colors.white : ink,
        primary: night ? const Color(0xffc6afff) : purple,
      );
  return ThemeData(
    fontFamily: 'Poppins',
    colorScheme: scheme,
    scaffoldBackgroundColor: night
        ? const Color(0xff100e20)
        : const Color(0xfff7f3ff),
    appBarTheme: AppBarTheme(
      systemOverlayStyle: systemBars(night),
      centerTitle: true,
      backgroundColor: Colors.transparent,
      scrolledUnderElevation: 0,
      titleSpacing: 8,
    ),
    dividerColor: scheme.outlineVariant,
    listTileTheme: ListTileThemeData(
      iconColor: scheme.primary,
      titleTextStyle: TextStyle(
        fontFamily: 'Poppins',
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: scheme.onSurface,
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    inputDecorationTheme: InputDecorationTheme(
      prefixIconColor: scheme.primary,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(width: 1.7, color: scheme.primary),
      ),
      filled: true,
      fillColor: surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: surface,
      height: 78,
      labelTextStyle: WidgetStatePropertyAll(
        TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          fontFamily: 'Poppins',
          color: scheme.onSurface,
        ),
      ),
      indicatorColor: scheme.primaryContainer,
    ),
  );
}

Widget title(String s, [double size = 19]) => Text(
  s,
  style: TextStyle(fontWeight: FontWeight.bold, fontSize: size),
);
Widget panel(Widget child, {bool hero = false}) => Builder(
  builder: (c) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: hero ? null : Theme.of(c).colorScheme.surface,
      gradient: hero ? gradient : null,
      borderRadius: BorderRadius.circular(22),
      boxShadow: const [
        BoxShadow(
          color: Color(0x0d533197),
          blurRadius: 18,
          offset: Offset(0, 6),
        ),
      ],
    ),
    child: hero
        ? DefaultTextStyle.merge(
            style: const TextStyle(color: Colors.white),
            child: child,
          )
        : Material(type: MaterialType.transparency, child: child),
  ),
);
Widget action(String label, VoidCallback? run) => DecoratedBox(
  decoration: BoxDecoration(
    gradient: gradient,
    borderRadius: BorderRadius.circular(30),
  ),
  child: TextButton(
    key: ValueKey('action-$label'),
    style: TextButton.styleFrom(
      foregroundColor: Colors.white,
      minimumSize: const Size(0, 52),
    ),
    onPressed: run,
    child: run == null
        ? const SizedBox.square(
            dimension: 22,
            child: CircularProgressIndicator(color: Colors.white),
          )
        : title(label, 16),
  ),
);
Widget content(List<Widget> items) => Align(
  alignment: Alignment.topCenter,
  child: ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 680),
    child: ListView.separated(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
      itemCount: items.length,
      itemBuilder: (_, i) => items[i],
      separatorBuilder: (_, _) => const SizedBox(height: 16),
    ),
  ),
);
void tell(BuildContext c, String message) {
  ScaffoldMessenger.of(c)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(message)));
}
