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

class BillingPage extends StatelessWidget {
  const BillingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ContentWrap(
      child: Column(
        children: [
          PageHeader(
            title: 'Billing',
            subtitle: 'Create bills and see recent sales',
            action: FilledButton.icon(
              onPressed: () => _showCreate(context),
              icon: const Icon(Icons.add),
              label: const Text('Create Bill'),
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('purchases')
                  .orderBy('createdAt', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(child: Text('${snapshot.error}'));
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snapshot.data!.docs;
                if (docs.isEmpty) {
                  return const EmptyState(
                    icon: Icons.receipt_long_outlined,
                    text: 'No bills yet',
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: docs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final d = docs[i].data();
                    final ts = d['createdAt'];
                    final when = ts is Timestamp
                        ? fmtDateTime(ts.toDate().toLocal())
                        : 'Just now';
                    return Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6,
                        ),
                        leading: CircleAvatar(
                          backgroundColor: AppColors.success.withValues(
                            alpha: 0.12,
                          ),
                          child: const Icon(
                            Icons.receipt_long,
                            color: AppColors.success,
                          ),
                        ),
                        title: Text(
                          '${d['productName'] ?? 'Product'} × ${d['quantity']}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text('${d['accountName'] ?? '-'}\n$when'),
                        isThreeLine: true,
                        trailing: Text(
                          money(toNum(d['total'])),
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showCreate(BuildContext context) async {
    final db = FirebaseFirestore.instance;
    final accounts = await db.collection('accounts').get();
    final products = await db.collection('products').get();
    if (!context.mounted) return;

    final r = await showDialog<_BillResult>(
      context: context,
      builder: (_) =>
          _BillDialog(accounts: accounts.docs, products: products.docs),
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

class _BillDialog extends StatefulWidget {
  const _BillDialog({required this.accounts, required this.products});

  final List<QueryDocumentSnapshot<Map<String, dynamic>>> accounts;
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> products;

  @override
  State<_BillDialog> createState() => _BillDialogState();
}
