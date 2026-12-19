part of '../main.dart';

/// Opens a dialog to receive a full or partial payment for a pending credit
/// via Cash or Online. Atomically records the sale in `purchases` and updates
/// the credit's `paidAmount`, `dueAmount`, `status`, and `payments` history.
Future<void> showReceiveCreditDialog(
  BuildContext context,
  QueryDocumentSnapshot<Map<String, dynamic>> creditDoc,
) {
  return showDialog<void>(
    context: context,
    builder: (_) => _ReceiveCreditDialog(creditDoc: creditDoc),
  );
}

class _ReceiveCreditDialog extends StatefulWidget {
  const _ReceiveCreditDialog({required this.creditDoc});

  final QueryDocumentSnapshot<Map<String, dynamic>> creditDoc;

  @override
  State<_ReceiveCreditDialog> createState() => _ReceiveCreditDialogState();
}

class _ReceiveCreditDialogState extends State<_ReceiveCreditDialog> {
  late final num _due = toNum(widget.creditDoc.data()['dueAmount']);
  late final num _paidSoFar = toNum(widget.creditDoc.data()['paidAmount']);
  late final num _billTotal = toNum(widget.creditDoc.data()['unitPrice']) > 0
      ? toNum(widget.creditDoc.data()['unitPrice'])
      : _due + _paidSoFar;

  late final TextEditingController _amountCtrl = TextEditingController(
    text: _due.toStringAsFixed(_due % 1 == 0 ? 0 : 2),
  );
  String _mode = 'Cash';
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  num get _enteredAmount => num.tryParse(_amountCtrl.text.trim()) ?? 0;

  num get _remainingAfter {
    final rem = _due - _enteredAmount;
    return rem < 0 ? 0 : rem;
  }

