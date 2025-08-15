import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'dart:math' as math;

class ApprovedRequestsScreen extends StatelessWidget {
  const ApprovedRequestsScreen({Key? key}) : super(key: key);

  Future<String> _getUserEmail(String userId) async {
    try {
      if (userId.isEmpty) return 'Unknown';

      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .get();

      if (userDoc.exists && userDoc.data()?['email'] != null) {
        return userDoc.data()!['email'];
      }

      if (userId == FirebaseAuth.instance.currentUser?.uid) {
        return FirebaseAuth.instance.currentUser?.email ?? 'Unknown';
      }

      return userId;
    } catch (e) {
      debugPrint('Error getting user email: $e');
      return 'Unknown';
    }
  }

  Future<int> _getTotalStock(DocumentSnapshot itemSnapshot) async {
    final data = itemSnapshot.data() as Map<String, dynamic>? ?? {};
    int totalQuantity = 0;

    totalQuantity += (data['quantity'] as num? ?? 0).toInt();

    final subtypesSnapshot =
    await itemSnapshot.reference.collection('subtypes').get();

    for (var subtypeDoc in subtypesSnapshot.docs) {
      final subtypeData = subtypeDoc.data();
      totalQuantity += (subtypeData['quantity'] as num? ?? 0).toInt();
    }
    return totalQuantity;
  }

  Future<void> dispatchItem(
      BuildContext context, String requestId, int quantity, String itemId) async {
    try {
      final itemRef =
      FirebaseFirestore.instance.collection('inventory').doc(itemId);
      final itemSnapshot = await itemRef.get();

      if (!itemSnapshot.exists) throw Exception('Item not found in inventory');

      final totalStock = await _getTotalStock(itemSnapshot);
      if (totalStock < quantity) {
        throw Exception('Insufficient stock. Available: $totalStock');
      }

      int remainingToDeduct = quantity;
      final mainData = itemSnapshot.data() as Map<String, dynamic>? ?? {};

      // Main item deduction
      final mainStock = (mainData['quantity'] as num? ?? 0).toInt();
      if (mainStock >= remainingToDeduct) {
        await itemRef
            .update({'quantity': FieldValue.increment(-remainingToDeduct)});
        remainingToDeduct = 0;
      } else if (mainStock > 0) {
        await itemRef
            .update({'quantity': FieldValue.increment(-mainStock)});
        remainingToDeduct -= mainStock;
      }

      // Subtype deduction
      if (remainingToDeduct > 0) {
        final subtypesSnapshot = await itemRef.collection('subtypes').get();
        for (var subtypeDoc in subtypesSnapshot.docs) {
          if (remainingToDeduct <= 0) break;
          final subtypeQty = (subtypeDoc.data()['quantity'] as num? ?? 0).toInt();
          if (subtypeQty > 0) {
            final deduction = math.min(remainingToDeduct, subtypeQty);
            await subtypeDoc.reference.update({
              'quantity': FieldValue.increment(-deduction)
            });
            remainingToDeduct -= deduction;
          }
        }
      }

      await FirebaseFirestore.instance
          .collection('requests')
          .doc(requestId)
          .update({
        'status': 'dispatched',
        'dispatchTimestamp': FieldValue.serverTimestamp(),
        'dispatchedQuantity': quantity,
        'dispatchedBy': FirebaseAuth.instance.currentUser?.uid ?? '',
      });

      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Item dispatched successfully')));
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Dispatch failed: $e')));
    }
  }

