import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/observability/app_errors.dart';
import 'package:teamzone_app/src/features/contracts/contract_services.dart';
import 'package:url_launcher/url_launcher.dart';

String contractFileKindLabel(String kind, bool sv) => switch (kind) {
  'generated' => sv ? 'Avtal att signera' : 'Contract to sign',
  'signed' => sv ? 'Signerat avtal' : 'Signed contract',
  _ => sv ? 'Bilaga' : 'Attachment',
};

/// Opens a contract file through a short-lived link.
Future<void> openContractFile(BuildContext context, ContractFile file) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    final link = await ContractsFeature.services.fileLink(file);
    await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
  } catch (error) {
    AppErrors.caught('contract.open_file', error);
    messenger?.showSnackBar(
      const SnackBar(content: Text('Filen kunde inte öppnas.')),
    );
  }
}

/// A contract's files with buttons to add more.
class ContractFilesSection extends StatelessWidget {
  const ContractFilesSection({
    super.key,
    required this.files,
    required this.swedish,
    this.canEdit = false,
    this.onDelete,
    this.actions = const [],
  });
  final List<ContractFile> files;
  final bool swedish, canEdit;
  final Future<void> Function(ContractFile file)? onDelete;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final sv = swedish;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          sv ? 'Dokument' : 'Documents',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        if (actions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Wrap(spacing: 8, runSpacing: 8, children: actions),
          ),
        if (files.isEmpty)
          Text(sv ? 'Inga dokument ännu.' : 'No documents yet.'),
        for (final file in files)
          ListTile(
            key: Key('contract-file-${file.id}'),
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              file.mimeType == 'application/pdf'
                  ? Icons.picture_as_pdf_outlined
                  : Icons.image_outlined,
            ),
            title: Text(file.name),
            subtitle: Text(contractFileKindLabel(file.kind, sv)),
            onTap: () => openContractFile(context, file),
            trailing: canEdit && onDelete != null
                ? IconButton(
                    tooltip: sv ? 'Ta bort' : 'Delete',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      final sure = await showDialog<bool>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: Text(
                            sv
                                ? 'Ta bort ${file.name}?'
                                : 'Delete ${file.name}?',
                          ),
                          content: Text(
                            sv
                                ? 'Filen tas bort för gott.'
                                : 'The file is deleted for good.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context, false),
                              child: Text(sv ? 'Avbryt' : 'Cancel'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(context, true),
                              child: Text(sv ? 'Ta bort' : 'Delete'),
                            ),
                          ],
                        ),
                      );
                      if (sure == true) await onDelete!(file);
                    },
                  )
                : const Icon(Icons.open_in_new),
          ),
      ],
    );
  }
}
