part of '../main.dart';

class AccountsPage extends StatefulWidget {
  const AccountsPage({super.key, required this.dateFilter});

  final DateFilterController dateFilter;

  @override
  State<AccountsPage> createState() => _AccountsPageState();
}

class _AccountsPageState extends State<AccountsPage> {
  String _filter = 'all';
  String? _entryDrawerKind; // 'expense' | 'purchase'
  String _entryPaidVia = 'Cash';
  bool _savingEntry = false;

  final _entryTitleCtrl = TextEditingController();
  final _entryAmtCtrl = TextEditingController();

  @override
  void dispose() {
    _entryTitleCtrl.dispose();
    _entryAmtCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveLedgerEntry() async {
    final title = _entryTitleCtrl.text.trim();
    final amount = num.tryParse(_entryAmtCtrl.text.trim()) ?? 0;
    final kind = _entryDrawerKind;
    if (kind == null || title.isEmpty || amount <= 0 || _savingEntry) return;

    setState(() => _savingEntry = true);
    try {
      await FirebaseFirestore.instance.collection('expenses').add({
        'category': title,
        'amount': amount,
        'kind': kind,
        'paidVia': _entryPaidVia,
        'note':
            '${kind == 'purchase' ? 'Purchase' : 'Expense'} · $_entryPaidVia',
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (!mounted) return;
      _entryTitleCtrl.clear();
      _entryAmtCtrl.clear();
      setState(() {
        _entryDrawerKind = null;
        _savingEntry = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _savingEntry = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not save entry: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final db = FirebaseFirestore.instance;

    return ContentWrap(
      maxWidth: 760,
      child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: db
            .collection('purchases')
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, salesSnap) {
          return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: db
                .collection('expenses')
                .orderBy('createdAt', descending: true)
                .snapshots(),
            builder: (context, expSnap) {
              return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: db.collection('credits').snapshots(),
                builder: (context, creditSnap) {
                  return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: db
                        .collection('accounts')
                        .orderBy('createdAt', descending: true)
                        .snapshots(),
                    builder: (context, acctSnap) {
                      return ListenableBuilder(
                        listenable: widget.dateFilter,
                        builder: (context, _) {
                      num collectedSales = 0;
                      num totalExpenses = 0;
                      num totalPurchases = 0;
                      num pendingCreditsTotal = 0;
                      final ledger =
                          <
                            ({
                              String kind,
                              String title,
                              String meta,
                              String amount,
                              DateTime at,
                            })
                          >[];

                      for (final d in salesSnap.data?.docs ?? const []) {
                        final data = d.data();
                        if (!widget.dateFilter.matchesTimestamp(
                          data['createdAt'],
                        )) {
                          continue;
                        }
                        final total = toNum(data['total']);
                        collectedSales += total;
                        final ts = data['createdAt'];
                        final at = ts is Timestamp
                            ? ts.toDate()
                            : DateTime.now();
                        final mode = data['paymentMode']?.toString() ?? '';
                        ledger.add((
                          kind: 'sale',
                          title:
                              '${data['productName'] ?? 'Sale'} · '
                              '${data['vehicle'] ?? data['accountName'] ?? 'Walk-in'}',
                          meta: mode.isEmpty
                              ? 'Sale · ${fmtTime(at.toLocal())}'
                              : '$mode · ${fmtTime(at.toLocal())}',
                          amount: '+${money(total)}',
                          at: at,
                        ));
                      }

                      for (final d in expSnap.data?.docs ?? const []) {
                        final data = d.data();
                        if (!widget.dateFilter.matchesTimestamp(
                          data['createdAt'],
                        )) {
                          continue;
                        }
                        final amount = toNum(data['amount']);
                        final kind = data['kind'] == 'purchase'
                            ? 'purchase'
                            : 'expense';
                        if (kind == 'purchase') {
                          totalPurchases += amount;
                        } else {
                          totalExpenses += amount;
                        }
                        final ts = data['createdAt'];
                        final at = ts is Timestamp
                            ? ts.toDate()
                            : DateTime.now();
                        final note = data['note']?.toString() ?? '';
                        final label = kind == 'purchase'
                            ? 'Purchase'
                            : 'Expense';
                        ledger.add((
                          kind: kind,
                          title: data['category']?.toString() ?? label,
                          meta: note.isEmpty
                              ? '$label · ${fmtTime(at.toLocal())}'
                              : '$label · ${fmtTime(at.toLocal())} · $note',
                          amount: '-${money(amount)}',
                          at: at,
                        ));
                      }

                      final customers = acctSnap.data?.docs ?? const [];

                      final allCredits =
                          List<QueryDocumentSnapshot<Map<String, dynamic>>>.of(
                            creditSnap.data?.docs ?? const [],
                          )..sort((a, b) {
                            final sa =
                                (a.data()['status'] ?? 'pending') == 'pending'
                                ? 0
                                : 1;
                            final sb =
                                (b.data()['status'] ?? 'pending') == 'pending'
                                ? 0
                                : 1;
                            if (sa != sb) return sa.compareTo(sb);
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

                      int pendingCount = 0;
                      num datedPendingCreditDue = 0;
                      num waivedTotal = 0;
                      final waivedCredits =
                          <QueryDocumentSnapshot<Map<String, dynamic>>>[];
                      for (final c in allCredits) {
                        final data = c.data();
                        final st = data['status'] ?? 'pending';
                        if (st == 'pending') {
                          pendingCount++;
                          final due = toNum(data['dueAmount']);
                          pendingCreditsTotal += due;
                          if (widget.dateFilter.matchesTimestamp(
                            data['createdAt'],
                          )) {
                            datedPendingCreditDue += due;
                            final ts = data['createdAt'];
                            final at = ts is Timestamp
                                ? ts.toDate()
                                : DateTime.now();
                            final billNo = data['billNo']?.toString() ?? '#BILL';
                            final vehicle =
                                data['vehicle']?.toString() ??
                                data['customer']?.toString() ??
                                'Walk-in';
                            ledger.add((
                              kind: 'credit',
                              title:
                                  '${data['productName'] ?? 'Wash'} · $vehicle',
                              meta:
                                  'Credit · $billNo · ${fmtTime(at.toLocal())} · '
                                  '${money(due)} due',
                              amount: money(due),
                              at: at,
                            ));
                          }
                        } else if (st == 'waived') {
                          waivedCredits.add(c);
                          waivedTotal += toNum(data['waivedAmount']);
                        }
                      }

                      final totalSales = collectedSales + datedPendingCreditDue;
                      final netCash =
                          collectedSales - totalExpenses - totalPurchases;
                      ledger.sort((a, b) => b.at.compareTo(a.at));
                      final visible = _filter == 'all'
                          ? ledger
                          : (_filter == 'sale'
                                ? ledger
                                      .where(
                                        (e) =>
                                            e.kind == 'sale' ||
                                            e.kind == 'credit',
                                      )
                                      .toList()
                                : ledger
                                      .where((e) => e.kind == _filter)
                                      .toList());

                      return ListView(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Cashbook ledger',
                                style: AppTheme.headline(20),
                              ),
                              Text(
                                widget.dateFilter.displayLabel,
                                style: AppTheme.body(12),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          AjuDateFilterBar(controller: widget.dateFilter),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _MiniStat(
                                  'Sales',
                                  money(totalSales),
                                  AppColors.salesInk,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _MiniStat(
                                  'Expenses',
                                  money(totalExpenses),
                                  AppColors.error,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _MiniStat(
                                  'Purchases',
                                  money(totalPurchases),
                                  AppColors.info,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceMuted,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Net cash (settled)',
                                        style: AppTheme.label(14),
                                      ),
                                      Text(
                                        'Credits count in net only after '
                                        'settlement',
                                        style: AppTheme.body(12),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  money(netCash),
                                  style: AppTheme.title(
                                    18,
                                    color: netCash >= 0
                                        ? AppColors.salesInk
                                        : AppColors.error,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          Card(
                            child: InkWell(
                              onTap: () => setState(() => _filter = 'credits'),
                              borderRadius: BorderRadius.circular(10),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 36,
                                      height: 36,
                                      decoration: BoxDecoration(
                                        color: AppColors.primarySoft,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Icon(
                                        Icons.schedule,
                                        color: AppColors.primary,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Credits pending',
                                            style: AppTheme.label(14),
                                          ),
                                          Text(
                                            '$pendingCount '
                                            '${pendingCount == 1 ? 'unpaid bill' : 'unpaid bills'}',
                                            style: AppTheme.body(12),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      money(pendingCreditsTotal),
                                      style: AppTheme.title(
                                        18,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: FilledButton.icon(
                                  onPressed: () => setState(
                                    () => _entryDrawerKind = 'expense',
                                  ),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.expenseBg,
                                    foregroundColor: AppColors.expenseInk,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  icon: const Icon(Icons.add, size: 18),
                                  label: const Text('Add expense'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: FilledButton.icon(
                                  onPressed: () => setState(
                                    () => _entryDrawerKind = 'purchase',
                                  ),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.infoBg,
                                    foregroundColor: AppColors.infoInk,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  icon: const Icon(Icons.add, size: 18),
                                  label: const Text('Add purchase'),
                                ),
                              ),
                            ],
                          ),
                          if (_entryDrawerKind != null) ...[
                            const SizedBox(height: 12),
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          _entryDrawerKind == 'expense'
                                              ? 'New expense'
                                              : 'New purchase',
                                          style: AppTheme.title(16),
                                        ),
                                        SegmentedButton<String>(
                                          segments: const [
                                            ButtonSegment(
                                              value: 'expense',
                                              label: Text('Expense'),
                                            ),
                                            ButtonSegment(
                                              value: 'purchase',
                                              label: Text('Purchase'),
                                            ),
                                          ],
                                          selected: {_entryDrawerKind!},
                                          onSelectionChanged: (s) => setState(
                                            () => _entryDrawerKind = s.first,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    TextField(
                                      controller: _entryTitleCtrl,
                                      decoration: InputDecoration(
                                        labelText: _entryDrawerKind == 'expense'
                                            ? 'Description *'
                                            : 'Item / Vendor *',
                                        border: const OutlineInputBorder(),
                                        isDense: true,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: TextField(
                                            controller: _entryAmtCtrl,
                                            keyboardType:
                                                const TextInputType.numberWithOptions(
                                                  decimal: true,
                                                ),
                                            decoration: const InputDecoration(
                                              labelText: 'Amount (₹) *',
                                              border: OutlineInputBorder(),
                                              isDense: true,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child:
                                              DropdownButtonFormField<String>(
                                                initialValue: _entryPaidVia,
                                                decoration:
                                                    const InputDecoration(
                                                      labelText: 'Paid via',
                                                      border:
                                                          OutlineInputBorder(),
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
                                                  DropdownMenuItem(
                                                    value: 'Bank',
                                                    child: Text('Bank'),
                                                  ),
                                                ],
                                                onChanged: (v) => setState(
                                                  () => _entryPaidVia =
                                                      v ?? 'Cash',
                                                ),
                                              ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        OutlinedButton(
                                          onPressed: _savingEntry
                                              ? null
                                              : () => setState(
                                                  () => _entryDrawerKind = null,
                                                ),
                                          child: const Text('Cancel'),
                                        ),
                                        const SizedBox(width: 8),
                                        FilledButton(
                                          onPressed: _savingEntry
                                              ? null
                                              : _saveLedgerEntry,
                                          child: _savingEntry
                                              ? const SizedBox(
                                                  width: 16,
                                                  height: 16,
                                                  child:
                                                      CircularProgressIndicator(
                                                        strokeWidth: 2,
                                                        color:
                                                            AppColors.onPrimary,
                                                      ),
                                                )
                                              : Text(
                                                  _entryDrawerKind == 'expense'
                                                      ? 'Save expense'
                                                      : 'Save purchase',
                                                ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                for (final f in [
                                  ('all', 'All'),
                                  ('sale', 'Sales'),
                                  ('credits', 'Credits ($pendingCount)'),
                                  (
                                    'waived',
                                    'Waived (${waivedCredits.length})',
                                  ),
                                  ('expense', 'Expenses'),
                                  ('purchase', 'Purchases'),
                                  ('customers', 'Customers'),
                                ]) ...[
                                  ChoiceChip(
                                    label: Text(f.$2),
                                    selected: _filter == f.$1,
                                    onSelected: (_) =>
                                        setState(() => _filter = f.$1),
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
                          if (_filter == 'credits') ...[
                            if (allCredits.isEmpty)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 28),
                                child: EmptyState(
                                  icon: Icons.schedule,
                                  text: 'No credits recorded yet',
                                ),
                              )
                            else
                              for (final doc in allCredits) ...[
                                CreditCardTile(creditDoc: doc),
                                const SizedBox(height: 8),
                              ],
                          ] else if (_filter == 'waived') ...[
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Total waived (${waivedCredits.length})',
                                      style: AppTheme.label(14),
                                    ),
                                    Text(
                                      money(waivedTotal),
                                      style: AppTheme.title(
                                        16,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            if (waivedCredits.isEmpty)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 28),
                                child: EmptyState(
                                  icon: Icons.do_not_disturb_on_outlined,
                                  text: 'No waived credits',
                                ),
                              )
                            else
                              for (final doc in waivedCredits) ...[
                                CreditCardTile(creditDoc: doc),
                                const SizedBox(height: 8),
                              ],
                          ] else if (_filter == 'customers') ...[
                            Align(
                              alignment: Alignment.centerRight,
                              child: FilledButton.icon(
                                onPressed: () => _showAddAccount(context),
                                icon: const Icon(Icons.add, size: 18),
                                label: Text(
                                  'Add account',
                                  style: AppTheme.label(
                                    12,
                                    color: AppColors.onPrimary,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            if (customers.isEmpty)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 28),
                                child: EmptyState(
                                  icon: Icons.people_outline,
                                  text: 'No customer accounts yet',
                                ),
                              )
                            else
                              for (final d in customers) ...[
                                Builder(
                                  builder: (_) {
                                    final data = d.data();
                                    final sub = [
                                      data['phone']?.toString() ?? '',
                                      data['email']?.toString() ?? '',
                                    ].where((s) => s.isNotEmpty).join(' · ');
                                    return Card(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 12,
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    data['name']?.toString() ??
                                                        d.id,
                                                    style: AppTheme.label(14),
                                                  ),
                                                  if (sub.isNotEmpty)
                                                    Text(
                                                      sub,
                                                      style: AppTheme.body(12),
                                                    ),
                                                ],
                                              ),
                                            ),
                                            Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.end,
                                              children: [
                                                Text(
                                                  'Balance',
                                                  style: AppTheme.body(11),
                                                ),
                                                Text(
                                                  money(toNum(data['balance'])),
                                                  style: AppTheme.title(
                                                    16,
                                                    color: AppColors.primary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                                const SizedBox(height: 8),
                              ],
                          ] else if (visible.isEmpty) ...[
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 28),
                              child: Center(
                                child: Text('No entries recorded today yet'),
                              ),
                            ),
                          ] else ...[
                            for (final e in visible) ...[
                              Card(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 12,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              e.title,
                                              style: AppTheme.label(14),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            Text(
                                              e.meta,
                                              style: AppTheme.body(12),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        e.amount,
                                        style: AppTheme.title(
                                          16,
                                          color: e.kind == 'sale'
                                              ? AppColors.salesInk
                                              : (e.kind == 'credit'
                                                    ? AppColors.primary
                                                    : AppColors.error),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                            ],
                          ],
                        ],
                      );
                        },
                      );
                    },
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _showAddAccount(BuildContext context) async {
    final result = await showFieldsDialog(
      context,
      title: 'Add Account',
      fields: const [
        FieldSpec('name', 'Name', required: true, icon: Icons.person_outline),
        FieldSpec(
          'phone',
          'Phone',
          keyboard: TextInputType.phone,
          icon: Icons.phone_outlined,
        ),
        FieldSpec(
          'email',
          'Email',
          keyboard: TextInputType.emailAddress,
          icon: Icons.mail_outline,
        ),
        FieldSpec(
          'balance',
          'Opening balance',
          numeric: true,
          icon: Icons.account_balance_wallet_outlined,
        ),
      ],
    );
    if (result == null) return;
    await FirebaseFirestore.instance.collection('accounts').add({
      'name': result['name'],
      'phone': result['phone'],
      'email': result['email'],
      'balance': num.tryParse(result['balance'] ?? '') ?? 0,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat(this.label, this.value, this.color);

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: AppTheme.label(12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: AppTheme.title(15, color: color),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
