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

class _VehicleProfile {
  const _VehicleProfile({
    required this.type,
    this.name = '',
    this.mobile = '',
  });

  final String type;
  final String name;
  final String mobile;
}

class BillingPage extends StatefulWidget {
  const BillingPage({super.key, required this.dateFilter});

  final DateFilterController dateFilter;

  @override
  State<BillingPage> createState() => _BillingPageState();
}

class _BillingPageState extends State<BillingPage> {
  static const _vehicleTypes = [
    'SUV / MUV',
    'Sedan',
    'Hatchback',
    'Two-wheeler',
  ];

  String? _selectedProductId;
  String _vehicleType = 'SUV / MUV';
  String _paymentMode = 'Cash'; // 'Cash' | 'Online' | 'Credit' | 'Split'
  String _paidVia = 'Cash'; // 'Cash' | 'Online'
  bool _saving = false;
  bool _vehicleError = false;
  bool _autoFilled = false;

  final _vehicleCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _mobileCtrl = TextEditingController();
  final _paidNowCtrl = TextEditingController(text: '0');

  @override
  void dispose() {
    _vehicleCtrl.dispose();
    _nameCtrl.dispose();
    _mobileCtrl.dispose();
    _paidNowCtrl.dispose();
    super.dispose();
  }

  num _clampedPaidNow(num pkgPrice) {
    final parsed = num.tryParse(_paidNowCtrl.text.trim()) ?? 0;
    if (parsed < 0) return 0;
    if (parsed > pkgPrice) return pkgPrice;
    return parsed;
  }

  Map<String, _VehicleProfile> _buildDirectory(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> bills,
    List<QueryDocumentSnapshot<Map<String, dynamic>>> credits,
  ) {
    final map = <String, _VehicleProfile>{};
    void ingest(Map<String, dynamic> d) {
      final raw = (d['vehicle'] ?? d['accountName'] ?? '').toString().trim();
      if (raw.isEmpty || raw == 'Walk-in') return;
      final key = raw.toUpperCase().replaceAll(RegExp(r'\s+'), ' ');
      if (map.containsKey(key)) return;
      final vType = d['vehicleType']?.toString() ?? 'SUV / MUV';
      final name = d['customer']?.toString() ?? '';
      final mobile = d['mobile']?.toString() ?? '';
      map[key] = _VehicleProfile(
        type: _vehicleTypes.contains(vType) ? vType : 'SUV / MUV',
        name: name == 'Walk-in' || name == 'Walk-in Credit' ? '' : name,
        mobile: mobile,
      );
    }

    for (final b in bills) {
      ingest(b.data());
    }
    for (final c in credits) {
      ingest(c.data());
    }
    return map;
  }

  void _lookupVehicle(
    String raw,
    Map<String, _VehicleProfile> directory,
  ) {
    final key = raw.trim().toUpperCase().replaceAll(RegExp(r'\s+'), ' ');
    final compact = key.replaceAll(' ', '');
    _VehicleProfile? match = directory[key];
    if (match == null && compact.isNotEmpty) {
      for (final entry in directory.entries) {
        if (entry.key.replaceAll(' ', '') == compact) {
          match = entry.value;
          break;
        }
      }
    }
    setState(() {
      if (raw.trim().isNotEmpty) _vehicleError = false;
      if (match != null) {
        _vehicleType = match.type;
        _nameCtrl.text = match.name;
        _mobileCtrl.text = match.mobile;
        _autoFilled = true;
      } else {
        _autoFilled = false;
      }
    });
  }

