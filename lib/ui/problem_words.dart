import '../domain/updates.dart';

String updateProblemWords(UpdateProblem problem) => switch (problem) {
  UpdateProblem.offline => 'There is no connection right now. Try again later.',
  UpdateProblem.tooOften => 'GitHub was asked too often. Try again in an hour.',
  UpdateProblem.unexpected => 'GitHub gave no useful answer. Try again later.',
  UpdateProblem.wrongFile =>
    'The file was damaged or not from PlantCare, so it was deleted. '
        'Try again.',
  UpdateProblem.noRoom => 'There is not enough room on this phone.',
  UpdateProblem.blocked =>
    'Android did not allow it. In the settings of the phone, let PlantCare '
        'install unknown apps.',
  UpdateProblem.conflict || UpdateProblem.incompatible =>
    'This version does not fit this phone. Get it from the page on GitHub.',
  UpdateProblem.stillInstalling => 'Android is still busy with the last try.',
};
