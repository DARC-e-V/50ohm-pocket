import 'package:fuenfzigohm/custom_libs/database.dart';
import 'package:fuenfzigohm/learning_state/reset_learning_state.dart';
import 'package:fuenfzigohm/learning/learning_mode.dart';
import 'package:fuenfzigohm/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fuenfzigohm/repository/setting_repository.dart';
import 'package:settings_ui/settings_ui.dart';
import 'package:fuenfzigohm/catalog/catalog_scope.dart';
import 'package:fuenfzigohm/screens/catalog_settings.dart';

class Settingspage extends StatefulWidget {
  @override
  _settingsstate createState() => _settingsstate();
}

class _settingsstate extends State<Settingspage> {
  bool _savingPdfMode = false;

  Future<void> _setPdfMode(bool enabled) async {
    setState(() => _savingPdfMode = true);
    try {
      await context.read<SettingRepository>().setScreenReaderPdf(enabled);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Die PDF-Einstellung konnte nicht gespeichert werden.'),
        ));
    } finally {
      if (mounted) setState(() => _savingPdfMode = false);
    }
  }

  final List<MapEntry<String, double>> _fontScaleOptions = const [
    MapEntry("Sehr klein", 0.8),
    MapEntry("Klein", 0.9),
    MapEntry("Standard", 1.0),
    MapEntry("Groß", 1.15),
    MapEntry("Sehr groß", 1.3),
  ];

  @override
  void initState() {
    super.initState();
  }

  String _fontScaleLabel(double fontScale) {
    for (final option in _fontScaleOptions) {
      if (option.value == fontScale) {
        return option.key;
      }
    }

    return "Standard";
  }

  String _themeModeLabel(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return "Hell";
      case ThemeMode.dark:
        return "Dunkel";
      case ThemeMode.system:
        return "Systemeinstellung";
    }
  }

  Future<void> _showFontSizeDialog(
    BuildContext context,
    AppSettingsScope appSettings,
  ) async {
    double selectedFontScale = appSettings.fontScale;

    final newFontScale = await showDialog<double>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text("Schriftgröße"),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: _fontScaleOptions.map((option) {
                  return RadioListTile<double>(
                    title: Text(option.key),
                    value: option.value,
                    groupValue: selectedFontScale,
                    onChanged: (value) {
                      if (value == null) {
                        return;
                      }

                      setDialogState(() {
                        selectedFontScale = value;
                      });
                    },
                  );
                }).toList(),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text("Abbrechen"),
                ),
                FilledButton(
                  onPressed: () =>
                      Navigator.of(dialogContext).pop(selectedFontScale),
                  child: const Text("Speichern"),
                ),
              ],
            );
          },
        );
      },
    );

    if (newFontScale != null) {
      appSettings.onFontScaleChanged(newFontScale);
    }
  }

  Future<void> _showThemeModeDialog(
    BuildContext context,
    AppSettingsScope appSettings,
  ) async {
    ThemeMode selectedThemeMode = appSettings.themeMode;

    final newThemeMode = await showDialog<ThemeMode>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text("Design"),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RadioListTile<ThemeMode>(
                    title: const Text("Hell"),
                    value: ThemeMode.light,
                    groupValue: selectedThemeMode,
                    onChanged: (value) {
                      if (value == null) {
                        return;
                      }

                      setDialogState(() {
                        selectedThemeMode = value;
                      });
                    },
                  ),
                  RadioListTile<ThemeMode>(
                    title: const Text("Dunkel"),
                    value: ThemeMode.dark,
                    groupValue: selectedThemeMode,
                    onChanged: (value) {
                      if (value == null) {
                        return;
                      }

                      setDialogState(() {
                        selectedThemeMode = value;
                      });
                    },
                  ),
                  RadioListTile<ThemeMode>(
                    title: const Text("Systemeinstellung"),
                    value: ThemeMode.system,
                    groupValue: selectedThemeMode,
                    onChanged: (value) {
                      if (value == null) {
                        return;
                      }

                      setDialogState(() {
                        selectedThemeMode = value;
                      });
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text("Abbrechen"),
                ),
                FilledButton(
                  onPressed: () =>
                      Navigator.of(dialogContext).pop(selectedThemeMode),
                  child: const Text("Speichern"),
                ),
              ],
            );
          },
        );
      },
    );

    if (newThemeMode != null) {
      appSettings.onThemeModeChanged(newThemeMode);
    }
  }

  Future<void> _confirmLearningStateReset(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text("Lernstand wirklich zurücksetzen?"),
        content: const Text(
          "Alle beantworteten Fragen und der gesamte Lernfortschritt werden "
          "dauerhaft gelöscht. Deine Kursauswahl und die übrigen "
          "Einstellungen bleiben erhalten.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text("Abbrechen"),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text("Lernstand löschen"),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    await resetLearningState(
      repository: DatabaseWidget.of(context).learningStateRepository,
      legacyProgressBox: DatabaseWidget.of(context).prog_database,
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Der Lernstand wurde zurückgesetzt.")),
    );
  }

  Future<void> _showLearningModeDialog() async {
    final settings = DatabaseWidget.of(context).settings_database;
    final selectedMode = LearningMode.read(settings);
    final mode = await showDialog<LearningMode>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Lernmodus'),
        children: [
          RadioGroup<LearningMode>(
            groupValue: selectedMode,
            onChanged: (value) => Navigator.of(dialogContext).pop(value),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: LearningMode.values.map((mode) {
                return RadioListTile<LearningMode>(
                  title: Text(mode.label),
                  subtitle: Text(mode.description),
                  value: mode,
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
    if (mode == null || !mounted) return;
    await mode.save(settings);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final learningMode =
        LearningMode.read(DatabaseWidget.of(context).settings_database);
    final appSettings = AppSettingsScope.of(context);
    final pdfMode = context.read<SettingRepository>().screenReaderPdf;
    final isIOS = defaultTargetPlatform == TargetPlatform.iOS;
    final screenReaderName = isIOS ? 'VoiceOver' : 'TalkBack';

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(
          onPressed: () {
            Navigator.of(context).pop();
          },
        ),
        title: Text("Einstellungen"),
      ),
      body: SettingsList(
        sections: [
          SettingsSection(
            margin: EdgeInsetsDirectional.all(8.0),
            title: Text('Einstellungen zu Fragen'),
            tiles: <SettingsTile>[
              SettingsTile.navigation(
                title: const Text('Fragenkatalog'),
                value: Text(CatalogScope.editionOf(context).label),
                description: Text(CatalogScope.editionOf(context).validity),
                onPressed: (context) => Navigator.of(context).push(
                  MaterialPageRoute(
                      builder: (_) => const CatalogSettingsPage()),
                ),
              ),
              SettingsTile.navigation(
                title: Text("Schriftgröße"),
                value: Text(_fontScaleLabel(appSettings.fontScale)),
                description: Text("Passe die Schriftgröße der App an."),
                trailing: Icon(Icons.keyboard_arrow_right),
                onPressed: (BuildContext context) {
                  _showFontSizeDialog(context, appSettings);
                },
              ),
              SettingsTile.navigation(
                title: Text("Design"),
                value: Text(_themeModeLabel(appSettings.themeMode)),
                description: Text(
                    "Wähle zwischen Hell-, Dunkel- oder Systemeinstellung."),
                trailing: Icon(Icons.keyboard_arrow_right),
                onPressed: (BuildContext context) {
                  _showThemeModeDialog(context, appSettings);
                },
              ),
              SettingsTile.navigation(
                title: Text("Zu trainierende Fragen"),
                description: Text(
                  "Wähle hier die Fragen aus die du lernen möchtest. Wenn du bereits eine Prüfung abgelegt hast, kannst du hier einzelne Teile abwählen.",
                ),
                trailing: Icon(Icons.keyboard_arrow_right),
                onPressed: (BuildContext context) {
                  DatabaseWidget.of(
                    context,
                  ).settings_database.delete("welcomePage");
                  Navigator.of(context).pushNamed("/welcome");
                },
              ),
              SettingsTile.navigation(
                title: const Text('Lernmodus'),
                value: Text(learningMode.label),
                description: const Text(
                    'Zum Lernen empfehlen wir die Reihenfolge von 50ohm.de.'),
                trailing: const Icon(Icons.keyboard_arrow_right),
                onPressed: (_) => _showLearningModeDialog(),
              ),
            ],
          ),
          if (!kIsWeb &&
              (isIOS || defaultTargetPlatform == TargetPlatform.android))
            SettingsSection(
              margin: const EdgeInsetsDirectional.all(8.0),
              title: const Text('PDFs'),
              tiles: [
                CustomSettingsTile(
                  child: MergeSemantics(
                    child: SettingsTile.switchTile(
                      key: const ValueKey('screen-reader-pdf'),
                      title: Text('$screenReaderName-PDF-Modus'),
                      description: Text(
                        'Aktivieren, um die Hilfsmittel mit $screenReaderName zu lesen. '
                        'Ausgeschaltet kannst du wie gewohnt durch die PDF-Datei scrollen.',
                      ),
                      initialValue: pdfMode,
                      enabled: !_savingPdfMode,
                      onToggle: _savingPdfMode ? null : _setPdfMode,
                      onPressed:
                          _savingPdfMode ? null : (_) => _setPdfMode(!pdfMode),
                    ),
                  ),
                ),
              ],
            ),
          SettingsSection(
            margin: EdgeInsetsDirectional.all(8.0),
            title: Text(
              'Danger Zone',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            tiles: <SettingsTile>[
              SettingsTile(
                leading: Icon(
                  Icons.delete_forever,
                  color: Theme.of(context).colorScheme.error,
                ),
                title: Text(
                  "Lernstand zurücksetzen",
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
                description: Text(
                  "Löscht alle beantworteten Fragen und den gesamten "
                  "Lernfortschritt.",
                ),
                onPressed: _confirmLearningStateReset,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
