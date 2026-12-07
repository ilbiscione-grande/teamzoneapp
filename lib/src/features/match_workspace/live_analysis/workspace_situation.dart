/// The situation a question is about – Organisation, De har bollen, Vi har
/// bollen, De vinner bollen, De tappar bollen – as a coloured tag with an
/// icon, so the coach sees it at a glance (Live Analysis 2.0, step 1d).
/// The situation comes from the package's area (`situation`); the area's
/// own name is added when several areas share one.
library;

import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/features/match_workspace/live_analysis/content_model.dart';

class _Look {
  const _Look(this.icon, this.color, this.label);
  final IconData icon;
  final Color color;
  final ContentLabel label;
}

const _looks = {
  'shape': _Look(
    Icons.grid_view_rounded,
    Color(0xFF546E7A),
    ContentLabel('Organisation', 'Shape'),
  ),
  'their_ball': _Look(
    Icons.shield_outlined,
    Color(0xFFC62828),
    ContentLabel('De har bollen', 'They have the ball'),
  ),
  'our_ball': _Look(
    Icons.sports_soccer,
    Color(0xFF1565C0),
    ContentLabel('Vi har bollen', 'We have the ball'),
  ),
  'they_win': _Look(
    Icons.bolt,
    Color(0xFFE65100),
    ContentLabel('De vinner bollen', 'They win the ball'),
  ),
  'they_lose': _Look(
    Icons.replay,
    Color(0xFF2E7D32),
    ContentLabel('De tappar bollen', 'They lose the ball'),
  ),
};

/// The tag for [area] (by id) in [content].
class SituationTag extends StatelessWidget {
  const SituationTag({
    super.key,
    required this.content,
    required this.area,
    this.compact = false,
  });

  final AnalysisContent content;
  final String area;

  /// Smaller, for the match picture.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    final found = content.areas.where((item) => item.id == area).firstOrNull;
    if (found == null) return const SizedBox.shrink();
    final look = _looks[found.situation];
    final areaName = found.label.of(swedish: swedish);
    final shared =
        found.situation != null &&
        content.areas
                .where((item) => item.situation == found.situation)
                .length >
            1;
    final color = look?.color ?? theme.colorScheme.onSurfaceVariant;
    final text = [
      if (look != null) look.label.of(swedish: swedish).toUpperCase(),
      if (look == null || shared) areaName,
    ].join(' · ');
    final style =
        (compact ? theme.textTheme.labelSmall : theme.textTheme.labelLarge)
            ?.copyWith(color: color, fontWeight: FontWeight.w700);
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        key: Key('live2-situation-$area'),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 6 : 10,
          vertical: compact ? 2 : 5,
        ),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(compact ? 6 : 8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (look != null) ...[
              Icon(look.icon, size: compact ? 14 : 18, color: color),
              SizedBox(width: compact ? 4 : 6),
            ],
            Flexible(
              child: Text(
                text,
                style: style,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The stage a question belongs to, from the package's blocks:
/// "Grundbilden 0–5 min"; the last block goes on ("från 16 min").
String stageText(
  AnalysisContent content,
  String blockId, {
  required bool swedish,
}) {
  final index = content.blocks.indexWhere((block) => block.id == blockId);
  if (index < 0) return '';
  final block = content.blocks[index];
  final name = block.label.of(swedish: swedish);
  final last = index == content.blocks.length - 1;
  final minutes = last
      ? (swedish
            ? 'från ${block.fromMinute} min'
            : 'from ${block.fromMinute} min')
      : '${block.fromMinute}–${block.toMinute} min';
  return '$name $minutes';
}

/// Over a question: its situation, then its stage.
class QuestionHeading extends StatelessWidget {
  const QuestionHeading({
    super.key,
    required this.content,
    required this.question,
  });

  final AnalysisContent content;
  final ContentQuestion question;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final swedish = AppStrings.of(context).isSwedish;
    final stage = stageText(content, question.block, swedish: swedish);
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SituationTag(content: content, area: question.area),
        if (stage.isNotEmpty)
          Text(
            stage,
            key: const Key('live2-stage'),
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}

/// The name of a phase of play (shape, their_ball, …).
ContentLabel situationLabel(String situation) =>
    _looks[situation]?.label ?? ContentLabel(situation, situation);
