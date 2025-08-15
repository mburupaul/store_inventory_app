import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class InventoryProvider with ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String? _userRole;
  String? get userRole => _userRole;

  Future<void> initialize() async {
    await _loadUserRole();
  }

  Future<void> _loadUserRole() async {
    final user = _auth.currentUser;
    if (user != null) {
      final doc = await _firestore.collection('users').doc(user.uid).get();
      _userRole = doc.data()?['role'];
      notifyListeners();
    }
  }

  // Inventory methods
  Future<void> addItem(Map<String, dynamic> data) async {
    await _firestore.collection('inventory').add(data);
  }

  Future<void> updateItem(String docId, Map<String, dynamic> data) async {
    await _firestore.collection('inventory').doc(docId).update(data);
  }

  // Request methods
  Future<void> submitRequest(Map<String, dynamic> data) async {
    await _firestore.collection('requests').add(data);
  }

// ... other centralized methods
}