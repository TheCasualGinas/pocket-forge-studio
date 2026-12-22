import 'package:flutter/material.dart';
import 'package:pocket_forge/l10n/app_strings.dart';
import 'package:pocket_forge/services/font_service.dart';
import 'package:pocket_forge/services/project_storage.dart';
import 'package:pocket_forge/state/editor_controller.dart';
import 'package:pocket_forge/ui/screens/project_hub_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PocketForgeApp());
}

class PocketForgeApp extends StatefulWidget {
  final ProjectStorage? storageOverride;
  final AppLang initialLang;
  final bool autoCheckUpdate;

  const PocketForgeApp({
    super.key,
    this.storageOverride,
    this.initialLang = AppLang.vi,
    this.autoCheckUpdate = true,
  });

  @override
  State<PocketForgeApp> createState() => _PocketForgeAppState();
}

class _PocketForgeAppState extends State<PocketForgeApp> {
  late final AppStrings _strings;
  late final EditorController _controller;

  @override
  void initState() {
    super.initState();
    _strings = AppStrings(initialLang: widget.initialLang);
    _controller = EditorController(
      storage: widget.storageOverride ?? ProjectStorage(),
    );
    _controller.initialize();
  }

  @override
  void dispose() {
    _controller.dispose();
    _strings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final baseTheme = ThemeData.dark(useMaterial3: true);
    return MaterialApp(
      title: 'PocketForge Studio',
      debugShowCheckedModeBanner: false,
      theme: baseTheme.copyWith(
        scaffoldBackgroundColor: const Color(0xFF0E101A),
        textTheme: baseTheme.textTheme.apply(
          fontFamily: 'PocketForgeSans',
          fontFamilyFallback: FontService.universalFallbacks,
        ),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF2CE8F5),
          onPrimary: Color(0xFF0E101A),
          secondary: Color(0xFFFEE761),
          surface: Color(0xFF171B2E),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF111526),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xFF343D5E)),
          ),
          isDense: true,
        ),
        chipTheme: baseTheme.chipTheme.copyWith(
          backgroundColor: const Color(0xFF20263F),
          selectedColor: const Color(0xFF0077B6),
        ),
      ),
      home: ProjectHubScreen(
        controller: _controller,
        strings: _strings,
        autoCheckUpdateOnStart: widget.autoCheckUpdate,
      ),
    );
  }
}
