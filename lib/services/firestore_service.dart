import 'package:cloud_firestore/cloud_firestore.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Generic document fetcher
  Future<DocumentSnapshot> getDocument(String path) async {
    try {
      return await _db.doc(path).get();
    } on FirebaseException catch (e) {
      throw _firestoreErrorMapper(e.code);
    }
  }

  // Generic collection fetcher
  Stream<QuerySnapshot> getCollectionStream(String path) {
    return _db.collection(path).snapshots();
  }

  // Inventory specific operations
  Future<void> updateInventoryItem(String docId, Map<String, dynamic> data) async {
    await _db.collection('inventory').doc(docId).update(data);
  }

  // Request approval transaction
  Future<void> approveRequestWithInventoryUpdate(
      String requestId,
      String itemId,
      int quantity
      ) async {
    await _db.runTransaction((transaction) async {
      // Get request document
      final requestRef = _db.collection('requests').doc(requestId);
      final requestDoc = await transaction.get(requestRef);

      // Get inventory document
      final inventoryRef = _db.collection('inventory').doc(itemId);
      final inventoryDoc = await transaction.get(inventoryRef);

      // Validate
      if (!requestDoc.exists || !inventoryDoc.exists) {
        throw Exception('Document not found');
      }

      final currentQty = inventoryDoc.data()!['quantity'] as int;
      if (currentQty < quantity) {
        throw Exception('Insufficient inventory');
      }

      // Update both documents
      transaction.update(requestRef, {'status': 'approved'});
      transaction.update(inventoryRef, {'quantity': currentQty - quantity});
    });
  }

  String _firestoreErrorMapper(String code) {
    switch (code) {
      case 'permission-denied':
        return 'You don\'t have permission to perform this action';
      case 'not-found':
        return 'The requested document was not found';
      case 'aborted':
        return 'The transaction was aborted';
      case 'unavailable':
        return 'Service is unavailable. Please try again later';
      default:
        return 'Operation failed. Please try again';
    }
  }
}