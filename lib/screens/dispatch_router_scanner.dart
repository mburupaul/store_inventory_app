import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class DispatchRouterScanner extends StatefulWidget {
  final String parentId; // Inventory document ID
  final String? modelId; // Optional router model/subtype ID
  final String? requestId; // Optional request link
  final int maxQuantity;
  final String itemName;

  const DispatchRouterScanner({
    Key? key,
    required this.parentId,
    required this.maxQuantity,
    required this.itemName,
    this.requestId,
    this.modelId, required String itemId,
  }) : super(key: key);

  @override
  State<DispatchRouterScanner> createState() => _DispatchRouterScannerState();
}

class _DispatchRouterScannerState extends State<DispatchRouterScanner> {
  final TextEditingController _serialController = TextEditingController();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  List<Map<String, dynamic>> _subtypes = [];
  String? _selectedSubtypeId;
  String? _selectedSubtypeName;

  final List<String> _scannedSerials = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadSubtypes();
  }

  Future<void> _loadSubtypes() async {
    final subSnap = await _firestore
        .collection('inventory')
        .doc(widget.parentId)
        .collection('subtypes')
        .get();

    _subtypes = subSnap.docs.map((s) {
      return {
        'id': s.id,
        'name': s.id,
        'serialNumbers':
        List<String>.from(s.data()['serialNumbers'] ?? []),
      };
    }).toList();

    // Auto-select if modelId provided
    if (widget.modelId != null &&
        _subtypes.any((s) => s['id'] == widget.modelId)) {
      _selectedSubtypeId = widget.modelId;
      _selectedSubtypeName =
      _subtypes.firstWhere((s) => s['id'] == widget.modelId)['name'];
    }

    setState(() {});
  }

  Future<void> _handleScan(String serial) async {
    if (_selectedSubtypeId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select router model first')),
      );
      return;
    }
    if (_scannedSerials.contains(serial)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This serial has already been scanned')),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      // Check if serial exists in this model's inventory
      final subtypeDoc = await _firestore
          .collection('inventory')
          .doc(widget.parentId)
          .collection('subtypes')
          .doc(_selectedSubtypeId)
          .get();

      final serialList =
      List<String>.from(subtypeDoc.data()?['serialNumbers'] ?? []);

      if (!serialList.contains(serial)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Serial not found in inventory')),
        );
        return;
      }

      // Add to scanned list
      setState(() {
        _scannedSerials.add(serial);
      });

      _serialController.clear();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error scanning: $e')),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _completeDispatch() async {
    if (_selectedSubtypeId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select router model first')),
      );
      return;
    }
    if (_scannedSerials.length != widget.maxQuantity) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'Scan all ${widget.maxQuantity} routers before completing'),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final subtypeRef = _firestore
          .collection('inventory')
          .doc(widget.parentId)
          .collection('subtypes')
          .doc(_selectedSubtypeId);

      final subtypeDoc = await subtypeRef.get();
      final serialList =
      List<String>.from(subtypeDoc.data()?['serialNumbers'] ?? []);

      // Remove scanned serials
      serialList.removeWhere((s) => _scannedSerials.contains(s));

      final batch = _firestore.batch();
      batch.update(subtypeRef, {'serialNumbers': serialList});

      // Link dispatch to request if provided
      if (widget.requestId != null && widget.requestId!.isNotEmpty) {
        batch.update(
          _firestore.collection('requests').doc(widget.requestId),
          {
            'status': 'dispatched',
            'dispatchTimestamp': FieldValue.serverTimestamp(),
            'dispatchedSerials': _scannedSerials,
            'dispatchedBy': FirebaseAuth.instance.currentUser?.uid ?? '',
          },
        );
      }

      await batch.commit();

      Navigator.pop(context, true); // success
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Dispatch failed: $e')),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar:
      AppBar(title: Text('Dispatch ${widget.itemName} Routers')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            DropdownButtonFormField<String>(
              decoration: const InputDecoration(
                labelText: 'Select Router Model',
                border: OutlineInputBorder(),
              ),
              value: _selectedSubtypeId,
              items: _subtypes.map((s) {
                return DropdownMenuItem<String>(
                  value: s['id'],
                  child: Text(s['name']),
                  onTap: () {
                    _selectedSubtypeName = s['name'];
                  },
                );
              }).toList(),
              onChanged: (value) {
                setState(() {
                  _selectedSubtypeId = value;
                });
              },
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _serialController,
              decoration: InputDecoration(
                labelText: 'Enter Router Serial',
                suffixIcon: IconButton(
                  icon: const Icon(Icons.qr_code_scanner),
                  onPressed: () {
                    if (_serialController.text.isNotEmpty) {
                      _handleScan(_serialController.text.trim());
                    }
                  },
                ),
              ),
              onSubmitted: (value) {
                if (value.isNotEmpty) {
                  _handleScan(value.trim());
                }
              },
            ),
            const SizedBox(height: 16),
            Expanded(
              child: ListView.builder(
                itemCount: _scannedSerials.length,
                itemBuilder: (context, index) {
                  return ListTile(
                    leading: const Icon(Icons.router),
                    title: Text(_scannedSerials[index]),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () {
                        setState(() {
                          _scannedSerials.removeAt(index);
                        });
                      },
                    ),
                  );
                },
              ),
            ),
            ElevatedButton(
              onPressed: _isLoading ? null : _completeDispatch,
              child: _isLoading
                  ? const CircularProgressIndicator()
                  : const Text('Complete Dispatch'),
            ),
          ],
        ),
      ),
    );
  }
}
