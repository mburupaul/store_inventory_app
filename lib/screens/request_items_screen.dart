import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart'; // for number input filtering

class RequestItemsScreen extends StatefulWidget {
  const RequestItemsScreen({super.key});

  @override
  State<RequestItemsScreen> createState() => _RequestItemsScreenState();
}

// Represents a single request row for one item
class RequestItemRow {
  String? selectedItemId;
  String? selectedItemName;
  String? selectedSubtypeId;
  String? selectedSubtypeName;
  final TextEditingController quantityController = TextEditingController();
  final TextEditingController commentController = TextEditingController(); // New: comment for reason
  List<Map<String, dynamic>> subtypes = [];

  RequestItemRow();
}

class _RequestItemsScreenState extends State<RequestItemsScreen> {
  List<RequestItemRow> _requestRows = [RequestItemRow()];
  bool _isSubmitting = false;

  // Load subtypes for an item if it has variations
  Future<void> _loadSubtypes(RequestItemRow row) async {
    if (row.selectedItemId == null) return;
    final itemDoc = await FirebaseFirestore.instance
        .collection('inventory')
        .doc(row.selectedItemId)
        .get();
    final data = itemDoc.data();
    if (data != null && data['unit'] == 'varied') {
      final subSnap = await itemDoc.reference.collection('subtypes').get();
      row.subtypes = subSnap.docs.map((s) {
        return {
          'id': s.id,
          'name': s.id,
        };
      }).toList();
      row.selectedSubtypeId = null;
      row.selectedSubtypeName = null;
    } else {
      row.subtypes = [];
      row.selectedSubtypeId = null;
      row.selectedSubtypeName = null;
    }
  }

  // Save all requests to Firestore
  Future<void> _submitRequests() async {
    // Validate all rows
    for (var row in _requestRows) {
      if (row.selectedItemId == null || row.quantityController.text.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select an item and quantity for all rows')),
        );
        return;
      }
    }

    setState(() => _isSubmitting = true);

    final user = FirebaseAuth.instance.currentUser;

    // Loop through and save each request
    for (var row in _requestRows) {
      await FirebaseFirestore.instance.collection('requests').add({
        'itemId': row.selectedItemId,
        'itemName': row.selectedItemName,
        'subtypeId': row.selectedSubtypeId,
        'subtypeName': row.selectedSubtypeName,
        'quantity': int.tryParse(row.quantityController.text) ?? 0,
        'comment': row.commentController.text.trim(), // New: store comment/reason
        'requestedBy': user?.uid,
        'requestedByEmail': user?.email,
        'status': 'pending',
        'timestamp': FieldValue.serverTimestamp(),
      });
    }

    // Reset the form after submission
    setState(() {
      _isSubmitting = false;
      _requestRows = [RequestItemRow()];
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Requests submitted successfully')),
    );
  }

  void _addNewRow() {
    setState(() {
      _requestRows.add(RequestItemRow());
    });
  }

  void _removeRow(int index) {
    setState(() {
      _requestRows.removeAt(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Request Items')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance.collection('inventory').snapshots(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) return const CircularProgressIndicator();
                  final items = snapshot.data!.docs;

                  return ListView.builder(
                    itemCount: _requestRows.length,
                    itemBuilder: (context, index) {
                      final row = _requestRows[index];
                      return Card(
                        margin: const EdgeInsets.symmetric(vertical: 8),
                        child: Padding(
                          padding: const EdgeInsets.all(12.0),
                          child: Column(
                            children: [
                              // Item selection
                              Row(
                                children: [
                                  Expanded(
                                    child: DropdownButtonFormField<String>(
                                      decoration: const InputDecoration(labelText: 'Select Item'),
                                      value: row.selectedItemId,
                                      items: items.map((doc) {
                                        return DropdownMenuItem<String>(
                                          value: doc.id,
                                          child: Text(doc.id),
                                          onTap: () {
                                            row.selectedItemName = doc.id;
                                          },
                                        );
                                      }).toList(),
                                      onChanged: (value) async {
                                        setState(() {
                                          row.selectedItemId = value;
                                        });
                                        await _loadSubtypes(row);
                                        setState(() {}); // refresh subtypes
                                      },
                                    ),
                                  ),
                                  if (_requestRows.length > 1)
                                    IconButton(
                                      icon: const Icon(Icons.remove_circle, color: Colors.red),
                                      onPressed: () => _removeRow(index),
                                    ),
                                ],
                              ),

                              // Subtype selection
                              if (row.subtypes.isNotEmpty)
                                DropdownButtonFormField<String>(
                                  decoration: const InputDecoration(labelText: 'Select Subtype'),
                                  value: row.selectedSubtypeId,
                                  items: row.subtypes.map((s) {
                                    return DropdownMenuItem<String>(
                                      value: s['id'],
                                      child: Text(s['name']),
                                      onTap: () {
                                        row.selectedSubtypeName = s['name'];
                                      },
                                    );
                                  }).toList(),
                                  onChanged: (value) {
                                    final subtype = row.subtypes.firstWhere((s) => s['id'] == value);
                                    setState(() {
                                      row.selectedSubtypeId = value;
                                      row.selectedSubtypeName = subtype['name'];
                                    });
                                  },
                                ),
                              const SizedBox(height: 8),

                              // Quantity (numbers only)
                              TextField(
                                controller: row.quantityController,
                                decoration: const InputDecoration(
                                  labelText: 'Quantity',
                                  border: OutlineInputBorder(),
                                ),
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly
                                ], // Only allow numbers
                              ),
                              const SizedBox(height: 8),

                              // Comment / Reason
                              TextField(
                                controller: row.commentController,
                                decoration: const InputDecoration(
                                  labelText: 'Reason / Comment',
                                  border: OutlineInputBorder(),
                                ),
                                maxLines: 2,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _addNewRow,
              child: const Text('Add Another Item'),
            ),
            const SizedBox(height: 16),
            _isSubmitting
                ? const CircularProgressIndicator()
                : ElevatedButton(
              onPressed: _submitRequests,
              child: const Text('Submit All Requests'),
            ),
          ],
        ),
      ),
    );
  }
}
