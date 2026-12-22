import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:fuenfzigohm/catalog/catalog_edition.dart';
import 'package:fuenfzigohm/repository/setting_repository.dart';
import 'package:fuenfzigohm/widgets/catalog_selection.dart';

class CatalogSettingsPage extends StatefulWidget {
  const CatalogSettingsPage({super.key});

  @override
  State<CatalogSettingsPage> createState() => _CatalogSettingsPageState();
}

class _CatalogSettingsPageState extends State<CatalogSettingsPage> {
  bool _saving = false;
  String? _error;

  Future<void> _select(CatalogEdition edition) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await context.read<SettingRepository>().setCatalogEdition(edition);
      if (!mounted) return;
      // Discard views loaded from the previous edition, not the learning data.
      Navigator.of(context).pushNamedAndRemoveUntil('/learn', (route) => false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Der Fragenkatalog konnte nicht geladen werden. '
            'Bitte versuche es erneut.';
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(title: const Text('Fragenkatalog')),
        body: SafeArea(
            child: CatalogSelection(
          initialEdition: context.read<SettingRepository>().catalogEdition,
          saving: _saving,
          error: _error,
          onSelected: _select,
          onBack: () => Navigator.of(context).pop(),
        )),
      ));
}
