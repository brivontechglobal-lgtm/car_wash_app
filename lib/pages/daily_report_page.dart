part of '../main.dart';

class DailyReportPage extends StatefulWidget {
  const DailyReportPage({super.key, this.dateFilter});

  final DateFilterController? dateFilter;

  @override
  State<DailyReportPage> createState() => _DailyReportPageState();
}

class _DailyReportPageState extends State<DailyReportPage> {
  String _tab = 'sales';
  late final DateFilterController _localFilter = DateFilterController();

  DateFilterController get _filter => widget.dateFilter ?? _localFilter;

  @override
  void dispose() {
    _localFilter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final db = FirebaseFirestore.instance;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        title: Text('Daily Report', style: AppTheme.title(16)),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.border),
        ),
        actions: [
          IconButton(
            tooltip: 'Copy summary',
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Daily report ready to share'),
                ),
              );
            },
            icon: const Icon(
              Icons.share_outlined,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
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
                  if (salesSnap.hasError ||
                      expSnap.hasError ||
                      creditSnap.hasError) {
                    return Center(
                      child: Text(
                        '${salesSnap.error ?? expSnap.error ?? creditSnap.error}',
                      ),
                    );
                  }
                  if (!salesSnap.hasData ||
                      !expSnap.hasData ||
                      !creditSnap.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  return ListenableBuilder(
                    listenable: _filter,
                    builder: (context, _) {
                      final salesDocs = salesSnap.data!.docs
                          .where(
                            (d) => _filter.matchesTimestamp(
                              d.data()['createdAt'],
                            ),
                          )
                          .toList();
                      final allOutflowDocs = expSnap.data!.docs
                          .where(
                            (d) => _filter.matchesTimestamp(
                              d.data()['createdAt'],
                            ),
                          )
                          .toList();
                      final expDocs = allOutflowDocs
                          .where((d) => d.data()['kind'] != 'purchase')
                          .toList();
                      final purchaseDocs = allOutflowDocs
                          .where((d) => d.data()['kind'] == 'purchase')
                          .toList();
                      final pendingCredits =
                          creditSnap.data!.docs
                              .where(
                                (d) =>
                                    (d.data()['status'] ?? 'pending') ==
                                        'pending' &&
                                    _filter.matchesTimestamp(
                                      d.data()['createdAt'],
                                    ),
                              )
                              .toList()
                            ..sort((a, b) {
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

                      final waivedCredits = creditSnap.data!.docs
                          .where(
                            (d) =>
                                d.data()['status'] == 'waived' &&
                                _filter.matchesTimestamp(
                                  d.data()['waivedAt'] ??
                                      d.data()['createdAt'],
                                ),
                          )
                          .toList();

                      num collectedSales = 0;
                      num totalExpenses = 0;
                      num totalPurchases = 0;
                      num totalPendingCredits = 0;
                      num totalWaived = 0;
                      for (final d in salesDocs) {
                        collectedSales += toNum(d.data()['total']);
                      }
                      for (final d in expDocs) {
                        totalExpenses += toNum(d.data()['amount']);
                      }
                      for (final d in purchaseDocs) {
                        totalPurchases += toNum(d.data()['amount']);
                      }
                      for (final d in pendingCredits) {
                        totalPendingCredits += toNum(d.data()['dueAmount']);
                      }
                      for (final d in waivedCredits) {
                        totalWaived += toNum(d.data()['waivedAmount']);
                      }
                      final totalSales = collectedSales + totalPendingCredits;
                      final netCash =
                          collectedSales - totalExpenses - totalPurchases;

                      // Group sales by productName
                      final groupedSales =
                          <
                            String,
                            ({int bills, num total, Set<String> customers})
                          >{};
                      for (final d in salesDocs) {
                        final data = d.data();
                        final name =
                            data['productName']?.toString() ?? 'Wash service';
                        final prev = groupedSales[name];
                        final customers = prev?.customers ?? <String>{};
                        final acct = data['accountName']?.toString() ?? '';
                        if (acct.isNotEmpty) customers.add(acct);
                        groupedSales[name] = (
                          bills: (prev?.bills ?? 0) + 1,
                          total: (prev?.total ?? 0) + toNum(data['total']),
                          customers: customers,
                        );
                      }

                      return ContentWrap(
                        maxWidth: 760,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                          children: [
                            Text(
                              'Sales & Expense Report',
                              style: AppTheme.headline(20),
                            ),
                            Text(
                              _filter.displayLabel,
                              style: AppTheme.body(12),
                            ),
                            const SizedBox(height: 12),
                            AjuDateFilterBar(controller: _filter),
                            const SizedBox(height: 16),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Net cash today',
                                          style: AppTheme.label(
                                            12,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                        Text(
                                          'Settled only · credits added after '
                                          'settlement',
                                          style: AppTheme.body(11),
                                        ),
                                      ],
                                    ),
                                    Text(
                                      money(netCash),
                                      style: AppTheme.headline(
                                        28,
                                        color: netCash >= 0
                                            ? AppColors.salesInk
                                            : AppColors.error,
                                      ),
                                    ),
                                  ],
                                ),
                                const Divider(
                                  height: 24,
                                  color: AppColors.border,
                                ),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    _ReportCol(
                                      'Total sales',
                                      money(totalSales),
                                      AppColors.textPrimary,
                                    ),
                                    _ReportCol(
                                      'Expenses',
                                      money(totalExpenses),
                                      AppColors.error,
                                    ),
                                    _ReportCol(
                                      'Purchases',
                                      money(totalPurchases),
                                      AppColors.info,
                                    ),
                                    _ReportCol(
                                      'Credits',
                                      money(totalPendingCredits),
                                      AppColors.primary,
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
                              for (final t in [
                                ('sales', 'Sales (${salesDocs.length})'),
                                ('credits', 'Credits (${pendingCredits.length})'),
                                ('expenses', 'Expenses (${expDocs.length})'),
                                ('purchases', 'Purchases (${purchaseDocs.length})'),
                                ('waived', 'Waived (${waivedCredits.length})'),
                              ]) ...[
                                ChoiceChip(
                                  label: Text(t.$2),
                                  selected: _tab == t.$1,
                                  onSelected: (_) =>
                                      setState(() => _tab = t.$1),
                                  selectedColor: AppColors.primarySoft,
                                  backgroundColor: AppColors.surface,
                                  side: BorderSide(
                                    color: _tab == t.$1
                                        ? AppColors.primary
                                        : AppColors.border,
                                  ),
                                  labelStyle: AppTheme.label(
                                    12.5,
                                    color: _tab == t.$1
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
                        if (_tab == 'sales') ...[
                          if (groupedSales.isEmpty && pendingCredits.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 28),
                              child: Center(
                                child: Text('No sales recorded today yet'),
                              ),
                            )
                          else ...[
                            for (final e in groupedSales.entries) ...[
                              _ReportRow(
                                '${e.key} (${e.value.bills} '
                                '${e.value.bills == 1 ? 'bill' : 'bills'})',
                                e.value.customers.isEmpty
                                    ? 'Walk-in'
                                    : e.value.customers.take(2).join(', '),
                                money(e.value.total),
                                AppColors.salesInk,
                              ),
                              const SizedBox(height: 8),
                            ],
                            if (pendingCredits.isNotEmpty) ...[
                              _ReportRow(
                                'Credited wash bills (${pendingCredits.length} '
                                '${pendingCredits.length == 1 ? 'bill' : 'bills'})',
                                '${pendingCredits.map((d) => d.data()['billNo'] ?? '#BILL').take(3).join(', ')} · Credit (not in net)',
                                money(totalPendingCredits),
                                AppColors.primary,
                              ),
                              const SizedBox(height: 8),
                            ],
                          ],
                        ] else if (_tab == 'expenses') ...[
                          if (expDocs.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 28),
                              child: Center(
                                child: Text('No expenses recorded today yet'),
                              ),
                            )
                          else
                            for (final d in expDocs) ...[
                              Builder(
                                builder: (_) {
                                  final data = d.data();
                                  final ts = data['createdAt'];
                                  final note = data['note']?.toString() ?? '';
                                  final when = ts is Timestamp
                                      ? fmtTime(ts.toDate().toLocal())
                                      : 'Today';
                                  return _ReportRow(
                                    data['category']?.toString() ?? 'Expense',
                                    note.isEmpty ? when : '$when · $note',
                                    money(toNum(data['amount'])),
                                    AppColors.error,
                                  );
                                },
                              ),
                              const SizedBox(height: 8),
                            ],
                        ] else if (_tab == 'credits') ...[
                          if (pendingCredits.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 28),
                              child: Center(
                                child: Text('No pending credits'),
                              ),
                            )
                          else
                            for (final doc in pendingCredits) ...[
                              CreditCardTile(creditDoc: doc),
                              const SizedBox(height: 8),
                            ],
                        ] else if (_tab == 'purchases') ...[
                          if (purchaseDocs.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 28),
                              child: Center(
                                child: Text('No purchases recorded yet'),
                              ),
                            )
                          else
                            for (final d in purchaseDocs) ...[
                              Builder(
                                builder: (_) {
                                  final data = d.data();
                                  final ts = data['createdAt'];
                                  final note = data['note']?.toString() ?? '';
                                  final when = ts is Timestamp
                                      ? fmtTime(ts.toDate().toLocal())
                                      : 'Today';
                                  return _ReportRow(
                                    data['category']?.toString() ?? 'Purchase',
                                    note.isEmpty ? when : '$when · $note',
                                    money(toNum(data['amount'])),
                                    AppColors.textPrimary,
                                  );
                                },
                              ),
                              const SizedBox(height: 8),
                            ],
                        ] else ...[
                          if (totalWaived > 0)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Text(
                                'Total waived: ${money(totalWaived)}',
                                style: AppTheme.label(
                                  13,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          if (waivedCredits.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 28),
                              child: Center(
                                child: Text('No waived credits'),
                              ),
                            )
                          else
                            for (final doc in waivedCredits) ...[
                              CreditCardTile(creditDoc: doc),
                              const SizedBox(height: 8),
                            ],
                        ],
                      ],
                    ),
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
}

class _ReportCol extends StatelessWidget {
  const _ReportCol(this.label, this.value, this.color);

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTheme.label(12, color: AppColors.textSecondary),
        ),
        Text(value, style: AppTheme.title(16, color: color)),
      ],
    );
  }
}

class _ReportRow extends StatelessWidget {
  const _ReportRow(this.title, this.sub, this.amount, this.color);

  final String title;
  final String sub;
  final String amount;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppTheme.label(14)),
                  Text(sub, style: AppTheme.body(12)),
                ],
              ),
            ),
            Text(amount, style: AppTheme.title(16, color: color)),
          ],
        ),
      ),
    );
  }
}
