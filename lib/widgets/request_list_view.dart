import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

typedef DocFilter = bool Function(Map<String, dynamic> data);
typedef TrailingBuilder = Widget Function(BuildContext context, DocumentSnapshot doc);

class RequestListView extends StatelessWidget {
  const RequestListView({
    Key? key,
    required this.query,
    this.filter,
    this.emptyText = 'No data',
    this.trailingBuilder,
  }) : super(key: key);

  final Query query;
  final DocFilter? filter;
  final String emptyText;
  final TrailingBuilder? trailingBuilder;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: query.snapshots(),
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(child: Text('Error: ${snap.error}'));
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final rawDocs = snap.data!.docs;
        final docs = rawDocs.where((d) {
          if (filter == null) return true;
          final data = d.data() as Map<String, dynamic>;
          return filter!(data);
        }).toList();

        if (docs.isEmpty) {
          return Center(child: Text(emptyText));
        }

        return ListView.builder(
          itemCount: docs.length,
          itemBuilder: (context, i) {
            final doc = docs[i];
            final data = doc.data() as Map<String, dynamic>;
            final String itemName = (data['itemName'] ?? 'Item').toString();
            final int qty = (data['quantity'] ?? 0) as int;
            final String? requestedBy = data['requestedByEmail'] as String?;
            final Timestamp? ts = data['timestamp'] as Timestamp?;
            final String when = ts != null ? ts.toDate().toLocal().toString().split('.').first : '';

            return Card(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: ListTile(
                title: Text('$itemName — Qty: $qty'),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (requestedBy != null) Text('Requested by: $requestedBy'),
                    if (when.isNotEmpty)
                      Text('Requested at: $when', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                  ],
                ),
                isThreeLine: true,
                trailing: trailingBuilder != null ? trailingBuilder!(context, doc) : null,
              ),
            );
          },
        );
      },
    );
  }
}
