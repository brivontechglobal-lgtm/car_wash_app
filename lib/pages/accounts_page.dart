part of '../main.dart';

class AccountsPage extends StatefulWidget {
  const AccountsPage({super.key});

  @override
  State<AccountsPage> createState() => _AccountsPageState();
}

class _AccountsPageState extends State<AccountsPage> {
  String _filter = 'all';

  @override
  Widget build(BuildContext context) {
    final db = FirebaseFirestore.instance;
    final todayStart = periodStart('Daily');
    final startTs = Timestamp.fromDate(todayStart);

    return ContentWrap(
      maxWidth: 760,
      child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: db
            .collection('purchases')
            .where('createdAt', isGreaterThanOrEqualTo: startTs)
            .snapshots(),
        builder: (context, salesSnap) {
          return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: db
                .collection('expenses')
                .where('createdAt', isGreaterThanOrEqualTo: startTs)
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
                      num totalSales = 0;
                      num totalExpenses = 0;
                      num pendingCreditsTotal = 0;
                      final ledger =
                          <({
                            String kind,
                            String title,
                            String meta,
                            String amount,
                            DateTime at,
                          })>[];

                      for (final d in salesSnap.data?.docs ?? const []) {
                        final data = d.data();
                        final total = toNum(data['total']);
                        totalSales += total;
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
                        final amount = toNum(data['amount']);
                        totalExpenses += amount;
                        final ts = data['createdAt'];
                        final at = ts is Timestamp
                            ? ts.toDate()
                            : DateTime.now();
                        final note = data['note']?.toString() ?? '';
                        ledger.add((
                          kind: 'expense',
                          title: data['category']?.toString() ?? 'Expense',
                          meta: note.isEmpty
                              ? 'Expense · ${fmtTime(at.toLocal())}'
                              : 'Expense · ${fmtTime(at.toLocal())} · $note',
                          amount: '-${money(amount)}',
                          at: at,
                        ));
                      }

                      ledger.sort((a, b) => b.at.compareTo(a.at));
                      final visible = _filter == 'all'
                          ? ledger
                          : ledger.where((e) => e.kind == _filter).toList();
                      final net = totalSales - totalExpenses;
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
                      for (final c in allCredits) {
                        if ((c.data()['status'] ?? 'pending') == 'pending') {
                          pendingCount++;
                          pendingCreditsTotal += toNum(c.data()['dueAmount']);
                        }
                      }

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
                                fmtDatePretty(todayStart),
                                style: AppTheme.body(12),
                              ),
                            ],
                          ),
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
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: _MiniStat(
                                  'Credits due',
                                  money(pendingCreditsTotal),
                                  AppColors.primary,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _MiniStat(
                                  'Net today',
                                  money(net),
                                  AppColors.info,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                for (final f in [
                                  ('all', 'All'),
                                  ('sale', 'Sales'),
                                  ('expense', 'Expenses'),
                                  ('credits', 'Credits ($pendingCount)'),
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
                                                  money(
                                                    toNum(data['balance']),
                                                  ),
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
                                              : AppColors.error,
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
