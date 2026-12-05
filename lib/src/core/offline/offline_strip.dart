import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/app_strings.dart';
import 'package:teamzone_app/src/core/offline/offline_reads.dart';

/// A strip at the top of the app while what is shown comes from this
/// device (the server could not be reached), so nobody takes it for the
/// latest. The app below keeps its place when the strip comes and goes.
class OfflineStrip extends StatelessWidget {
  const OfflineStrip({super.key, required this.child});
  final Widget? child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: OfflineReads.showingKept,
    builder: (context, kept, _) {
      final media = MediaQuery.of(context);
      final scheme = Theme.of(context).colorScheme;
      final strings = AppStrings.of(context);
      return Column(
        children: [
          if (kept)
            Material(
              key: const Key('offline-strip'),
              color: scheme.tertiaryContainer,
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, media.padding.top + 6, 16, 6),
                child: Row(
                  children: [
                    Icon(
                      Icons.cloud_off,
                      size: 18,
                      color: scheme.onTertiaryContainer,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        strings.isSwedish
                            ? 'Offline – visar det som senast hämtades.'
                            : 'Offline – showing what was last fetched.',
                        style: TextStyle(color: scheme.onTertiaryContainer),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            const SizedBox.shrink(),
          Expanded(
            child: MediaQuery(
              data: kept ? media.removePadding(removeTop: true) : media,
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        ],
      );
    },
  );
}
