import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:fuenfzigohm/repository/setting_repository.dart';
import 'package:fuenfzigohm/catalog/catalog_edition.dart';

part 'welcome_event.dart';
part 'welcome_state.dart';

class WelcomeBloc extends Bloc<WelcomeEvent, WelcomeState> {
  WelcomeBloc({
    required this.settingRepository,
  }) : super(const WelcomeState()) {
    on<WelcomeFetchStatusEvent>(_mapWelcomeFetchStatusEventToState);
    on<WelcomeStartEvent>(_mapWelcomeStartEventToState);
    on<WelcomeBackEvent>(_mapWelcomeBackEventToState);
    on<WelcomeCourseSelectEvent>(_mapWelcomeCourseSelectEventToState);
    on<WelcomeCatalogSelectEvent>(_selectCatalog);
  }

  final SettingRepository settingRepository;

  void _mapWelcomeFetchStatusEventToState(
    WelcomeFetchStatusEvent event,
    Emitter emit,
  ) async {
    final hasSelectedCourse = settingRepository.courseClass.isNotEmpty;
    emit(this.state.copyWith(
          status: settingRepository.showWelcomeScreen
              ? WelcomeStatus.courseSelected
              : hasSelectedCourse
                  ? WelcomeStatus.courseSelection
                  : WelcomeStatus.initial,
        ));
  }

  void _mapWelcomeStartEventToState(
    WelcomeStartEvent event,
    Emitter emit,
  ) async {
    emit(this.state.copyWith(
          status: WelcomeStatus.catalogSelection,
        ));
  }

  void _mapWelcomeBackEventToState(
    WelcomeBackEvent event,
    Emitter emit,
  ) async {
    if (state.saving) return;
    emit(state.copyWith(
      status: state.status == WelcomeStatus.courseSelection
          ? WelcomeStatus.catalogSelection
          : WelcomeStatus.initial,
      clearError: true,
    ));
  }

  Future<void> _selectCatalog(
      WelcomeCatalogSelectEvent event, Emitter<WelcomeState> emit) async {
    if (state.saving) return;
    emit(state.copyWith(saving: true, clearError: true));
    try {
      await settingRepository.setCatalogEdition(event.edition);
      emit(state.copyWith(
          status: WelcomeStatus.courseSelection,
          selectedEdition: event.edition,
          saving: false));
    } catch (error) {
      emit(state.copyWith(
          saving: false,
          error: 'Der Fragenkatalog konnte nicht geladen werden. '
              'Bitte versuche es erneut.'));
    }
  }

  void _mapWelcomeCourseSelectEventToState(
    WelcomeCourseSelectEvent event,
    Emitter emit,
  ) async {
    await settingRepository.setCourseClass(event.course);
    await settingRepository.setShowWelcomeScreen(true);
    emit(state.copyWith(
      status: WelcomeStatus.courseSelected,
    ));
  }
}
