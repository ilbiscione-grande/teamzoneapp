part of 'workspace_controller.dart';

/// The half-time picture and the picture after the match (Live Analysis
/// 2.0, step 4a): built from the registrations, the three messages saved
/// as a `summary` by those who may plan the match.
extension LiveSummaries on LiveWorkspaceController {
  MatchPicture picture(PictureScope scope) =>
      MatchPicture.of(content, analysis, scope);

  /// The messages as saved, else as suggested.
  Map<String, String> messages(PictureScope scope, {required bool swedish}) {
    final saved = savedPicture(analysis, scope);
    if (saved != null) {
      return {
        for (final key in PictureMessage.all) key: '${saved.detail[key] ?? ''}',
      };
    }
    return picture(scope).suggest(content, solutions, swedish: swedish);
  }

  bool isSaved(PictureScope scope) => savedPicture(analysis, scope) != null;

  Future<void> savePicture(
    PictureScope scope,
    Map<String, String> messages,
  ) async {
    if (!canDecide) return;
    await _record(pictureItem(records, scope, messages, time: _clock()));
  }
}
