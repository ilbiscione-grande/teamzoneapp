import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:teamzone_app/src/core/observability/app_errors.dart';
import 'package:teamzone_app/src/features/economy/travel_services.dart';
import 'package:url_launcher/url_launcher.dart';

const _receiptTypes = {
  'pdf': 'application/pdf',
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'png': 'image/png',
  'webp': 'image/webp',
};
const _maxReceipt = 10 * 1024 * 1024;

/// A receipt picked on the device, not yet uploaded.
typedef PickedReceipt = ({String name, String mimeType, Uint8List bytes});

/// Opens the receipt through a short-lived link.
Future<void> openTravelReceipt(
  BuildContext context,
  TravelReceipt receipt,
  bool swedish,
) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    final link = await TravelFeature.services.receiptLink(receipt);
    await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
  } catch (error) {
    AppErrors.caught('travel.open_receipt', error);
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          swedish
              ? 'Kvittot kunde inte öppnas.'
              : 'The receipt could not be opened.',
        ),
      ),
    );
  }
}

/// Adds or changes one of the user's own expenses and its receipt. Returns
/// true when saved or deleted.
class TravelExpenseDialog extends StatefulWidget {
  const TravelExpenseDialog({
    super.key,
    required this.clubId,
    required this.swedish,
    this.expense,
  });
  final String clubId;
  final bool swedish;

  /// The expense to change; null for a new one.
  final TravelExpense? expense;

  /// Picks a receipt; replaced in tests.
  @visibleForTesting
  static Future<PickedReceipt?> Function(bool camera)? pickOverride;

  static Future<bool> open(
    BuildContext context, {
    required String clubId,
    required bool swedish,
    TravelExpense? expense,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (_) => TravelExpenseDialog(
          clubId: clubId,
          swedish: swedish,
          expense: expense,
        ),
      ) ??
      false;

  @override
  State<TravelExpenseDialog> createState() => _TravelExpenseDialogState();
}

class _TravelExpenseDialogState extends State<TravelExpenseDialog> {
  late final String _id = widget.expense?.id ?? newTravelId();
  late DateTime _day = widget.expense?.spentOn ?? DateTime.now();
  late String _kind = widget.expense?.kind ?? 'parking';
  late final _description = TextEditingController(
    text: widget.expense?.description ?? '',
  );
  late final _amount = TextEditingController(
    text: widget.expense == null ? '' : _amountText(widget.expense!.amount),
  );

  /// "45,50", "180" for the field.
  static String _amountText(double amount) => amount == amount.roundToDouble()
      ? amount.toStringAsFixed(0)
      : amount.toStringAsFixed(2).replaceAll('.', ',');
  PickedReceipt? _picked;

  /// Chosen with the pick, so an upload sent again is the same receipt.
  String? _receiptId;
  bool _busy = false;
  String? _error;

  /// The revision once this dialog saved the expense, so a retry updates it.
  int? _savedRevision;

  bool get _locked => widget.expense?.claimId != null;

  @override
  void dispose() {
    _description.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: now.subtract(const Duration(days: 400)),
      lastDate: now.add(const Duration(days: 1)),
    );
    if (picked != null) setState(() => _day = picked);
  }

  Future<PickedReceipt?> _pickFromDevice(bool camera) async {
    if (camera) {
      final photo = await ImagePicker().pickImage(
        source: ImageSource.camera,
        maxWidth: 2000,
        maxHeight: 2000,
        imageQuality: 80,
      );
      if (photo == null) return null;
      final name = photo.name.toLowerCase();
      return (
        name: photo.name,
        mimeType: name.endsWith('.png') ? 'image/png' : 'image/jpeg',
        bytes: await photo.readAsBytes(),
      );
    }
    final pick = await FilePicker.platform.pickFiles(
      withData: true,
      type: FileType.custom,
      allowedExtensions: _receiptTypes.keys.toList(),
    );
    final file = pick?.files.singleOrNull;
    final bytes = file?.bytes;
    final mime = _receiptTypes[file?.extension?.toLowerCase()];
    if (file == null || bytes == null) return null;
    if (mime == null) throw const TravelException('invalid_file');
    return (name: file.name, mimeType: mime, bytes: bytes);
  }