  Future<void> _submit() async {
    final amount = _enteredAmount;
    if (amount <= 0) {
      setState(() => _error = 'Enter an amount above ₹0');
      return;
    }
    if (amount > _due) {
      setState(() => _error = 'Amount cannot exceed due (${money(_due)})');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final db = FirebaseFirestore.instance;
      final data = widget.creditDoc.data();
      final newDue = _due - amount;
      final isSettled = newDue <= 0;
      final billNo = data['billNo']?.toString() ?? '#BILL';
      final vehicle = data['vehicle']?.toString() ?? 'Walk-in';
      final customer = data['customer']?.toString() ?? 'Walk-in Credit';
      final pkgName = data['productName']?.toString() ?? 'Wash service';

      final paymentEntry = {
        'amount': amount,
        'mode': _mode,
        'at': Timestamp.now(),
      };

      final batch = db.batch();
      batch.update(db.collection('credits').doc(widget.creditDoc.id), {
        'paidAmount': FieldValue.increment(amount),
        'dueAmount': newDue < 0 ? 0 : newDue,
        'status': isSettled ? 'settled' : 'pending',
        'lastPaymentMode': _mode,
        'lastPaidAt': FieldValue.serverTimestamp(),
        if (isSettled) 'settledAt': FieldValue.serverTimestamp(),
        'payments': FieldValue.arrayUnion([paymentEntry]),
      });
      batch.set(db.collection('purchases').doc(), {
        'billNo': billNo,
        'creditId': widget.creditDoc.id,
        'isCreditSettlement': true,
        'accountName': vehicle,
        'vehicle': vehicle,
        'customer': customer,
        'productId': data['productId'],
        'productName': pkgName,
        'quantity': 1,
        'unitPrice': amount,
        'total': amount,
        'paymentMode': isSettled
            ? 'Credit settled · $_mode'
            : 'Credit paid · $_mode',
        'createdAt': FieldValue.serverTimestamp(),
      });
      await batch.commit();

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isSettled
                ? 'Collected ${money(amount)} ($_mode) · $billNo settled'
                : 'Collected ${money(amount)} ($_mode) · ${money(newDue)} still due',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not record payment: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.creditDoc.data();
    final customer = data['customer']?.toString() ?? 'Walk-in Credit';
    final vehicle = data['vehicle']?.toString() ?? 'Walk-in';
    final billNo = data['billNo']?.toString() ?? '#BILL';
    final isFull = _enteredAmount >= _due && _enteredAmount > 0;

    return AlertDialog(
      title: Text('Collect credit payment', style: AppTheme.title(18)),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$customer · $vehicle', style: AppTheme.label(14)),
                    const SizedBox(height: 2),
                    Text(
                      '$billNo · Bill ${money(_billTotal)} · '
                      'Paid ${money(_paidSoFar)}',
                      style: AppTheme.mono(11.5),
                    ),
                    const Divider(height: 16, color: AppColors.border),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Balance due', style: AppTheme.label(12)),
                        Text(
                          money(_due),
                          style: AppTheme.title(16, color: AppColors.primary),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _amountCtrl,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) => setState(() => _error = null),
                decoration: InputDecoration(
                  labelText: 'Amount received (₹)',
                  isDense: true,
                  suffixIcon: TextButton(
                    onPressed: () {
                      _amountCtrl.text = _due.toStringAsFixed(
                        _due % 1 == 0 ? 0 : 2,
                      );
                      setState(() => _error = null);
                    },
                    child: Text(
                      'Full',
                      style: AppTheme.label(12, color: AppColors.primary),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Received via',
                style: AppTheme.label(12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final mode in ['Cash', 'Online']) ...[
                    Expanded(
                      child: InkWell(
                        onTap: () => setState(() => _mode = mode),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          decoration: BoxDecoration(
                            color: _mode == mode
                                ? AppColors.primarySoft
                                : AppColors.surfaceMuted,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: _mode == mode
                                  ? AppColors.primary
                                  : AppColors.border,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                mode == 'Cash'
                                    ? Icons.payments_outlined
                                    : Icons.qr_code_2_outlined,
                                size: 17,
                                color: _mode == mode
                                    ? AppColors.primary
                                    : AppColors.textPrimary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                mode,
                                style: AppTheme.label(
                                  13,
                                  color: _mode == mode
                                      ? AppColors.primary
                                      : AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (mode == 'Cash') const SizedBox(width: 8),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              Text(
                isFull
                    ? 'Marks $billNo as fully paid via $_mode.'
                    : 'Adds ${money(_enteredAmount < 0 ? 0 : _enteredAmount)} '
                          'to sales ($_mode) · ${money(_remainingAfter)} stays due.',
                style: AppTheme.body(12),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: AppTheme.label(12, color: AppColors.error),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.onPrimary,
                  ),
                )
              : Text(isFull ? 'Settle full' : 'Save payment'),
        ),
      ],
    );
  }
}

class CreditCardTile extends StatelessWidget {
  const CreditCardTile({super.key, required this.creditDoc});

  final QueryDocumentSnapshot<Map<String, dynamic>> creditDoc;

  @override
  Widget build(BuildContext context) {
    final c = creditDoc.data();
    final status = c['status']?.toString() ?? 'pending';
    final isSettled = status == 'settled';
    final customer = c['customer']?.toString() ?? 'Walk-in Credit';
    final vehicle = c['vehicle']?.toString() ?? 'Walk-in';
    final billNo = c['billNo']?.toString() ?? '#BILL';
    final pkg = c['productName']?.toString() ?? 'Wash';
    final paid = toNum(c['paidAmount']);
    final due = toNum(c['dueAmount']);
    final billTotal = toNum(c['unitPrice']) > 0
        ? toNum(c['unitPrice'])
        : paid + due;
    final rawPayments = c['payments'];
    final payments = rawPayments is List
        ? rawPayments.whereType<Map>().toList()
        : const <Map>[];

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: isSettled
                        ? AppColors.salesBg
                        : AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    isSettled
                        ? Icons.check_circle_outline
                        : Icons.schedule,
                    color: isSettled
                        ? AppColors.salesBadgeInk
                        : AppColors.primary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$customer · $vehicle',
                        style: AppTheme.label(14),
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '$billNo · $pkg',
                        style: AppTheme.mono(11.5),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (isSettled)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.salesBg,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'Paid',
                      style: AppTheme.label(
                        12,
                        color: AppColors.salesBadgeInk,
                      ),
                    ),
                  )
                else
                  TextButton.icon(
                    onPressed: () => showReceiveCreditDialog(context, creditDoc),
                    style: TextButton.styleFrom(
                      backgroundColor: AppColors.salesBg,
                      foregroundColor: AppColors.salesBadgeInk,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                    ),
                    icon: const Icon(Icons.payments_outlined, size: 16),
                    label: Text(
                      'Collect',
                      style: AppTheme.label(
                        12,
                        color: AppColors.salesBadgeInk,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.surfaceMuted,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Bill ${money(billTotal)} · Paid ${money(paid)}',
                      style: AppTheme.body(12),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    isSettled ? 'Settled' : '${money(due)} due',
                    style: AppTheme.label(
                      12.5,
                      color: isSettled
                          ? AppColors.salesInk
                          : AppColors.primary,
                    ),
                  ),
                ],
              ),
            ),
            if (payments.isNotEmpty) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final p in payments)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Text(
                        '${money(toNum(p['amount']))} · ${p['mode'] ?? 'Cash'}',
                        style: AppTheme.mono(10.5),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class CreditsPage extends StatefulWidget {
  const CreditsPage({super.key});

  @override
  State<CreditsPage> createState() => _CreditsPageState();
}

class _CreditsPageState extends State<CreditsPage> {
  String _filter = 'pending'; // 'pending' | 'settled' | 'all'

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        title: Text('Credits', style: AppTheme.title(16)),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.border),
        ),
      ),
      body: ContentWrap(
        maxWidth: 760,
        child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance.collection('credits').snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(child: Text('${snapshot.error}'));
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            final allDocs =
                List<QueryDocumentSnapshot<Map<String, dynamic>>>.of(
                  snapshot.data!.docs,
                )..sort((a, b) {
                  final ta = a.data()['createdAt'];
                  final tb = b.data()['createdAt'];
                  final da = ta is Timestamp
                      ? ta.toDate()
                      : DateTime.fromMillisecondsSinceEpoch(0);
                  final dbTime = tb is Timestamp
                      ? tb.toDate()
                      : DateTime.fromMillisecondsSinceEpoch(0);
                  return dbTime.compareTo(da);
                });

            final pendingDocs = allDocs
                .where((d) => (d.data()['status'] ?? 'pending') == 'pending')
                .toList();
            final settledDocs = allDocs
                .where((d) => d.data()['status'] == 'settled')
                .toList();

            num totalDue = 0;
            num totalCollected = 0;
            for (final d in allDocs) {
              final data = d.data();
              if ((data['status'] ?? 'pending') == 'pending') {
                totalDue += toNum(data['dueAmount']);
              }
              totalCollected += toNum(data['paidAmount']);
            }

            final visible = _filter == 'pending'
                ? pendingDocs
                : (_filter == 'settled' ? settledDocs : allDocs);

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                Text('Credit Ledger', style: AppTheme.headline(20)),
                Text(
                  'Track pending dues, partial payments, and settled bills',
                  style: AppTheme.body(12),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Total pending due',
                              style: AppTheme.label(
                                12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            Text(
                              money(totalDue),
                              style: AppTheme.headline(
                                28,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 24, color: AppColors.border),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _ReportCol(
                              'Unpaid bills',
                              '${pendingDocs.length}',
                              AppColors.primary,
                            ),
                            _ReportCol(
                              'Collected',
                              money(totalCollected),
                              AppColors.salesInk,
                            ),
                            _ReportCol(
                              'Settled',
                              '${settledDocs.length}',
                              AppColors.info,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(
                      value: 'pending',
                      label: Text('Pending (${pendingDocs.length})'),
                    ),
                    ButtonSegment(
                      value: 'settled',
                      label: Text('Paid (${settledDocs.length})'),
                    ),
                    ButtonSegment(
                      value: 'all',
                      label: Text('All (${allDocs.length})'),
                    ),
                  ],
                  selected: {_filter},
                  onSelectionChanged: (s) => setState(() => _filter = s.first),
                ),
                const SizedBox(height: 12),
                if (visible.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: EmptyState(
                      icon: Icons.schedule,
                      text: _filter == 'pending'
                          ? 'No pending credits'
                          : (_filter == 'settled'
                                ? 'No settled credits yet'
                                : 'No credits recorded yet'),
                    ),
                  )
                else
                  for (final doc in visible) ...[
                    CreditCardTile(creditDoc: doc),
                    const SizedBox(height: 8),
                  ],
              ],
            );
          },
        ),
      ),
    );
  }
}
