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
  String _paymentMode = 'Cash'; // 'Cash' | 'Online' | 'Credit'
  String _paidVia = 'Cash'; // 'Cash' | 'Online'
  bool _saving = false;

  final _vehicleCtrl = TextEditingController();
  final _customerCtrl = TextEditingController();
  final _paidNowCtrl = TextEditingController(text: '0');

  @override
  void dispose() {
    _vehicleCtrl.dispose();
    _customerCtrl.dispose();
    _paidNowCtrl.dispose();
    super.dispose();
  }

  num _clampedPaidNow(num pkgPrice) {
    final parsed = num.tryParse(_paidNowCtrl.text.trim()) ?? 0;
    if (parsed < 0) return 0;
    if (parsed > pkgPrice) return pkgPrice;
    return parsed;
  }

  Future<void> _submitInlineBill({
    required QueryDocumentSnapshot<Map<String, dynamic>> activeDoc,
    required String billNo,
  }) async {
    if (_saving) return;
    setState(() => _saving = true);

    try {
      final db = FirebaseFirestore.instance;
      final data = activeDoc.data();
      final pkgName = data['name']?.toString() ?? 'Service';
      final pkgPrice = toNum(data['price']);
      final vehicle = _vehicleCtrl.text.trim().isEmpty
          ? 'Walk-in'
          : _vehicleCtrl.text.trim();
      final customer = _customerCtrl.text.trim().isEmpty
          ? 'Walk-in Credit'
          : _customerCtrl.text.trim();

      final batch = db.batch();

      if (_paymentMode == 'Credit') {
        final paidNow = _clampedPaidNow(pkgPrice);
        final dueAmount = pkgPrice - paidNow;

        if (paidNow > 0) {
          batch.set(db.collection('purchases').doc(), {
            'billNo': billNo,
            'accountName': vehicle,
            'vehicle': vehicle,
            'customer': customer,
            'productId': activeDoc.id,
            'productName': pkgName,
            'quantity': 1,
            'unitPrice': pkgPrice,
            'total': paidNow,
            'paymentMode': dueAmount > 0 ? 'Part paid · $_paidVia' : _paidVia,
            'createdAt': FieldValue.serverTimestamp(),
          });
        }

        if (dueAmount > 0) {
          batch.set(db.collection('credits').doc(), {
            'billNo': billNo,
            'customer': customer,
            'vehicle': vehicle,
            'productId': activeDoc.id,
            'productName': pkgName,
            'unitPrice': pkgPrice,
            'paidAmount': paidNow,
            'dueAmount': dueAmount,
            'paidVia': _paidVia,
            'status': 'pending',
            'payments': paidNow > 0
                ? [
                    {
                      'amount': paidNow,
                      'mode': _paidVia,
                      'at': Timestamp.now(),
                    },
                  ]
                : <Map<String, dynamic>>[],
            'createdAt': FieldValue.serverTimestamp(),
          });
        }

        await batch.commit();
        if (!mounted) return;
        _vehicleCtrl.clear();
        _customerCtrl.clear();
        _paidNowCtrl.text = '0';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              dueAmount > 0
                  ? 'Saved $billNo (${money(dueAmount)} credit due)'
                  : 'Generated $billNo (${money(paidNow)})',
            ),
          ),
        );
      } else {
        batch.set(db.collection('purchases').doc(), {
          'billNo': billNo,
          'accountName': vehicle,
          'vehicle': vehicle,
          'productId': activeDoc.id,
          'productName': pkgName,
          'quantity': 1,
          'unitPrice': pkgPrice,
          'total': pkgPrice,
          'paymentMode': _paymentMode,
          'createdAt': FieldValue.serverTimestamp(),
        });

        await batch.commit();
        if (!mounted) return;
        _vehicleCtrl.clear();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Generated $billNo (${money(pkgPrice)})'),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save bill: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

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
              return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: db
                    .collection('credits')
                    .where('status', isEqualTo: 'pending')
                    .snapshots(),
                builder: (context, creditSnap) {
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
                  final activeDoc = packages.isEmpty
                      ? null
                      : packages.firstWhere((d) => d.id == activeId);
                  final activePrice = activeDoc == null
                      ? 0
                      : toNum(activeDoc.data()['price']);

                  final paidNow = _clampedPaidNow(activePrice);
                  final creditBalance = activePrice - paidNow;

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

                  final credits =
                      List<QueryDocumentSnapshot<Map<String, dynamic>>>.of(
                        creditSnap.data?.docs ?? const [],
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

                  num totalPendingCredits = 0;
                  for (final c in credits) {
                    totalPendingCredits += toNum(c.data()['dueAmount']);
                  }

                  final nextBillNo =
                      '#BILL-${(allBills.length + credits.length + 1).toString().padLeft(3, '0')}';

                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    children: [
                      // Header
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
                            child: Text(nextBillNo, style: AppTheme.mono(12)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Main New Bill Card
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TextField(
                                controller: _vehicleCtrl,
                                textCapitalization:
                                    TextCapitalization.characters,
                                decoration: const InputDecoration(
                                  labelText: 'Vehicle number',
                                  hintText: 'KL 07 CW 4821',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                              const SizedBox(height: 12),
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
                                  child: Center(
                                    child: CircularProgressIndicator(),
                                  ),
                                )
                              else if (packages.isEmpty)
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceMuted,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: AppColors.border,
                                    ),
                                  ),
                                  child: Text(
                                    'No packages yet. Tap "Generate bill" to '
                                    'add your first service and bill.',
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
                                          borderRadius:
                                              BorderRadius.circular(8),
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
                                              data['name']?.toString() ??
                                                  'Service',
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
                              const SizedBox(height: 12),
                              Text(
                                'Payment mode',
                                style: AppTheme.label(
                                  12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  for (final mode in [
                                    'Cash',
                                    'Online',
                                    'Credit',
                                  ]) ...[
                                    Expanded(
                                      child: InkWell(
                                        onTap: () => setState(
                                          () => _paymentMode = mode,
                                        ),
                                        borderRadius: BorderRadius.circular(8),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 10,
                                          ),
                                          decoration: BoxDecoration(
                                            color: _paymentMode == mode
                                                ? AppColors.primarySoft
                                                : AppColors.surfaceMuted,
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            border: Border.all(
                                              color: _paymentMode == mode
                                                  ? AppColors.primary
                                                  : AppColors.border,
                                            ),
                                          ),
                                          alignment: Alignment.center,
                                          child: Text(
                                            mode,
                                            style: AppTheme.label(
                                              13,
                                              color: _paymentMode == mode
                                                  ? AppColors.primary
                                                  : AppColors.textPrimary,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (mode != 'Credit')
                                      const SizedBox(width: 8),
                                  ],
                                ],
                              ),
                              if (_paymentMode == 'Credit') ...[
                                const SizedBox(height: 12),
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceMuted,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      TextField(
                                        controller: _customerCtrl,
                                        decoration: const InputDecoration(
                                          labelText: 'Customer name / phone',
                                          border: OutlineInputBorder(),
                                          isDense: true,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: TextField(
                                              controller: _paidNowCtrl,
                                              keyboardType:
                                                  const TextInputType.numberWithOptions(
                                                    decimal: true,
                                                  ),
                                              onChanged: (_) =>
                                                  setState(() {}),
                                              decoration: const InputDecoration(
                                                labelText: 'Paid now (₹)',
                                                border: OutlineInputBorder(),
                                                isDense: true,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: DropdownButtonFormField<String>(
                                              initialValue: _paidVia,
                                              decoration: const InputDecoration(
                                                labelText: 'Paid via',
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
                                                () => _paidVia = v ?? 'Cash',
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        'Adds ${money(paidNow)} to sales · '
                                        '${money(creditBalance)} to credits',
                                        style: AppTheme.body(12),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              const Divider(height: 24, color: AppColors.border),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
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
                                    onPressed: _saving
                                        ? null
                                        : () {
                                            if (activeDoc != null) {
                                              _submitInlineBill(
                                                activeDoc: activeDoc,
                                                billNo: nextBillNo,
                                              );
                                            } else {
                                              _showCreate(context);
                                            }
                                          },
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
                                    icon: _saving
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: AppColors.onPrimary,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.check_circle_outline,
                                            size: 18,
                                          ),
                                    label: Text(
                                      _paymentMode == 'Credit' &&
                                              creditBalance > 0
                                          ? 'Save credit'
                                          : 'Generate bill',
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

                      // Pending Credits Section
                      if (credits.isNotEmpty) ...[
                        const SizedBox(height: 24),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Pending credits',
                                    style: AppTheme.title(16),
                                  ),
                                  Text(
                                    '${credits.length} unpaid · '
                                    '${money(totalPendingCredits)}',
                                    style: AppTheme.label(
                                      12,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            TextButton(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const CreditsPage(),
                                ),
                              ),
                              child: Text(
                                'View all',
                                style: AppTheme.label(
                                  13,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        for (final creditDoc in credits) ...[
                          CreditCardTile(creditDoc: creditDoc),
                          const SizedBox(height: 8),
                        ],
                      ],

                      // Today's Wash Bills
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
                                  ? fmtTime(ts.toDate().toLocal())
                                  : 'Just now';
                              final billNum =
                                  d['billNo']?.toString() ??
                                  '#BILL-${(allBills.length - i).toString().padLeft(3, '0')}';
                              final vehicle =
                                  d['vehicle']?.toString() ??
                                  d['accountName']?.toString() ??
                                  'Walk-in';
                              final prod =
                                  d['productName']?.toString() ?? 'Product';
                              final mode = d['paymentMode']?.toString() ?? '';
                              final meta = mode.isEmpty
                                  ? '$billNum · $when'
                                  : '$billNum · $when · $mode';
                              return _BillRow(
                                '$vehicle · $prod',
                                meta,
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
