part of '../main.dart';

class _BillResult {
  _BillResult({
    this.accountId,
    this.productId,
    this.newAccountName = '',
    this.newAccountPhone = '',
    this.newAccountEmail = '',
    this.newProductName = '',
    this.newProductPrice = 0,
    required this.quantity,
  });

  final String? accountId;
  final String? productId;
  final String newAccountName;
  final String newAccountPhone;
  final String newAccountEmail;
  final String newProductName;
  final num newProductPrice;
  final num quantity;
}

class BillingPage extends StatefulWidget {
  const BillingPage({super.key});

  @override
  State<BillingPage> createState() => _BillingPageState();
}

class _BillingPageState extends State<BillingPage> {
  String? _selectedProductId;

  @override
  Widget build(BuildContext context) {
    final db = FirebaseFirestore.instance;
    final todayStart = periodStart('Daily');

    return ContentWrap(
      maxWidth: 760,
      child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: db
            .collection('products')
            .orderBy('createdAt', descending: false)
            .snapshots(),
        builder: (context, prodSnap) {
          return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: db
                .collection('purchases')
                .orderBy('createdAt', descending: true)
                .snapshots(),
            builder: (context, billSnap) {
              final allProducts = prodSnap.data?.docs ?? const [];
              final services = allProducts
                  .where((d) => (d.data()['kind'] ?? 'service') != 'stock')
                  .toList();
              final packages = services.isNotEmpty ? services : allProducts;

              String? activeId = _selectedProductId;
              if (packages.isNotEmpty &&
                  !packages.any((d) => d.id == activeId)) {
                activeId = packages.first.id;
              }
              final activeProduct = packages.isEmpty
                  ? null
                  : packages.firstWhere((d) => d.id == activeId).data();
              final activePrice = activeProduct == null
                  ? 0
                  : toNum(activeProduct['price']);

              final allBills = billSnap.data?.docs ?? const [];
              int todayCount = 0;
              num todayTotal = 0;
              for (final d in allBills) {
                final ts = d.data()['createdAt'];
                final created = ts is Timestamp ? ts.toDate() : null;
                if (created == null || !created.isBefore(todayStart)) {
                  todayCount++;
                  todayTotal += toNum(d.data()['total']);
                }
              }

              final nextBillNo = allBills.length + 1;

              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('New wash bill', style: AppTheme.headline(20)),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceSubtle,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '#BILL-${nextBillNo.toString().padLeft(3, '0')}',
                          style: AppTheme.mono(12),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Select wash package',
                            style: AppTheme.label(
                              12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (prodSnap.connectionState ==
                                  ConnectionState.waiting &&
                              !prodSnap.hasData)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 24),
                              child: Center(child: CircularProgressIndicator()),
                            )
                          else if (packages.isEmpty)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceMuted,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Text(
                                'No packages yet. Tap "Generate bill" to add '
                                'your first service and bill.',
                                style: AppTheme.body(13),
                              ),
                            )
                          else
                            GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: packages.length,
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 2,
                                    mainAxisSpacing: 8,
                                    crossAxisSpacing: 8,
                                    childAspectRatio: 2.1,
                                  ),
                              itemBuilder: (_, i) {
                                final doc = packages[i];
                                final data = doc.data();
                                final selected = doc.id == activeId;
                                return InkWell(
                                  onTap: () => setState(
                                    () => _selectedProductId = doc.id,
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? AppColors.primarySoft
                                          : AppColors.surfaceMuted,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: selected
                                            ? AppColors.primary
                                            : AppColors.border,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          data['name']?.toString() ?? 'Service',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTheme.label(
                                            12,
                                            color: selected
                                                ? AppColors.primary
                                                : AppColors.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          money(toNum(data['price'])),
                                          style: AppTheme.title(16),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          const Divider(height: 24, color: AppColors.border),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Total payable',
                                    style: AppTheme.label(
                                      12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  Text(
                                    money(activePrice),
                                    style: AppTheme.headline(24),
                                  ),
                                ],
                              ),
                              FilledButton.icon(
                                onPressed: () => _showCreate(
                                  context,
                                  initialProductId: activeId,
                                ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: AppColors.onPrimary,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 12,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.check_circle_outline,
                                  size: 18,
                                ),
                                label: Text(
                                  'Generate bill',
                                  style: AppTheme.label(
                                    14,
                                    color: AppColors.onPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text("Today's wash bills", style: AppTheme.title(16)),
                      Text(
                        '$todayCount ${todayCount == 1 ? 'bill' : 'bills'} '
                        '· ${money(todayTotal)}',
                        style: AppTheme.body(12),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (billSnap.hasError)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text('${billSnap.error}'),
                    )
                  else if (!billSnap.hasData)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (allBills.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 28),
                      child: EmptyState(
                        icon: Icons.receipt_long_outlined,
                        text: 'No bills yet',
                      ),
                    )
                  else
                    for (int i = 0; i < allBills.length; i++) ...[
                      Builder(
                        builder: (_) {
                          final d = allBills[i].data();
                          final ts = d['createdAt'];
                          final when = ts is Timestamp
                              ? fmtDateTime(ts.toDate().toLocal())
                              : 'Just now';
                          final billNum = allBills.length - i;
                          return _BillRow(
                            '${d['accountName'] ?? 'Walk-in'} · '
                            '${d['productName'] ?? 'Product'} × ${d['quantity']}',
                            '#BILL-${billNum.toString().padLeft(3, '0')} · $when',
                            money(toNum(d['total'])),
                          );
                        },
                      ),
                      const SizedBox(height: 8),
                    ],
                ],
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _showCreate(
    BuildContext context, {
    String? initialProductId,
  }) async {
    final db = FirebaseFirestore.instance;
    final accounts = await db.collection('accounts').get();
    final products = await db.collection('products').get();
    if (!context.mounted) return;

    final r = await showDialog<_BillResult>(
      context: context,
      builder: (_) => _BillDialog(
        accounts: accounts.docs,
        products: products.docs,
        initialProductId: initialProductId,
      ),
    );
    if (r == null) return;

    // Resolve account
    String accountId;
    String accountName;
    if (r.accountId == null) {
      final ref = await db.collection('accounts').add({
        'name': r.newAccountName,
        'phone': r.newAccountPhone,
        'email': r.newAccountEmail,
        'balance': 0,
        'createdAt': FieldValue.serverTimestamp(),
      });
      accountId = ref.id;
      accountName = r.newAccountName;
    } else {
      accountId = r.accountId!;
      accountName =
          accounts.docs.firstWhere((d) => d.id == accountId).data()['name'] ??
          accountId;
    }

    // Resolve product
    String productId;
    String productName;
    num unitPrice;
    if (r.productId == null) {
      final ref = await db.collection('products').add({
        'name': r.newProductName,
        'price': r.newProductPrice,
        'kind': 'service',
        'createdAt': FieldValue.serverTimestamp(),
      });
      productId = ref.id;
      productName = r.newProductName;
      unitPrice = r.newProductPrice;
    } else {
      productId = r.productId!;
      final p = products.docs.firstWhere((d) => d.id == productId).data();
      productName = p['name']?.toString() ?? productId;
      unitPrice = toNum(p['price']);
    }

    final total = r.quantity * unitPrice;
    final batch = db.batch();
    batch.set(db.collection('purchases').doc(), {
      'accountId': accountId,
      'accountName': accountName,
      'productId': productId,
      'productName': productName,
      'quantity': r.quantity,
      'unitPrice': unitPrice,
      'total': total,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.update(db.collection('accounts').doc(accountId), {
      'balance': FieldValue.increment(total),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }
}

class _BillRow extends StatelessWidget {
  const _BillRow(this.title, this.meta, this.amount);

  final String title;
  final String meta;
  final String amount;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                Icons.directions_car_outlined,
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
                    title,
                    style: AppTheme.label(14),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    meta,
                    style: AppTheme.mono(11.5),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              amount,
              style: AppTheme.title(16, color: AppColors.salesInk),
            ),
          ],
        ),
      ),
    );
  }
}

class _BillDialog extends StatefulWidget {
  const _BillDialog({
    required this.accounts,
    required this.products,
    this.initialProductId,
  });

  final List<QueryDocumentSnapshot<Map<String, dynamic>>> accounts;
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> products;
  final String? initialProductId;

  @override
  State<_BillDialog> createState() => _BillDialogState();
}
