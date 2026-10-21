class QueueMove {
  const QueueMove({required this.from, required this.to});

  final int from;
  final int to;
}

QueueMove? detectSingleQueueMove(
  List<String> previousPaths,
  List<String> updatedPaths,
) {
  if (previousPaths.length != updatedPaths.length) return null;

  var firstMismatch = -1;
  for (var index = 0; index < previousPaths.length; index++) {
    if (previousPaths[index] != updatedPaths[index]) {
      firstMismatch = index;
      break;
    }
  }
  if (firstMismatch == -1) return null;

  final movedDownPath = previousPaths[firstMismatch];
  final movedDownTarget = updatedPaths.indexOf(movedDownPath, firstMismatch);
  if (movedDownTarget != -1 &&
      _matchesMove(
        previousPaths,
        updatedPaths,
        firstMismatch,
        movedDownTarget,
      )) {
    return QueueMove(from: firstMismatch, to: movedDownTarget);
  }

  final movedUpPath = updatedPaths[firstMismatch];
  final movedUpSource = previousPaths.indexOf(movedUpPath, firstMismatch);
  if (movedUpSource != -1 &&
      _matchesMove(
        previousPaths,
        updatedPaths,
        movedUpSource,
        firstMismatch,
      )) {
    return QueueMove(from: movedUpSource, to: firstMismatch);
  }

  return null;
}

bool _matchesMove(
  List<String> previousPaths,
  List<String> updatedPaths,
  int from,
  int to,
) {
  final candidate = List<String>.of(previousPaths);
  final movedPath = candidate.removeAt(from);
  candidate.insert(to, movedPath);
  for (var index = 0; index < candidate.length; index++) {
    if (candidate[index] != updatedPaths[index]) return false;
  }
  return true;
}
