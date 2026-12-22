import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fuenfzigohm/ui/welcome/bloc/welcome_bloc.dart';

import 'package:fuenfzigohm/ui/welcome/pages/welcome_layout.dart';

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final bloc = context.watch<WelcomeBloc>();
    return PopScope(
      canPop: !bloc.state.saving &&
          (bloc.state.status == WelcomeStatus.initial ||
              bloc.settingRepository.courseClass.isNotEmpty),
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) bloc.add(WelcomeBackEvent());
      },
      child: const Scaffold(body: WelcomeLayout()),
    );
  }
}
