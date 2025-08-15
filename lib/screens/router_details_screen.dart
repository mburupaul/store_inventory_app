import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class RouterDetailsScreen extends StatefulWidget {
  final String modelName;
  final List<dynamic> serialNumbers;
  final DocumentReference parentRef;

  const RouterDetailsScreen({
    Key? key,
    required this.modelName,
    required this.serialNumbers,
    required this.parentRef,
  }) : super(key: key);

  @override
  State<RouterDetailsScreen> createState() => _RouterDetailsScreenState();
}

class _RouterDetailsScreenState extends State<RouterDetailsScreen> {
  final TextEditingController serialController = TextEditingController();
  late List<String> serials;

  @override
  void initState() {
    super.initState();
    serials = List<String>.from(widget.serialNumbers);
  }

  Future<void> _addSerial() async {
    final serial = serialController.text.trim();
    if (serial.isEmpty) return;

    if (!serials.contains(serial)) {
      serials.add(serial);
      await widget.parentRef
          .collection('subtypes')
          .doc(widget.modelName)
          .update({'serialNumbers': serials});
      setState(() {});
    }
    serialController.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.modelName)),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            TextField(
              controller: serialController,
              decoration: const InputDecoration(
                labelText: 'Enter Serial Number',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: _addSerial,
              child: const Text('Add Serial'),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: ListView.builder(
                itemCount: serials.length,
                itemBuilder: (context, index) {
                  return ListTile(
                    title: Text(serials[index]),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
