import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class RouterScannerScreen extends StatefulWidget {
  final String parentId; // Inventory doc ID
  final String modelId;  // Subtype/model doc ID

  const RouterScannerScreen({
    Key? key,
    required this.parentId,
    required this.modelId,
  }) : super(key: key);

  @override
  State<RouterScannerScreen> createState() => _RouterScannerScreenState();
}

class _RouterScannerScreenState extends State<RouterScannerScreen> {
  bool _isSaving = false;
  String? _lastSavedCode;
  final List<String> _newlyAddedSerials = [];

  Future<void> _saveRouterCode(String code) async {
    if (_isSaving) return;

    setState(() => _isSaving = true);

    try {
      final subtypeRef = FirebaseFirestore.instance
          .collection('inventory')
          .doc(widget.parentId)
          .collection('subtypes')
          .doc(widget.modelId);

      final subtypeSnap = await subtypeRef.get();

      if (!subtypeSnap.exists) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Selected router model does not exist.')),
        );
        return;
      }

      final existingSerials =
      List<String>.from(subtypeSnap.data()?['serialNumbers'] ?? []);

      if (existingSerials.contains(code)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Serial "$code" already exists in this model.')),
        );
      } else {
        final updatedSerials = [...existingSerials, code];
        await subtypeRef.update({
          'serialNumbers': updatedSerials,
          'quantity': updatedSerials.length,
          'lastUpdated': FieldValue.serverTimestamp(),
        });

        _lastSavedCode = code;
        _newlyAddedSerials.add(code);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Serial "$code" added to model "${widget.modelId}"')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error saving serial: $e')),
      );
    } finally {
      setState(() => _isSaving = false);
    }
  }

  Future<void> _showManualEntryDialog() async {
    final TextEditingController manualController = TextEditingController();

    final String? manualCode = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Enter Serial Number Manually'),
        content: TextField(
          controller: manualController,
          decoration: const InputDecoration(
            hintText: 'Enter serial starting with "hwtc"',
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, null),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final input = manualController.text.trim();
              if (input.toLowerCase().startsWith('hwtc')) {
                Navigator.pop(context, input);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Serial must start with "hwtc"')),
                );
              }
            },
            child: const Text('Submit'),
          ),
        ],
      ),
    );

    if (manualCode != null &&
        manualCode.isNotEmpty &&
        manualCode != _lastSavedCode) {
      await _saveRouterCode(manualCode);
    }
  }

  void _finishScanning() {
    Navigator.pop(context, _newlyAddedSerials);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Router Scanner'),
        actions: [
          IconButton(
            icon: const Icon(Icons.keyboard),
            tooltip: 'Enter serial manually',
            onPressed: _showManualEntryDialog,
          ),
          IconButton(
            icon: const Icon(Icons.check),
            tooltip: 'Done',
            onPressed: _finishScanning,
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(
            onDetect: (barcodeCapture) {
              for (final barcode in barcodeCapture.barcodes) {
                final rawValue = barcode.rawValue?.trim() ?? '';
                if (rawValue.isNotEmpty &&
                    rawValue.toLowerCase().startsWith('hwtc') &&
                    rawValue != _lastSavedCode) {
                  _saveRouterCode(rawValue);
                }
              }
            },
          ),
          if (_isSaving)
            const Positioned(
              bottom: 20,
              left: 0,
              right: 0,
              child: Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }
}
