import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'dispatch_router_scanner.dart';

class DispatchItemsScreen extends StatefulWidget {
  const DispatchItemsScreen({Key? key}) : super(key: key);

  @override
  State<DispatchItemsScreen> createState() => _DispatchItemsScreenState();
}

class _DispatchItemsScreenState extends State<DispatchItemsScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _quantityController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();

  String? _selectedRequestId;
  String? _selectedItemId;
  String? _selectedItemName;
  String? _selectedSubtypeId;
  String? _selectedSubtypeName;
  List<Map<String, dynamic>> _subtypes = [];
  int _requestedQuantity = 0;
  bool _isRouter = false;
  bool _isSubmitting = false;
  bool _hasVariedSubtypes = false;

  @override
  void initState() {
    super.initState();
    _loadCurrentUserEmail();
  }

  Future<void> _loadCurrentUserEmail() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null && _emailController.text.isEmpty) {
      _emailController.text = user.email ?? 'Unknown';
    }
  }

  Future<String> _getUserEmail(String userId) async {
    try {
      if (userId.isEmpty) return 'Unknown';
      final userDoc = await _firestore.collection('users').doc(userId).get();
      if (userDoc.exists && userDoc.data()?['email'] != null) {
        return userDoc.data()!['email'];
      }
      return userId;
    } catch (_) {
      return 'Unknown';
    }
  }

  Future<List<QueryDocumentSnapshot>> _fetchApprovedRequests() async {
    final snapshot = await _firestore
        .collection('requests')
        .where('status', isEqualTo: 'approved')
        .get();
    return snapshot.docs;
  }

  Future<void> _loadSubtypes(String itemId) async {
    final itemDoc = await _firestore.collection('inventory').doc(itemId).get();
    final data = itemDoc.data();

    if (data != null) {
      _isRouter = data['itemType'] == 'router';
      _hasVariedSubtypes = data['unit'] == 'varied';

      if (_hasVariedSubtypes) {
        final subSnap = await itemDoc.reference.collection('subtypes').get();
        _subtypes = subSnap.docs.map((s) {
          return {
            'id': s.id,
            'name': s.id,
            'serialNumbers': List<String>.from(s.data()['serialNumbers'] ?? []),
            'quantity': (s.data()['quantity'] ?? 0).toInt(),
          };
        }).toList();
      } else {
        _subtypes = [];
      }
    } else {
      _subtypes = [];
      _hasVariedSubtypes = false;
      _isRouter = false;
    }

    _selectedSubtypeId = null;
    _selectedSubtypeName = null;
    setState(() {});
  }

  void _onRequestSelected(QueryDocumentSnapshot requestDoc) async {
    final data = requestDoc.data() as Map<String, dynamic>;
    setState(() {
      _selectedRequestId = requestDoc.id;
      _selectedItemId = data['itemId']?.toString();
      _selectedItemName = data['itemName']?.toString();
      _requestedQuantity = (data['quantity'] as num?)?.toInt() ?? 0;
      _quantityController.text = _requestedQuantity.toString();
    });

    final requesterId = data['requestedBy']?.toString() ?? '';
    _emailController.text = await _getUserEmail(requesterId);

    if (_selectedItemId != null) {
      await _loadSubtypes(_selectedItemId!);

      // Auto-handle router scanning if this is a router request with specified subtype
      if (_isRouter && data['subtype'] != null && _subtypes.isNotEmpty) {
        final requestedSubtype = data['subtype'].toString();
        if (_subtypes.any((s) => s['id'] == requestedSubtype)) {
          setState(() {
            _selectedSubtypeId = requestedSubtype;
            _selectedSubtypeName = requestedSubtype;
          });

          // Small delay to let UI update before navigation
          await Future.delayed(const Duration(milliseconds: 100));
          _dispatchItem();
        }
      }
    }
  }

  void _onItemSelected(QueryDocumentSnapshot itemDoc) async {
    final data = itemDoc.data() as Map<String, dynamic>;
    setState(() {
      _selectedRequestId = null;
      _selectedItemId = itemDoc.id;
      _selectedItemName = data['name'] ?? '';
      _requestedQuantity = 0;
      _quantityController.clear();
    });

    await _loadSubtypes(itemDoc.id);
    _loadCurrentUserEmail();
  }

  Future<void> _dispatchItem() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedItemId == null) return;
    if (_hasVariedSubtypes && _selectedSubtypeId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a subtype/model')),
      );
      return;
    }

    final int quantity = int.parse(_quantityController.text.trim());
    final String email = _emailController.text.trim();

    setState(() => _isSubmitting = true);

    try {
      if (_isRouter) {
        // Handle router dispatch with serial scanning
        final success = await Navigator.push<bool>(
          context,
          MaterialPageRoute(
            builder: (context) => DispatchRouterScanner(
              parentId: _selectedItemId!,
              modelId: _selectedSubtypeId!,
              maxQuantity: quantity,
              itemName: _selectedItemName ?? 'Router',
              requestId: _selectedRequestId, itemId: '',
            ),
          ),
        );

        if (success == true) {
          _resetForm();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Routers dispatched successfully')),
          );
        }
      } else {
        // Handle regular item dispatch (existing code remains unchanged)
        final batch = _firestore.batch();
        final itemRef = _firestore.collection('inventory').doc(_selectedItemId);

        if (_hasVariedSubtypes) {
          final subtypeRef = itemRef.collection('subtypes').doc(_selectedSubtypeId);
          final subtypeDoc = await subtypeRef.get();
          final currentQty = (subtypeDoc.data()?['quantity'] ?? 0).toInt();

          if (quantity > currentQty) {
            throw Exception('Insufficient stock. Available: $currentQty');
          }

          batch.update(subtypeRef, {
            'quantity': FieldValue.increment(-quantity),
            'lastUpdated': FieldValue.serverTimestamp(),
          });
        } else {
          final itemDoc = await itemRef.get();
          final currentQty = (itemDoc.data()?['quantity'] ?? 0).toInt();

          if (quantity > currentQty) {
            throw Exception('Insufficient stock. Available: $currentQty');
          }

          batch.update(itemRef, {
            'quantity': FieldValue.increment(-quantity),
            'lastUpdated': FieldValue.serverTimestamp(),
          });
        }

        batch.set(_firestore.collection('dispatches').doc(), {
          'itemId': _selectedItemId,
          'itemName': _selectedItemName,
          'subtypeId': _selectedSubtypeId,
          'subtypeName': _selectedSubtypeName,
          'quantity': quantity,
          'employeeEmail': email,
          'dispatchedAt': FieldValue.serverTimestamp(),
          'requestId': _selectedRequestId,
          'isRouter': _isRouter,
        });

        if (_selectedRequestId != null) {
          batch.update(
            _firestore.collection('requests').doc(_selectedRequestId),
            {
              'status': 'dispatched',
              'dispatchTimestamp': FieldValue.serverTimestamp(),
              'dispatchedBy': FirebaseAuth.instance.currentUser?.uid ?? '',
              if (_hasVariedSubtypes) 'dispatchedSubtype': _selectedSubtypeId,
            },
          );
        }

        await batch.commit();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Dispatched $quantity x $_selectedItemName')),
        );
        _resetForm();
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Dispatch failed: ${e.toString()}')),
      );
    } finally {
      setState(() => _isSubmitting = false);
    }
  }

  void _resetForm() {
    setState(() {
      _selectedRequestId = null;
      _selectedItemId = null;
      _selectedItemName = null;
      _selectedSubtypeId = null;
      _selectedSubtypeName = null;
      _subtypes = [];
      _requestedQuantity = 0;
      _isRouter = false;
      _hasVariedSubtypes = false;
      _quantityController.clear();
    });
    _loadCurrentUserEmail();
  }

  Widget _buildRequestDropdown() {
    return FutureBuilder<List<QueryDocumentSnapshot>>(
      future: _fetchApprovedRequests(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LinearProgressIndicator();
        }
        if (snapshot.hasError) {
          return Text('Error loading requests: ${snapshot.error}');
        }
        final requests = snapshot.data ?? [];

        return DropdownButtonFormField<String>(
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Select Approved Request (Optional)',
            border: OutlineInputBorder(),
          ),
          value: _selectedRequestId,
          items: [
            const DropdownMenuItem(
              value: null,
              child: Text('Manual Dispatch (No Request)'),
            ),
            ...requests.map((doc) {
              final data = doc.data() as Map<String, dynamic>;
              return DropdownMenuItem(
                value: doc.id,
                child: Text('${data['itemName']} (Qty: ${data['quantity']})'),
              );
            }),
          ],
          onChanged: (value) {
            if (value == null) {
              _resetForm();
            } else {
              final selectedDoc = requests.firstWhere((doc) => doc.id == value);
              _onRequestSelected(selectedDoc);
            }
          },
        );
      },
    );
  }

  Widget _buildInventoryDropdown() {
    return StreamBuilder<QuerySnapshot>(
      stream: _firestore.collection('inventory').snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const CircularProgressIndicator();
        final items = snapshot.data!.docs;

        return DropdownButtonFormField<String>(
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Select Item',
            border: OutlineInputBorder(),
          ),
          value: _selectedItemId,
          items: items.map((doc) {
            return DropdownMenuItem<String>(
              value: doc.id,
              child: Text(doc.id),
            );
          }).toList(),
          onChanged: (value) {
            final selectedDoc = items.firstWhere((doc) => doc.id == value);
            _onItemSelected(selectedDoc);
          },
          validator: (value) => value == null ? 'Please select an item' : null,
        );
      },
    );
  }

  Widget _buildSubtypeDropdown() {
    if (!_hasVariedSubtypes) return const SizedBox();

    return Column(
      children: [
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          decoration: InputDecoration(
            labelText: _isRouter ? 'Select Router Model' : 'Select Subtype',
            border: const OutlineInputBorder(),
          ),
          value: _selectedSubtypeId,
          items: _subtypes.map((s) {
            return DropdownMenuItem<String>(
              value: s['id'],
              child: Text('${s['name']} (${s['quantity']} available)'),
            );
          }).toList(),
          onChanged: (value) {
            final subtype = _subtypes.firstWhere((s) => s['id'] == value);
            setState(() {
              _selectedSubtypeId = value;
              _selectedSubtypeName = subtype['name'];
            });
          },
          validator: (value) =>
          _hasVariedSubtypes && value == null ? 'Please select a subtype' : null,
        ),
      ],
    );
  }

  Widget _buildQuantityField() {
    if (_isRouter && _selectedSubtypeId != null) {
      return const SizedBox(); // Quantity handled in scanner for routers
    }

    return Column(
      children: [
        const SizedBox(height: 16),
        TextFormField(
          controller: _quantityController,
          decoration: const InputDecoration(
            labelText: 'Quantity to Dispatch',
            border: OutlineInputBorder(),
          ),
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          validator: (value) {
            final qty = int.tryParse(value ?? '');
            if (qty == null || qty <= 0) return 'Enter valid quantity > 0';
            if (_requestedQuantity > 0 && qty > _requestedQuantity) {
              return 'Cannot exceed requested quantity ($_requestedQuantity)';
            }
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildDispatchButton() {
    final buttonText = _isRouter && _selectedSubtypeId != null
        ? 'Scan Routers'
        : 'Dispatch Items';

    return ElevatedButton.icon(
      icon: _isSubmitting
          ? const SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: Colors.white,
        ),
      )
          : Icon(_isRouter && _selectedSubtypeId != null
          ? Icons.qr_code_scanner
          : Icons.send),
      label: Text(buttonText),
      onPressed: _isSubmitting ? null : _dispatchItem,
      style: ElevatedButton.styleFrom(
        minimumSize: const Size.fromHeight(50),
        backgroundColor: _isRouter ? Colors.blue : Colors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Dispatch Items')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              _buildRequestDropdown(),
              const SizedBox(height: 16),
              _buildInventoryDropdown(),
              _buildSubtypeDropdown(),
              _buildQuantityField(),
              const SizedBox(height: 16),
              TextFormField(
                controller: _emailController,
                decoration: const InputDecoration(
                  labelText: 'Employee Email',
                  border: OutlineInputBorder(),
                ),
                validator: (value) =>
                value?.isEmpty ?? true ? 'Enter employee email' : null,
              ),
              const SizedBox(height: 24),
              _buildDispatchButton(),
            ],
          ),
        ),
      ),
    );
  }
}