part of 'welcome_bloc.dart';

class WelcomeEvent extends Equatable {
  @override
  List<Object?> get props => [];
}

class WelcomeFetchStatusEvent extends WelcomeEvent {}

class WelcomeStartEvent extends WelcomeEvent {}

class WelcomeBackEvent extends WelcomeEvent {}

class WelcomeCatalogSelectEvent extends WelcomeEvent {
  final CatalogEdition edition;
  WelcomeCatalogSelectEvent(this.edition);

  @override
  List<Object?> get props => [edition];
}

class WelcomeCourseSelectEvent extends WelcomeEvent {
  final Set<int> course;

  WelcomeCourseSelectEvent({
    required this.course,
  });

  @override
  List<Object?> get props => [course];
}
