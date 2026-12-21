part of '../main.dart';

class ProductsPage extends StatefulWidget {
  const ProductsPage({super.key});

  @override
  State<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends State<ProductsPage> {
  bool _showStock = false;
  bool _addingFoamWash = false;

  @override
  Widget build(BuildContext context) {
    return ContentWrap(
      maxWidth: 760,
      child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('products')
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          final docs = snapshot.data?.docs ?? const [];
          final stockItems = docs
              .where((d) => d.data()['kind'] == 'stock')
              .toList();
          final serviceItems = docs
              .where((d) => d.data()['kind'] != 'stock')
              .toList();

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Services & Stock', style: AppTheme.headline(20)),
                        Text(
                          'Wash packages and bay consumables',
                          style: AppTheme.body(12),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.icon(
                    onPressed: () => _showAddDialog(context),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.onPrimary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(Icons.add, size: 18),
                    label: Text(
                      _showStock ? 'Add stock' : 'Add service',
                      style: AppTheme.label(12, color: AppColors.onPrimary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  onPressed: _addingFoamWash
                      ? null
                      : () => _addFoamWashProducts(context),
                  icon: _addingFoamWash
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.local_car_wash_outlined),
                  label: Text(
                    _addingFoamWash ? 'Adding...' : 'Add Foam wash products',
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(
                    value: false,
                    label: Text('Wash services (${serviceItems.length})'),
                  ),
                  ButtonSegment(
                    value: true,
                    label: Text('Wash stock (${stockItems.length})'),
                  ),
                ],
                selected: {_showStock},
                onSelectionChanged: (s) => setState(() => _showStock = s.first),
              ),
              const SizedBox(height: 16),
              if (snapshot.hasError)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('${snapshot.error}'),
                )
              else if (!snapshot.hasData)
                const Padding(
                  padding: EdgeInsets.all(36),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_showStock) ...[
                if (stockItems.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: EmptyState(
                      icon: Icons.inventory_2_outlined,
                      text: 'No stock items yet',
                    ),
                  )
                else
                  for (final doc in stockItems) ...[
                    Builder(
                      builder: (_) {
                        final data = doc.data();
                        final qty = toNum(data['quantity']);
                        final low = qty > 0 && qty <= 3;
                        final detail = qty > 0
                            ? '$qty remaining · ${money(toNum(data['price']))}'
                            : money(toNum(data['price']));
                        return _StockRow(
                          data['name']?.toString() ?? 'Stock item',
                          detail,
                          low ? 'Low stock' : 'In stock',
                          low,
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                  ],
              ] else ...[
                if (serviceItems.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: EmptyState(
                      icon: Icons.local_car_wash_outlined,
                      text: 'No wash services yet',
                    ),
                  )
                else
                  for (final doc in serviceItems) ...[
                    Builder(
                      builder: (_) {
                        final data = doc.data();
                        final note = data['detail']?.toString() ?? '';
                        return _ServiceRow(
                          data['name']?.toString() ?? 'Service',
                          note.isEmpty ? 'Wash package' : note,
                          money(toNum(data['price'])),
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                  ],
              ],
            ],
          );
        },
      ),
    );
  }

  Future<void> _showAddDialog(BuildContext context) async {
    final isStock = _showStock;
    final result = await showFieldsDialog(
      context,
      title: isStock ? 'Add Stock Item' : 'Add Wash Service',
      fields: [
        const FieldSpec(
          'name',
          'Name',
          required: true,
          icon: Icons.label_outline,
        ),
        const FieldSpec(
          'price',
          'Price',
          numeric: true,
          required: true,
          icon: Icons.currency_rupee,
        ),
        if (isStock)
          const FieldSpec(
            'quantity',
            'Quantity remaining',
            numeric: true,
            icon: Icons.numbers,
          )
        else
          const FieldSpec(
            'detail',
            'Description (optional)',
            icon: Icons.notes,
          ),
      ],
    );
    if (result == null) return;
    await FirebaseFirestore.instance.collection('products').add({
      'name': result['name'],
      'price': num.tryParse(result['price']!) ?? 0,
      'kind': isStock ? 'stock' : 'service',
      if (isStock) 'quantity': num.tryParse(result['quantity'] ?? '') ?? 0,
      if (!isStock) 'detail': result['detail'] ?? '',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> _addFoamWashProducts(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Add Foam wash products'),
        content: const Text(
          'Add the Foam wash Hatchback, SUV, 7seater and Urbania '
          'services. Existing products with the same names will not be added '
          'again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _addingFoamWash = true);
    try {
      final db = FirebaseFirestore.instance;
      final existing = await db.collection('products').get();
      final existingNames = existing.docs
          .map((doc) => doc.data()['name']?.toString().trim())
          .whereType<String>()
          .map((name) => name.toLowerCase())
          .toSet();

      const foamWashProducts = <({String name, num price})>[
        (name: 'Foam wash - Hatchback - 300', price: 300),
        (name: 'Foam wash - Hatchback - 400', price: 400),
        (name: 'Foam wash - Hatchback - 500', price: 500),
        (name: 'Foam wash - SUV - 350', price: 350),
        (name: 'Foam wash - SUV - 450', price: 450),
        (name: 'Foam wash - SUV - 550', price: 550),
        (name: 'Foam wash - 7seater - 400', price: 400),
        (name: 'Foam wash - 7seater - 500', price: 500),
        (name: 'Foam wash - 7seater - 600', price: 600),
        (name: 'Foam wash - Urbania - 800', price: 800),
      ];

      final missing = foamWashProducts
          .where(
            (product) => !existingNames.contains(product.name.toLowerCase()),
          )
          .toList();
      if (missing.isNotEmpty) {
        final batch = db.batch();
        final products = db.collection('products');
        for (final product in missing) {
          batch.set(products.doc(), {
            'name': product.name,
            'price': product.price,
            'kind': 'service',
            'detail': 'Foam wash',
            'createdAt': FieldValue.serverTimestamp(),
          });
        }
        await batch.commit();
      }

      if (!mounted) return;
      ScaffoldMessenger.of(this.context).showSnackBar(
        SnackBar(
          content: Text(
            missing.isEmpty
                ? 'Foam wash products already exist'
                : 'Added ${missing.length} Foam wash products',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(this.context).showSnackBar(
        SnackBar(content: Text('Could not add Foam wash products: $error')),
      );
    } finally {
      if (mounted) setState(() => _addingFoamWash = false);
    }
  }
}

class _StockRow extends StatelessWidget {
  const _StockRow(this.name, this.detail, this.status, this.low);

  final String name;
  final String detail;
  final String status;
  final bool low;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: AppTheme.title(16)),
                  Text(detail, style: AppTheme.body(12)),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: low ? AppColors.expenseBg : AppColors.salesBg,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                status,
                style: AppTheme.label(
                  12,
                  color: low ? AppColors.expenseInk : AppColors.salesBadgeInk,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ServiceRow extends StatelessWidget {
  const _ServiceRow(this.name, this.detail, this.price);

  final String name;
  final String detail;
  final String price;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: AppTheme.title(16)),
                  Text(detail, style: AppTheme.body(12)),
                ],
              ),
            ),
            Text(price, style: AppTheme.title(16, color: AppColors.primary)),
          ],
        ),
      ),
    );
  }
}
