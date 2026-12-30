part of '../main.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({
    super.key,
    required this.user,
    required this.userName,
    required this.licenseExpiresAt,
    required this.planDays,
    required this.extensionDays,
    required this.onNavigate,
    required this.dateFilter,
  });

  final User user;
  final String userName;
  final DateTime licenseExpiresAt;
  final int planDays;
  final int extensionDays;
  final ValueChanged<int> onNavigate;
  final DateFilterController dateFilter;

  @override
  Widget build(BuildContext context) {
    final name = userName;
    final db = FirebaseFirestore.instance;
    final remainingDays = math.max(
      0,
      licenseExpiresAt.difference(DateTime.now()).inDays,
    );

    return ContentWrap(
      maxWidth: 760,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Text('Hello, $name', style: AppTheme.headline(24)),
          const SizedBox(height: 4),
          Text(
            "Here's how today is going at your wash bay",
            style: AppTheme.body(14),
          ),
          const SizedBox(height: 16),
          AjuDateFilterBar(controller: dateFilter),
          const SizedBox(height: 16),

          // Shop License Expiry Card
          Card(
            child: InkWell(
              onTap: () => onNavigate(4),
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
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
                        Icons.verified_user_outlined,
                        color: AppColors.primary,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Shop license', style: AppTheme.label(12)),
                          Text(
                            'Expires ${fmtDatePretty(licenseExpiresAt.toLocal())}',
                            style: AppTheme.body(12),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: remainingDays <= 5
                            ? AppColors.expenseBg
                            : AppColors.primarySoft,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '$remainingDays ${remainingDays == 1 ? 'day' : 'days'} left',
                        style: AppTheme.label(
                          12,
                          color: remainingDays <= 5
                              ? AppColors.expenseInk
                              : AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Live Sales + Net + Expenses + Bills Metrics
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: db
                .collection('purchases')
                .orderBy('createdAt', descending: true)
                .snapshots(),
            builder: (context, sales) {
              return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: db
                    .collection('expenses')
                    .orderBy('createdAt', descending: true)
                    .snapshots(),
                builder: (context, exp) {
                  return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: db.collection('credits').snapshots(),
                    builder: (context, creditSnap) {
                  return ListenableBuilder(
                    listenable: dateFilter,
                    builder: (context, _) {
                      num collectedSales = 0;
                      num pendingCreditDue = 0;
                      num expense = 0;
                      final salesDocs = (sales.data?.docs ?? const [])
                          .where(
                            (d) => dateFilter.matchesTimestamp(
                              d.data()['createdAt'],
                            ),
                          )
                          .toList();
                      final expenseDocs = (exp.data?.docs ?? const [])
                          .where(
                            (d) => dateFilter.matchesTimestamp(
                              d.data()['createdAt'],
                            ),
                          )
                          .toList();
                      final pendingCredits = (creditSnap.data?.docs ?? const [])
                          .where(
                            (d) =>
                                (d.data()['status'] ?? 'pending') ==
                                    'pending' &&
                                dateFilter.matchesTimestamp(
                                  d.data()['createdAt'],
                                ),
                          )
                          .toList();

                      int fullCreditBills = 0;
                      for (final d in pendingCredits) {
                        pendingCreditDue += toNum(d.data()['dueAmount']);
                        if (toNum(d.data()['paidAmount']) == 0) {
                          fullCreditBills++;
                        }
                      }
                      int paidBills = 0;
                      for (final d in salesDocs) {
                        collectedSales += toNum(d.data()['total']);
                        if (d.data()['isCreditSettlement'] != true) {
                          paidBills++;
                        }
                      }
                      for (final d in expenseDocs) {
                        expense += toNum(d.data()['amount']);
                      }

                      final income = collectedSales + pendingCreditDue;
                      final bills = paidBills + fullCreditBills;
                      final expenseCount = expenseDocs.length;
                      final net = collectedSales - expense;
                      final avgBill =
                          bills == 0 ? 0 : (income / bills).round();
                      final netColor = net >= 0
                          ? AppColors.salesInk
                          : AppColors.error;

                      return Column(
                    children: [
                      // Hero Sales + Net Card
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        width: 32,
                                        height: 32,
                                        decoration: BoxDecoration(
                                          color: AppColors.salesBg,
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        alignment: Alignment.center,
                                        child: const AppSvgIcon(
                                          AppImages.salesTrend,
                                          size: 18,
                                          color: AppColors.salesBadgeInk,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        "Today's sales",
                                        style: AppTheme.label(
                                          12,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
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
                                      '$bills wash ${bills == 1 ? 'bill' : 'bills'}',
                                      style: AppTheme.label(
                                        12,
                                        color: AppColors.salesBadgeInk,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Text(
                                money(income),
                                style: AppTheme.headline(30),
                              ),
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceMuted,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      children: [
                                        AppSvgIcon(
                                          AppImages.netSavings,
                                          size: 18,
                                          color: netColor,
                                        ),
                                        const SizedBox(width: 8),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Net today',
                                              style: AppTheme.label(
                                                12,
                                                color: AppColors.textSecondary,
                                              ),
                                            ),
                                            Text(
                                              'Settled only · excl. credits',
                                              style: AppTheme.body(11),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    Text(
                                      money(net),
                                      style: AppTheme.title(
                                        16,
                                        color: netColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Expenses & Bills 2-Column Row
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: _MetricTile(
                                title: 'Expenses',
                                value: money(expense),
                                subtitle:
                                    '$expenseCount cash-out '
                                    '${expenseCount == 1 ? 'entry' : 'entries'}',
                                svgAsset: AppImages.expensesTrend,
                                badgeBg: AppColors.expenseBg,
                                badgeFg: AppColors.expenseInk,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _MetricTile(
                                title: 'Bills today',
                                value: '$bills',
                                subtitle: 'Avg ${money(avgBill)} / bill',
                                svgAsset: AppImages.billsReceipt,
                                badgeBg: AppColors.infoBg,
                                badgeFg: AppColors.infoInk,
                              ),
                            ),
                          ],
                        ),
                      ),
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
          const SizedBox(height: 24),

          Text('Quick actions', style: AppTheme.title(16)),
          const SizedBox(height: 12),

          // Primary CTA: New billing
          FilledButton.icon(
            onPressed: () => onNavigate(1),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.onPrimary,
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            icon: const AppSvgIcon(
              AppImages.newBilling,
              size: 18,
              color: AppColors.onPrimary,
            ),
            label: Text(
              'New billing',
              style: AppTheme.label(14, color: AppColors.onPrimary),
            ),
          ),
          const SizedBox(height: 12),

          // Add Expense & Add Product
          Row(
            children: [
              Expanded(
                child: _ActionTile(
                  title: 'Add expense',
                  subtitle: 'Cash out',
                  svgAsset: AppImages.addExpense,
                  badgeBg: AppColors.expenseBg,
                  badgeFg: AppColors.expenseInk,
                  onTap: () => showAddExpenseDialog(context),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _ActionTile(
                  title: 'Add product',
                  subtitle: 'Wash stock',
                  svgAsset: AppImages.productsBox,
                  badgeBg: AppColors.infoBg,
                  badgeFg: AppColors.infoInk,
                  onTap: () => onNavigate(2),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Daily Sales & Expense Report Link
          Card(
            child: InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => DailyReportPage(dateFilter: dateFilter),
                ),
              ),
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.salesBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.summarize_outlined,
                        color: AppColors.salesBadgeInk,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Daily sales & expense report',
                            style: AppTheme.label(14),
                          ),
                          Text(
                            "View today's itemized breakdown",
                            style: AppTheme.body(12),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right,
                      color: AppColors.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Pending Credits Link Card
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: db
                .collection('credits')
                .where('status', isEqualTo: 'pending')
                .snapshots(),
            builder: (context, creditSnap) {
              final docs = creditSnap.data?.docs ?? const [];
              num totalDue = 0;
              for (final d in docs) {
                totalDue += toNum(d.data()['dueAmount']);
              }
              return Card(
                child: InkWell(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const CreditsPage()),
                  ),
                  borderRadius: BorderRadius.circular(10),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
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
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Pending credits',
                                style: AppTheme.label(14),
                              ),
                              Text(
                                docs.isEmpty
                                    ? 'All bills settled'
                                    : '${docs.length} unpaid · '
                                          '${money(totalDue)} due',
                                style: AppTheme.body(12),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right,
                          color: AppColors.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.svgAsset,
    required this.badgeBg,
    required this.badgeFg,
  });

  final String title;
  final String value;
  final String subtitle;
  final String svgAsset;
  final Color badgeBg;
  final Color badgeFg;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: AppTheme.label(
                      12,
                      color: AppColors.textSecondary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  alignment: Alignment.center,
                  child: AppSvgIcon(svgAsset, size: 16, color: badgeFg),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(value, style: AppTheme.headline(20)),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: AppTheme.body(12),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.title,
    required this.subtitle,
    required this.svgAsset,
    required this.badgeBg,
    required this.badgeFg,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final String svgAsset;
  final Color badgeBg;
  final Color badgeFg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: AppSvgIcon(svgAsset, size: 18, color: badgeFg),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTheme.label(13.5),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      subtitle,
                      style: AppTheme.body(12),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