  Future<void> _pick(bool camera) async {
    PickedReceipt? picked;
    try {
      picked = await (TravelExpenseDialog.pickOverride ?? _pickFromDevice)(
        camera,
      );
    } on TravelException catch (error) {
      setState(() => _error = error.message(widget.swedish));
      return;
    } catch (error) {
      AppErrors.caught('travel.pick_receipt', error);
      setState(
        () => _error = widget.swedish
            ? 'Kvittot kunde inte hämtas.'
            : 'The receipt could not be read.',
      );
      return;
    }
    if (picked == null || !mounted) return;
    if (picked.bytes.isEmpty || picked.bytes.length > _maxReceipt) {
      setState(
        () => _error = const TravelException(
          'invalid_file',
        ).message(widget.swedish),
      );
      return;
    }
    setState(() {
      _picked = picked;
      _receiptId = newTravelId();
      _error = null;
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      if (mounted) Navigator.pop(context, true);
    } on TravelException catch (error) {
      if (mounted) setState(() => _error = error.message(widget.swedish));
    } catch (error) {
      AppErrors.caught('travel.save_expense', error);
      if (mounted) {
        setState(
          () => _error = widget.swedish
              ? 'Det gick inte att spara. Försök igen.'
              : 'Could not save. Try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    final amount = parseTravelKronor(_amount.text);
    if (amount == null || amount <= 0 || amount > 50000) {
      setState(
        () => _error = const TravelException(
          'invalid_amount',
        ).message(widget.swedish),
      );
      return;
    }
    final description = _description.text.trim();
    await _run(() async {
      _savedRevision = await TravelFeature.services.saveExpense(
        widget.clubId,
        TravelExpenseDraft(
          id: _id,
          spentOn: _day,
          kind: _kind,
          description: description.isEmpty
              ? travelExpenseKind(_kind, widget.swedish)
              : description,
          amount: amount,
        ),
        _savedRevision ?? widget.expense?.revision,
      );
      final picked = _picked;
      if (picked != null) {
        await TravelFeature.services.uploadReceipt(
          _id,
          receiptId: _receiptId!,
          mimeType: picked.mimeType,
          bytes: picked.bytes,
        );
      }
    });
  }

  Future<void> _delete() async {
    final expense = widget.expense!;
    await _run(
      () => TravelFeature.services.deleteExpense(expense.id, expense.revision),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sv = widget.swedish;
    final material = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    final existing = widget.expense?.receipt;
    final mobile =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    return AlertDialog(
      title: Text(
        widget.expense == null
            ? (sv ? 'Nytt utlägg' : 'New expense')
            : (sv ? 'Utlägg' : 'Expense'),
      ),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                key: const Key('expense-day'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event_outlined),
                title: Text(material.formatMediumDate(_day)),
                trailing: const Icon(Icons.edit_calendar_outlined),
                onTap: _locked ? null : _pickDay,
              ),
              DropdownButtonFormField<String>(
                key: const Key('expense-kind'),
                initialValue: _kind,
                decoration: InputDecoration(labelText: sv ? 'Typ' : 'Kind'),
                items: [
                  for (final kind in travelExpenseKinds)
                    DropdownMenuItem(
                      value: kind,
                      child: Row(
                        children: [
                          Icon(travelExpenseIcon(kind), size: 20),
                          const SizedBox(width: 8),
                          Text(travelExpenseKind(kind, sv)),
                        ],
                      ),
                    ),
                ],
                onChanged: _locked
                    ? null
                    : (value) => setState(() => _kind = value ?? _kind),
              ),
              TextField(
                key: const Key('expense-description'),
                controller: _description,
                enabled: !_locked,
                maxLength: 160,
                decoration: InputDecoration(
                  labelText: sv ? 'Vad gällde det?' : 'What was it for?',
                  hintText: sv
                      ? 'T.ex. parkering vid bortamatchen'
                      : 'E.g. parking at the away match',
                ),
              ),
              TextField(
                key: const Key('expense-amount'),
                controller: _amount,
                enabled: !_locked,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                ],
                decoration: InputDecoration(
                  labelText: sv ? 'Belopp' : 'Amount',
                  suffixText: 'kr',
                ),
              ),
              const SizedBox(height: 12),
              Text(
                sv ? 'Kvitto' : 'Receipt',
                style: theme.textTheme.titleSmall,
              ),
              if (_picked != null)
                ListTile(
                  key: const Key('expense-receipt-picked'),
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.check_circle_outline),
                  title: Text(_picked!.name),
                  subtitle: Text(
                    sv
                        ? 'Laddas upp när du sparar.'
                        : 'Uploaded when you save.',
                  ),
                )
              else if (existing != null)
                ListTile(
                  key: const Key('expense-receipt-existing'),
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    existing.mimeType == 'application/pdf'
                        ? Icons.picture_as_pdf_outlined
                        : Icons.image_outlined,
                  ),
                  title: Text(sv ? 'Kvitto bifogat' : 'Receipt attached'),
                  trailing: TextButton(
                    onPressed: () => openTravelReceipt(context, existing, sv),
                    child: Text(sv ? 'Visa' : 'Show'),
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    sv
                        ? 'Inget kvitto ännu. Utlägget skickas till klubben med kvittot.'
                        : 'No receipt yet. The expense is sent to the club with its receipt.',
                    style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ),
              if (!_locked)
                Wrap(
                  spacing: 8,
                  children: [
                    if (mobile || TravelExpenseDialog.pickOverride != null)
                      OutlinedButton.icon(
                        key: const Key('expense-receipt-camera'),
                        onPressed: _busy ? null : () => _pick(true),
                        icon: const Icon(Icons.photo_camera_outlined),
                        label: Text(sv ? 'Fota kvittot' : 'Take a photo'),
                      ),
                    OutlinedButton.icon(
                      key: const Key('expense-receipt-file'),
                      onPressed: _busy ? null : () => _pick(false),
                      icon: const Icon(Icons.attach_file),
                      label: Text(
                        sv ? 'Välj bild eller PDF' : 'Pick image or PDF',
                      ),
                    ),
                  ],
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _error!,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        if (widget.expense != null && !_locked)
          TextButton(
            key: const Key('expense-delete'),
            onPressed: _busy ? null : _delete,
            child: Text(sv ? 'Ta bort' : 'Delete'),
          ),
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: Text(sv ? 'Avbryt' : 'Cancel'),
        ),
        if (!_locked)
          FilledButton(
            key: const Key('expense-save'),
            onPressed: _busy ? null : _save,
            child: Text(sv ? 'Spara' : 'Save'),
          ),
      ],
    );
  }
}
