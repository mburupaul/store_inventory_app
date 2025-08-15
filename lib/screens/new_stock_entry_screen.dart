import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'router_scanner_screen.dart';

class NewStockEntryScreen extends StatefulWidget {
  const NewStockEntryScreen({Key? key}) : super(key: key);

  @override
  State<NewStockEntryScreen> createState() => _NewStockEntryScreenState();
}

class _NewStockEntryScreenState extends State<NewStockEntryScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _quantityController = TextEditingController();

  String? _selectedItemId;
  String? _selectedItemName;
  String? _selectedSubtypeId;
  String? _selectedSubtypeName;
  List<Map<String, dynamic>> _subtypes = [];
  bool _isSubmitting = false;

  // Load subtypes if the item has them
  Future<void> _loadSubtypes(String itemId) async {
    final itemDoc = await _firestore.collection('inventory').doc(itemId).get();
    final data = itemDoc.data();
    if (data != null && data['unit'] == 'varied') {
      final subSnap = await itemDoc.reference.collection('subtypes').get();
      _subtypes = subSnap.docs.map((s) {
        return {
          'id': s.id,
          'name': s.id,
          'serialNumbers': List<String>.from(s.data()['serialNumbers'] ?? [])
        };
      }).toList();
      _selectedSubtypeId = null;
      _selectedSubtypeName = null;
    } else {
      _subtypes = [];
      _selectedSubtypeId = null;
      _selectedSubtypeName = null;
    }
  }

  // Save non-router stock
  Future<void> _saveStock() async {
    if (_selectedItemId == null ||
        (_subtypes.isNotEmpty && _selectedSubtypeId == null) ||
        (_selectedItemName?.toLowerCase() != 'router' && _quantityController.text.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select item, subtype (if any) and quantity')),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final itemRef = _firestore.collection('inventory').doc(_selectedItemId);

      if (_subtypes.isNotEmpty && _selectedItemName?.toLowerCase() != 'router') {
        final subtypeRef = itemRef.collection('subtypes').doc(_selectedSubtypeId);
        final subtypeSnap = await subtypeRef.get();
        final currentQty = (subtypeSnap.data()?['quantity'] ?? 0) as int;
        final int quantityToAdd = int.tryParse(_quantityController.text.trim()) ?? 0;

        await subtypeRef.update({'quantity': currentQty + quantityToAdd});

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Added $quantityToAdd x $_selectedSubtypeName')),
        );
      } else if (_subtypes.isEmpty && _selectedItemName?.toLowerCase() != 'router') {
        final itemSnap = await itemRef.get();
        final currentQty = (itemSnap.data()?['quantity'] ?? 0) as int;
        final int quantityToAdd = int.tryParse(_quantityController.text.trim()) ?? 0;

        await itemRef.update({
          'quantity': currentQty + quantityToAdd,
          'lastUpdated': FieldValue.serverTimestamp(),
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Added $quantityToAdd x $_selectedItemName')),
        );
      }

      // Reset fields
      _selectedItemId = null;
      _selectedItemName = null;
      _selectedSubtypeId = null;
      _selectedSubtypeName = null;
      _subtypes = [];
      _quantityController.clear();
      setState(() {});
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to save stock: $e')));
    } finally {
      setState(() => _isSubmitting = false);
    }
  }

  // Open router scanner and store serials inside selected router model
  Future<void> _openRouterScanner() async {
    if (_selectedItemId == null || _selectedSubtypeId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select router model first')),
      );
      return;
    }

    // Pass parentId and modelId to RouterScannerScreen
    final List<String>? scannedSerials = await Navigator.push<List<String>>(
      context,
      MaterialPageRoute(
        builder: (context) => RouterScannerScreen(
          parentId: _selectedItemId!,   // Inventory document ID
          modelId: _selectedSubtypeId!, // Subtype/model ID
        ),
      ),
    );

    // Reset selection after scanning
    if (scannedSerials != null && scannedSerials.isNotEmpty) {
      _selectedItemId = null;
      _selectedItemName = null;
      _selectedSubtypeId = null;
      _selectedSubtypeName = null;
      _subtypes = [];
      setState(() {});
    }
  }

  @override
  void dispose() {
    _quantityController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add New Stock')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: StreamBuilder<QuerySnapshot>(
          stream: _firestore.collection('inventory').snapshots(),
          builder: (context, snapshot) {
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
            final items = snapshot.data!.docs;

            return Form(
              key: _formKey,
              child: ListView(
                children: [
                  // Item selection
                  DropdownButtonFormField<String>(
                    decoration: const InputDecoration(
                      labelText: 'Select Item',
                      border: OutlineInputBorder(),
                    ),
                    value: _selectedItemId,
                    items: items.map((doc) {
                      return DropdownMenuItem<String>(
                        value: doc.id,
                        child: Text(doc.id),
                        onTap: () => _selectedItemName = doc.id,
                      );
                    }).toList(),
                    onChanged: (value) async {
                      _selectedItemId = value;
                      await _loadSubtypes(value!);
                      setState(() {});
                    },
                    validator: (value) => value == null ? 'Please select an item' : null,
                  ),
                  const SizedBox(height: 16),

                  // Subtype selection
                  if (_subtypes.isNotEmpty)
                    DropdownButtonFormField<String>(
                      decoration: const InputDecoration(
                        labelText: 'Select Subtype / Router Model',
                        border: OutlineInputBorder(),
                      ),
                      value: _selectedSubtypeId,
                      items: _subtypes.map((s) {
                        return DropdownMenuItem<String>(
                          value: s['id'],
                          child: Text(s['name']),
                          onTap: () => _selectedSubtypeName = s['name'],
                        );
                      }).toList(),
                      onChanged: (value) {
                        final subtype = _subtypes.firstWhere((s) => s['id'] == value);
                        _selectedSubtypeId = value;
                        _selectedSubtypeName = subtype['name'];
                        setState(() {});
                      },
                      validator: (value) => value == null ? 'Please select a subtype' : null,
                    ),
                  const SizedBox(height: 16),

                  // Quantity for non-routers only
                  if (_selectedItemName?.toLowerCase() != 'router')
                    TextFormField(
                      controller: _quantityController,
                      decoration: const InputDecoration(
                        labelText: 'Quantity',
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.number,
                      validator: (value) {
                        final qty = int.tryParse(value ?? '');
                        if (qty == null || qty <= 0) return 'Enter a valid quantity';
                        return null;
                      },
                    ),
                  const SizedBox(height: 24),

                  // Router scanner button
                  if (_selectedItemName?.toLowerCase() == 'router' &&
                      _selectedSubtypeId != null)
                    ElevatedButton.icon(
                      icon: const Icon(Icons.qr_code_scanner),
                      label: const Text('Scan Router'),
                      onPressed: _openRouterScanner,
                    ),
                  const SizedBox(height: 24),

                  // Save stock button
                  ElevatedButton(
                    onPressed: _isSubmitting ? null : _saveStock,
                    child: _isSubmitting
                        ? const SizedBox(
                      height: 20,
                      width: 20,
                      child:
                      CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                        : const Text('Save Stock'),
                    style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