  Future<void> updateDispatchedQuantity(
      BuildContext context, String requestId, int currentQuantity) async {
    final newQuantity = await showDialog<int>(
      context: context,
      builder: (context) {
        final controller =
        TextEditingController(text: currentQuantity.toString());
        return AlertDialog(
          title: const Text('Update Quantity'),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Quantity to dispatch',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel')),
            TextButton(
              onPressed: () {
                final quantity =
                    int.tryParse(controller.text) ?? currentQuantity;
                if (quantity > 0) {
                  Navigator.pop(context, quantity);
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text('Please enter a valid quantity')));
                }
              },
              child: const Text('Update'),
            ),
          ],
        );
      },
    );

    if (newQuantity != null && newQuantity != currentQuantity) {
      try {
        await FirebaseFirestore.instance
            .collection('requests')
            .doc(requestId)
            .update({'quantity': newQuantity});

        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Quantity updated successfully')));
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to update quantity: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Approved Requests'),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('requests')
            .where('status', isEqualTo: 'approved')
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          var approvedRequests = snapshot.data?.docs ?? [];

          // Sort locally by approvedAt instead of Firestore ordering
          approvedRequests.sort((a, b) {
            final aTime = a['approvedAt']?.toDate();
            final bTime = b['approvedAt']?.toDate();
            if (aTime == null && bTime == null) return 0;
            if (aTime == null) return 1;
            if (bTime == null) return -1;
            return bTime.compareTo(aTime);
          });

          if (approvedRequests.isEmpty) {
            return const Center(child: Text('No approved requests found'));
          }

          return ListView.builder(
            padding: const EdgeInsets.all(8),
            itemCount: approvedRequests.length,
            itemBuilder: (context, index) {
              final requestDoc = approvedRequests[index];
              final requestData = requestDoc.data() as Map<String, dynamic>;
              final requestId = requestDoc.id;
              final itemId = requestData['itemId']?.toString() ?? '';
              final quantity = (requestData['quantity'] as num? ?? 0).toInt();
              final requestedBy = requestData['requestedBy']?.toString() ?? '';
              final approvedBy = requestData['approvedBy']?.toString() ?? '';
              final subtypeName = requestData['subtypeName']?.toString();
              final subtypeId = requestData['subtypeId']?.toString();

              return FutureBuilder<List<String>>(
                future: Future.wait(
                    [_getUserEmail(requestedBy), _getUserEmail(approvedBy)]),
                builder: (context, emailSnapshot) {
                  final requesterEmail = emailSnapshot.data?[0] ?? requestedBy;
                  final approverEmail = emailSnapshot.data?[1] ?? approvedBy;

                  return Card(
                    margin: const EdgeInsets.all(8),
                    elevation: 3,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  requestData['itemName']?.toString() ??
                                      'Unnamed Item',
                                  style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold),
                                ),
                              ),
                              if (requestData['approvedAt'] != null)
                                Text(
                                  DateFormat('MMM d, y').format(
                                      requestData['approvedAt'].toDate()),
                                  style: const TextStyle(
                                      fontSize: 12, color: Colors.grey),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          // Show subtype if it exists
                          if (subtypeName != null && subtypeName.isNotEmpty)
                            Text(
                              'Subtype: $subtypeName',
                              style: const TextStyle(fontSize: 16),
                            ),
                          if (subtypeName != null && subtypeName.isNotEmpty)
                            const SizedBox(height: 4),
                          Text('Quantity: $quantity',
                              style: const TextStyle(fontSize: 16)),
                          const SizedBox(height: 8),
                          Text('Requested by: $requesterEmail'),
                          const SizedBox(height: 4),
                          Text('Approved by: $approverEmail'),
                          if (requestData['comment'] != null &&
                              requestData['comment'].toString().isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Reason/Comment:',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold)),
                                  Text(requestData['comment']),
                                ],
                              ),
                            ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.edit,
                                    color: Colors.blue),
                                onPressed: () => updateDispatchedQuantity(
                                    context, requestId, quantity),
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.green,
                                ),
                                onPressed: () => dispatchItem(context, requestId,
                                    quantity, itemId),
                                child: const Text(
                                  'Dispatch Items',
                                  style: TextStyle(color: Colors.white),
                                ),
                              ),
                            ],
                          )
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}