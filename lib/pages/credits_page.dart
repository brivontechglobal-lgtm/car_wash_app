part of '../main.dart';

/// Card for a single credit record with an inline expandable Settle drawer
/// supporting partial/full Cash or Online payments and "No need (Waive)".
class CreditCardTile extends StatefulWidget {
  const CreditCardTile({super.key, required this.creditDoc});

  final QueryDocumentSnapshot<Map<String, dynamic>> creditDoc;

  @override
  State<CreditCardTile> createState() => _CreditCardTileState();
}

class _CreditCardTileState extends State<CreditCardTile> {
  bool _expanded = false;
  bool _saving = false;
  String _settleMode = 'Cash';
  final _amtCtrl = TextEditingController();

  @override
  void dispose() {
    _amtCtrl.dispose();
    super.dispose();
  }

  void _toggleExpand(num due) {
    setState(() {
      _expanded = !_expanded;
      if (_expanded) {
        _amtCtrl.text = due.toStringAsFixed(due % 1 == 0 ? 0 : 2);
      }
    });
  }

  Future<void> _confirmSettle() async {
    if (_saving) return;
    final data = widget.creditDoc.data();
    final due = toNum(data['dueAmount']);
    final entered = num.tryParse(_amtCtrl.text.trim()) ?? due;
    final paid = entered.clamp(0, due);
    if (paid <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter an amount above ₹0')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final db = FirebaseFirestore.instance;
      final remaining = due - paid;
      final isSettled = remaining <= 0;
      final billNo = data['billNo']?.toString() ?? '#BILL';
      final vehicle = data['vehicle']?.toString() ?? 'Walk-in';
      final customer = data['customer']?.toString() ?? 'Walk-in Credit';
      final pkgName = data['productName']?.toString() ?? 'Wash service';

      final paymentEntry = {
        'amount': paid,
        'mode': _settleMode,
        'at': Timestamp.now(),
      };

      final batch = db.batch();
      batch.update(db.collection('credits').doc(widget.creditDoc.id), {
        'paidAmount': FieldValue.increment(paid),
        'dueAmount': remaining < 0 ? 0 : remaining,
        'status': isSettled ? 'settled' : 'pending',
        'lastPaymentMode': _settleMode,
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
        'unitPrice': paid,
        'total': paid,
        'paymentMode': isSettled
            ? 'Credit settled · $_settleMode'
            : 'Part credit settled · $_settleMode',
        'createdAt': FieldValue.serverTimestamp(),
      });
      await batch.commit();

      if (!mounted) return;
      setState(() {
        _expanded = false;
        _saving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isSettled
                ? 'Collected ${money(paid)} ($_settleMode) · $billNo settled'
                : 'Collected ${money(paid)} ($_settleMode) · '
                      '${money(remaining)} still due',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not settle credit: $e')),
      );
    }
  }

  Future<void> _waiveCredit() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final data = widget.creditDoc.data();
      final due = toNum(data['dueAmount']);
      final billNo = data['billNo']?.toString() ?? '#BILL';
      await FirebaseFirestore.instance
          .collection('credits')
          .doc(widget.creditDoc.id)
          .update({
            'status': 'waived',
            'waivedAmount': due,
            'dueAmount': 0,
            'waivedAt': FieldValue.serverTimestamp(),
          });
      if (!mounted) return;
      setState(() {
        _expanded = false;
        _saving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$billNo waived (${money(due)})')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not waive credit: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.creditDoc.data();
    final status = c['status']?.toString() ?? 'pending';
    final isSettled = status == 'settled';
    final isWaived = status == 'waived';
    final isPending = !isSettled && !isWaived;

    final customer = c['customer']?.toString() ?? 'Walk-in';
    final vehicle = c['vehicle']?.toString() ?? 'Walk-in';
    final billNo = c['billNo']?.toString() ?? '#BILL';
    final pkg = c['productName']?.toString() ?? 'Wash';
    final paid = toNum(c['paidAmount']);
    final due = toNum(c['dueAmount']);
    final waivedAmt = toNum(c['waivedAmount']);
    final billTotal = toNum(c['unitPrice']) > 0
        ? toNum(c['unitPrice'])
        : paid + due + waivedAmt;
    final rawPayments = c['payments'];
    final payments = rawPayments is List
        ? rawPayments.whereType<Map>().toList()
        : const <Map>[];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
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
                        : (isWaived
                              ? AppColors.surfaceSubtle
                              : AppColors.primarySoft),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    isSettled
                        ? Icons.check_circle_outline
                        : (isWaived
                              ? Icons.do_not_disturb_on_outlined
                              : Icons.schedule),
                    color: isSettled
                        ? AppColors.salesBadgeInk
                        : (isWaived
                              ? AppColors.textSecondary
                              : AppColors.primary),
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
                        isPending
                            ? '$billNo · $pkg · ${money(due)} due'
                            : '$billNo · $pkg',
                        style: AppTheme.mono(11.5),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (isPending)
                  TextButton.icon(
                    onPressed: () => _toggleExpand(due),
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
                      'Settle',
                      style: AppTheme.label(
                        12,
                        color: AppColors.salesBadgeInk,
                      ),
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isSettled
                          ? AppColors.salesBg
                          : AppColors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      isSettled ? 'Paid' : 'Waived',
                      style: AppTheme.label(
                        12,
                        color: isSettled
                            ? AppColors.salesBadgeInk
                            : AppColors.textSecondary,
                      ),
                    ),
                  ),
              ],
            ),
            if (_expanded && isPending) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _amtCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: [MaxAmountFormatter(due)],
                            decoration: const InputDecoration(
                              labelText: 'Amount given (₹)',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _settleMode,
                            decoration: const InputDecoration(
                              labelText: 'Received via',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'Cash',
                                child: Text('Cash'),
                              ),
                              DropdownMenuItem(
                                value: 'Online',
                                child: Text('Online'),
                              ),
                            ],
                            onChanged: (v) => setState(
                              () => _settleMode = v ?? 'Cash',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        OutlinedButton(
                          onPressed: _saving ? null : _waiveCredit,
                          child: const Text('No need (Waive)'),
                        ),
                        FilledButton(
                          onPressed: _saving ? null : _confirmSettle,
                          child: _saving
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.onPrimary,
                                  ),
                                )
                              : const Text('Add to sale'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            if (!isPending || paid > 0 || payments.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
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
                      isSettled
                          ? 'Settled'
                          : (isWaived
                                ? 'Waived (${money(waivedAmt)})'
                                : '${money(due)} due'),
                      style: AppTheme.label(
                        12.5,
                        color: isSettled
                            ? AppColors.salesInk
                            : (isWaived
                                  ? AppColors.textSecondary
                                  : AppColors.primary),
                      ),
                    ),
                  ],
                ),
              ),
            ],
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
  String _filter = 'pending'; // 'pending' | 'settled' | 'waived' | 'all'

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
            final waivedDocs = allDocs
                .where((d) => d.data()['status'] == 'waived')
                .toList();

            num totalDue = 0;
            num totalCollected = 0;
            num totalWaived = 0;
            for (final d in allDocs) {
              final data = d.data();
              if ((data['status'] ?? 'pending') == 'pending') {
                totalDue += toNum(data['dueAmount']);
              }
              if (data['status'] == 'waived') {
                totalWaived += toNum(data['waivedAmount']);
              }
              totalCollected += toNum(data['paidAmount']);
            }

            final visible = _filter == 'pending'
                ? pendingDocs
                : (_filter == 'settled'
                      ? settledDocs
                      : (_filter == 'waived' ? waivedDocs : allDocs));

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
                              'Waived',
                              money(totalWaived),
                              AppColors.textSecondary,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final f in [
                        ('pending', 'Pending (${pendingDocs.length})'),
                        ('settled', 'Paid (${settledDocs.length})'),
                        ('waived', 'Waived (${waivedDocs.length})'),
                        ('all', 'All (${allDocs.length})'),
                      ]) ...[
                        ChoiceChip(
                          label: Text(f.$2),
                          selected: _filter == f.$1,
                          onSelected: (_) => setState(() => _filter = f.$1),
                          selectedColor: AppColors.primarySoft,
                          backgroundColor: AppColors.surface,
                          side: BorderSide(
                            color: _filter == f.$1
                                ? AppColors.primary
                                : AppColors.border,
                          ),
                          labelStyle: AppTheme.label(
                            12.5,
                            color: _filter == f.$1
                                ? AppColors.primary
                                : AppColors.textPrimary,
                          ),
                          showCheckmark: false,
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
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
                                : (_filter == 'waived'
                                      ? 'No waived credits'
                                      : 'No credits recorded yet')),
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
