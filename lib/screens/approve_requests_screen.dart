import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class ApproveRequestsScreen extends StatelessWidget {
  final FirebaseFirestore firestore;
  final bool showAsTab;

  // Remove const constructor since we're initializing with non-constant value
  ApproveRequestsScreen({this.showAsTab = false, Key? key})
      : firestore = FirebaseFirestore.instance,
        super(key: key);

  Future<void> approveRequest(String requestId) async {
    await firestore.collection('requests').doc(requestId).update({
      'status': 'approved',
      'approvedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> rejectRequest(String requestId) async {
    await firestore.collection('requests').doc(requestId).update({
      'status': 'rejected',
      'rejectedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: showAsTab ? null : AppBar(title: const Text('Approve Requests')),
      body: StreamBuilder<QuerySnapshot>(
        stream: firestore
            .collection('requests')
            .where('status', isEqualTo: 'pending')
            .orderBy('timestamp', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

          final requests = snapshot.data!.docs;
          if (requests.isEmpty) {
            return const Center(child: Text('No pending requests'));
          }

          return ListView.builder(
            padding: const EdgeInsets.all(8),
            itemCount: requests.length,
            itemBuilder: (context, index) {
              final req = requests[index];
              final data = req.data() as Map<String, dynamic>;
              final timestamp = data['timestamp'] as Timestamp?;
              final date = timestamp?.toDate();

              return Card(
                margin: const EdgeInsets.symmetric(vertical: 8),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        data['itemName'] ?? 'Unknown Item',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text('Quantity: ${data['quantity']}'),
                      if (data['subtypeName'] != null)
                        Text('Subtype: ${data['subtypeName']}'),
                      const SizedBox(height: 8),
                      Text(
                        'Requested by: ${data['requestedByEmail'] ?? 'Unknown'}',
                        style: const TextStyle(fontStyle: FontStyle.italic),
                      ),
                      if (date != null)
                        Text(
                          'Requested on: ${DateFormat('MMM dd, yyyy - hh:mm a').format(date)}',
                          style: const TextStyle(color: Colors.grey, fontSize: 12),
                        ),
                      if (data['comment'] != null && data['comment'].toString().isNotEmpty)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 8),
                            const Text(
                              'Reason/Comment:',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                            Text(data['comment']),
                          ],
                        ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          ElevatedButton(
                            child: const Text('Reject'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red,
                            ),
                            onPressed: () async {
                              await rejectRequest(req.id);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Request rejected')),
                              );
                            },
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            child: const Text('Approve'),
                            onPressed: () async {
                              await approveRequest(req.id);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Request approved')),
                              );
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}