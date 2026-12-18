part of '../main.dart';

class ExpensesPage extends StatelessWidget {
  const ExpensesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ContentWrap(
      child: Column(
        children: [
          PageHeader(
            title: 'Expenses',
            action: FilledButton.icon(
              onPressed: () => _showCreate(context),
              icon: const Icon(Icons.add),
              label: const Text('Add Expense'),
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('expenses')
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
                    icon: Icons.payments_outlined,
                    text: 'No expenses yet',
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: docs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final d = docs[i].data();
                    final ts = d['createdAt'];
                    final note = d['note']?.toString() ?? '';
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
                          backgroundColor: AppColors.warning.withValues(
                            alpha: 0.12,
                          ),
                          child: const Icon(
                            Icons.payments_outlined,
                            color: AppColors.warning,
                          ),
                        ),
                        title: Text(
                          d['category']?.toString() ?? 'Expense',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(note.isEmpty ? when : '$note\n$when'),
                        isThreeLine: note.isNotEmpty,
                        trailing: Text(
                          '- ${money(toNum(d['amount']))}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.error,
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
    final r = await showFieldsDialog(
      context,
      title: 'Add Expense',
      fields: const [
        FieldSpec(
          'category',
          'Category',
          required: true,
          icon: Icons.category_outlined,
        ),
        FieldSpec(
          'amount',
          'Amount',
          numeric: true,
          required: true,
          icon: Icons.currency_rupee,
        ),
        FieldSpec('note', 'Note', icon: Icons.notes),
      ],
    );
    if (r == null) return;
    await FirebaseFirestore.instance.collection('expenses').add({
      'category': r['category'],
      'amount': num.tryParse(r['amount']!) ?? 0,
      'note': r['note'],
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