  Future<void> _submitInlineBill({
    required QueryDocumentSnapshot<Map<String, dynamic>> activeDoc,
    required String billNo,
  }) async {
    if (_saving) return;
    final rawVehicle = _vehicleCtrl.text.trim();
    if (rawVehicle.isEmpty) {
      setState(() => _vehicleError = true);
      return;
    }

    setState(() {
      _vehicleError = false;
      _saving = true;
    });

    try {
      final db = FirebaseFirestore.instance;
      final data = activeDoc.data();
      final pkgName = data['name']?.toString() ?? 'Service';
      final pkgPrice = toNum(data['price']);
      final vehicle = rawVehicle.toUpperCase().replaceAll(RegExp(r'\s+'), ' ');
      final customer = _nameCtrl.text.trim().isEmpty
          ? 'Walk-in'
          : _nameCtrl.text.trim();
      final mobile = _mobileCtrl.text.trim();

      final batch = db.batch();

      if (_paymentMode == 'Credit') {
        batch.set(db.collection('credits').doc(), {
          'billNo': billNo,
          'customer': customer,
          'mobile': mobile,
          'vehicle': vehicle,
          'vehicleType': _vehicleType,
          'productId': activeDoc.id,
          'productName': pkgName,
          'unitPrice': pkgPrice,
          'paidAmount': 0,
          'dueAmount': pkgPrice,
          'status': 'pending',
          'payments': <Map<String, dynamic>>[],
          'createdAt': FieldValue.serverTimestamp(),
        });

        await batch.commit();
        if (!mounted) return;
        _clearForm();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Saved $billNo (${money(pkgPrice)} credit)')),
        );
      } else if (_paymentMode == 'Split') {
        final paidNow = _clampedPaidNow(pkgPrice);
        final dueAmount = pkgPrice - paidNow;

        if (paidNow > 0) {
          batch.set(db.collection('purchases').doc(), {
            'billNo': billNo,
            'accountName': vehicle,
            'vehicle': vehicle,
            'vehicleType': _vehicleType,
            'customer': customer,
            'mobile': mobile,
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
            'mobile': mobile,
            'vehicle': vehicle,
            'vehicleType': _vehicleType,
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
        _clearForm();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              dueAmount > 0
                  ? 'Saved $billNo (${money(paidNow)} $_paidVia · '
                        '${money(dueAmount)} credit)'
                  : 'Generated $billNo (${money(paidNow)})',
            ),
          ),
        );
      } else {
        batch.set(db.collection('purchases').doc(), {
          'billNo': billNo,
          'accountName': vehicle,
          'vehicle': vehicle,
          'vehicleType': _vehicleType,
          'customer': customer,
          'mobile': mobile,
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
        _clearForm();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Generated $billNo (${money(pkgPrice)})')),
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

  void _clearForm() {
    _vehicleCtrl.clear();
    _nameCtrl.clear();
    _mobileCtrl.clear();
    _autoFilled = false;
  }

  @override
  Widget build(BuildContext context) {
    final db = FirebaseFirestore.instance;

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
                stream: db.collection('credits').snapshots(),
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
                  final allCredits = creditSnap.data?.docs ?? const [];
                  final directory = _buildDirectory(allBills, allCredits);

                  final credits =
                      allCredits
                          .where(
                            (d) =>
                                (d.data()['status'] ?? 'pending') == 'pending',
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

                  num totalPendingCredits = 0;
                  for (final c in credits) {
                    totalPendingCredits += toNum(c.data()['dueAmount']);
                  }

                  final nextBillNo =
                      '#BILL-${(allBills.length + allCredits.length + 1).toString().padLeft(3, '0')}';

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
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _vehicleCtrl,
                                      textCapitalization:
                                          TextCapitalization.characters,
                                      inputFormatters: [
                                        UpperCaseTextFormatter(),
                                      ],
                                      onChanged: (v) =>
                                          _lookupVehicle(v, directory),
                                      decoration: InputDecoration(
                                        labelText: 'Vehicle number *',
                                        hintText: 'KL 07 CW 4821',
                                        errorText:
                                            _vehicleError ? 'Required' : null,
                                        border: const OutlineInputBorder(),
                                        isDense: true,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: DropdownButtonFormField<String>(
                                      initialValue: _vehicleType,
                                      decoration: const InputDecoration(
                                        labelText: 'Vehicle type',
                                        border: OutlineInputBorder(),
                                        isDense: true,
                                      ),
                                      items: [
                                        for (final t in _vehicleTypes)
                                          DropdownMenuItem(
                                            value: t,
                                            child: Text(t),
                                          ),
                                      ],
                                      onChanged: (v) => setState(
                                        () => _vehicleType = v ?? 'SUV / MUV',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (_autoFilled) ...[
                                const SizedBox(height: 8),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.salesBg,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'Customer details auto-filled from '
                                    'previous visit',
                                    style: AppTheme.label(
                                      12,
                                      color: AppColors.salesBadgeInk,
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _nameCtrl,
                                      decoration: const InputDecoration(
                                        labelText: 'Customer name (optional)',
                                        border: OutlineInputBorder(),
                                        isDense: true,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: TextField(
                                      controller: _mobileCtrl,
                                      keyboardType: TextInputType.phone,
                                      decoration: const InputDecoration(
                                        labelText: 'Mobile (optional)',
                                        border: OutlineInputBorder(),
                                        isDense: true,
                                      ),
                                    ),
                                  ),
                                ],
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
                                      onTap: () => setState(() {
                                        _selectedProductId = doc.id;
                                        final newPrice = toNum(data['price']);
                                        final cur =
                                            num.tryParse(
                                              _paidNowCtrl.text.trim(),
                                            ) ??
                                            0;
                                        if (cur > newPrice) {
                                          _paidNowCtrl.text = newPrice
                                              .toStringAsFixed(
                                                newPrice % 1 == 0 ? 0 : 2,
                                              );
                                        }
                                      }),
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
                                    'Split',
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
                                              12,
                                              color: _paymentMode == mode
                                                  ? AppColors.primary
                                                  : AppColors.textPrimary,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (mode != 'Split')
                                      const SizedBox(width: 6),
                                  ],
                                ],
                              ),
                              if (_paymentMode == 'Split') ...[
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
                                      Row(
                                        children: [
                                          Expanded(
                                            child: TextField(
                                              controller: _paidNowCtrl,
                                              keyboardType:
                                                  const TextInputType.numberWithOptions(
                                                    decimal: true,
                                                  ),
                                              inputFormatters: [
                                                MaxAmountFormatter(activePrice),
                                              ],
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
                                        '$_paidVia ${money(paidNow)} to sales · '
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
                                      _paymentMode == 'Credit'
                                          ? 'Save credit'
                                          : (_paymentMode == 'Split' &&
                                                    creditBalance > 0
                                                ? 'Save split bill'
                                                : 'Generate bill'),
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

                      // Filtered Wash Bills
                      const SizedBox(height: 24),
                      AjuDateFilterBar(controller: widget.dateFilter),
                      const SizedBox(height: 12),
                      ListenableBuilder(
                        listenable: widget.dateFilter,
                        builder: (context, _) {
                          final filteredBills = allBills
                              .where(
                                (d) => widget.dateFilter.matchesTimestamp(
                                  d.data()['createdAt'],
                                ),
                              )
                              .toList();
                          final filteredCreditBills = allCredits
                              .where(
                                (d) =>
                                    (d.data()['status'] ?? 'pending') ==
                                        'pending' &&
                                    widget.dateFilter.matchesTimestamp(
                                      d.data()['createdAt'],
                                    ),
                              )
                              .toList();

                          final billRows =
                              <({
                                String title,
                                String meta,
                                String amount,
                                DateTime at,
                                bool isCredit,
                              })>[];
                          num filteredTotal = 0;
                          int billCount = 0;

                          for (int i = 0; i < filteredBills.length; i++) {
                            final d = filteredBills[i].data();
                            final total = toNum(d['total']);
                            filteredTotal += total;
                            if (d['isCreditSettlement'] != true) billCount++;
                            final ts = d['createdAt'];
                            final at = ts is Timestamp
                                ? ts.toDate()
                                : DateTime.now();
                            final when = fmtTime(at.toLocal());
                            final billNum =
                                d['billNo']?.toString() ??
                                '#BILL-${(filteredBills.length - i).toString().padLeft(3, '0')}';
                            final vehicle =
                                d['vehicle']?.toString() ??
                                d['accountName']?.toString() ??
                                'Walk-in';
                            final prod =
                                d['productName']?.toString() ?? 'Product';
                            final mode = d['paymentMode']?.toString() ?? '';
                            billRows.add((
                              title: '$vehicle · $prod',
                              meta: mode.isEmpty
                                  ? '$billNum · $when'
                                  : '$billNum · $when · $mode',
                              amount: money(total),
                              at: at,
                              isCredit: false,
                            ));
                          }

                          for (final c in filteredCreditBills) {
                            final d = c.data();
                            final due = toNum(d['dueAmount']);
                            filteredTotal += due;
                            if (toNum(d['paidAmount']) == 0) billCount++;
                            final ts = d['createdAt'];
                            final at = ts is Timestamp
                                ? ts.toDate()
                                : DateTime.now();
                            final when = fmtTime(at.toLocal());
                            final billNum = d['billNo']?.toString() ?? '#BILL';
                            final vehicle =
                                d['vehicle']?.toString() ??
                                d['customer']?.toString() ??
                                'Walk-in';
                            final prod =
                                d['productName']?.toString() ?? 'Product';
                            billRows.add((
                              title: '$vehicle · $prod',
                              meta:
                                  '$billNum · $when · Credit ${money(due)} '
                                  '(not in net)',
                              amount: money(due),
                              at: at,
                              isCredit: true,
                            ));
                          }

                          billRows.sort((a, b) => b.at.compareTo(a.at));

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Wash bills',
                                    style: AppTheme.title(16),
                                  ),
                                  Text(
                                    '$billCount '
                                    '${billCount == 1 ? 'bill' : 'bills'} '
                                    '· ${money(filteredTotal)}',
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
                                  child: Center(
                                    child: CircularProgressIndicator(),
                                  ),
                                )
                              else if (billRows.isEmpty)
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 28),
                                  child: EmptyState(
                                    icon: Icons.receipt_long_outlined,
                                    text: 'No bills for selected date',
                                  ),
                                )
                              else
                                for (final row in billRows) ...[
                                  _BillRow(
                                    row.title,
                                    row.meta,
                                    row.amount,
                                    isCredit: row.isCredit,
                                  ),
                                  const SizedBox(height: 8),
                                ],
                            ],
                          );
                        },
                      ),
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
  const _BillRow(
    this.title,
    this.meta,
    this.amount, {
    this.isCredit = false,
  });

  final String title;
  final String meta;
  final String amount;
  final bool isCredit;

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
                color: isCredit ? AppColors.primarySoft : AppColors.salesBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                isCredit ? Icons.schedule : Icons.directions_car_outlined,
                color: isCredit ? AppColors.primary : AppColors.salesBadgeInk,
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
              style: AppTheme.title(
                16,
                color: isCredit ? AppColors.primary : AppColors.salesInk,
              ),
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
