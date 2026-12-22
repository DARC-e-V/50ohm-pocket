part of 'welcome_bloc.dart';

enum WelcomeStatus {
  initial,
  catalogSelection,
  courseSelection,
  courseSelected,
}

class WelcomeState extends Equatable {
  const WelcomeState({
    this.status = WelcomeStatus.initial,
    this.selectedEdition,
    this.saving = false,
    this.error,
  });

  final WelcomeStatus status;
  final CatalogEdition? selectedEdition;
  final bool saving;
  final String? error;

  @override
  List<Object?> get props => [
        status,
        selectedEdition,
        saving,
        error,
      ];

  WelcomeState copyWith({
    WelcomeStatus? status,
    CatalogEdition? selectedEdition,
    bool? saving,
    String? error,
    bool clearError = false,
  }) {
    return WelcomeState(
      status: status ?? this.status,
      selectedEdition: selectedEdition ?? this.selectedEdition,
      saving: saving ?? this.saving,
      error: clearError ? null : error ?? this.error,
    );
  }
}
