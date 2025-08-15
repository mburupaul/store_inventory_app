import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class RouterUsageScreen extends StatefulWidget {
  const RouterUsageScreen({Key? key}) : super(key: key);

  @override
  State<RouterUsageScreen> createState() => _RouterUsageScreenState();
}

class _RouterUsageScreenState extends State<RouterUsageScreen> {
  final _formKey = GlobalKey<FormState>();
  final _routerSerialController = TextEditingController();
  final _clientNameController = TextEditingController();
  final _usageNotesController = TextEditingController();
  bool _isSaving = false;

  Future<void> _saveUsage() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    await FirebaseFirestore.instance.collection('router_usage').add({
      'routerSerial': _routerSerialController.text.trim(),
      'clientName': _clientNameController.text.trim(),
      'notes': _usageNotesController.text.trim(),
      'timestamp': FieldValue.serverTimestamp(),
      'teamLeaderId': user.uid,
    });

    setState(() => _isSaving = false);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Router usage logged successfully')),
    );

    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Log Router Usage")),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              TextFormField(
                controller: _routerSerialController,
                decoration: const InputDecoration(labelText: "Router Serial Number"),
                validator: (value) => value!.isEmpty ? 'Enter serial number' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _clientNameController,
                decoration: const InputDecoration(labelText: "Client Name"),
                validator: (value) => value!.isEmpty ? 'Enter client name' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _usageNotesController,
                decoration: const InputDecoration(labelText: "Usage Notes"),
                maxLines: 3,
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _isSaving ? null : _saveUsage,
                child: _isSaving
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text("Save Usage"),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
