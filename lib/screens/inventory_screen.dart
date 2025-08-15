import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'router_details_screen.dart';

class InventoryScreen extends StatefulWidget {
  final String userRole;
  final Future<void> Function()? onScanRouter;

  const InventoryScreen({
    Key? key,
    required this.userRole,
    this.onScanRouter,
  }) : super(key: key);

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  String searchQuery = "";
  final TextEditingController nameController = TextEditingController();
  final TextEditingController quantityController = TextEditingController();
  final TextEditingController categoryController = TextEditingController();

  Future<void> _saveItem({
    String? docId,
    bool isSubtype = false,
    DocumentReference? parentRef,
  }) async {
    if (nameController.text.trim().isEmpty ||
        quantityController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please fill in all required fields")),
      );
      return;
    }

    final data = {
      "name": nameController.text.trim(),
      "quantity": int.tryParse(quantityController.text.trim()) ?? 0,
      "unit": categoryController.text.trim(),
      "lastUpdated": Timestamp.now(),
    };

    try {
      if (isSubtype && parentRef != null && docId != null) {
        await parentRef.collection('subtypes').doc(docId).update(data);
      } else if (docId != null) {
        await FirebaseFirestore.instance
            .collection('inventory')
            .doc(docId)
            .update(data);
      } else if (isSubtype && parentRef != null) {
        await parentRef.collection('subtypes').add(data);
      } else {
        await FirebaseFirestore.instance.collection('inventory').add(data);
      }

      Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error saving item: $e")),
      );
    } finally {
      nameController.clear();
      quantityController.clear();
      categoryController.clear();
    }
  }

  Future<void> _deleteItem(String docId,
      {bool isSubtype = false, DocumentReference? parentRef}) async {
    try {
      if (isSubtype && parentRef != null) {
        await parentRef.collection('subtypes').doc(docId).delete();
      } else {
        await FirebaseFirestore.instance
            .collection('inventory')
            .doc(docId)
            .delete();
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error deleting item: $e")),
      );
    }
  }

  void _showItemForm({
    String? docId,
    Map<String, dynamic>? existingData,
    bool isSubtype = false,
    DocumentReference? parentRef,
  }) {
    if (existingData != null) {
      nameController.text = existingData["name"] ?? "";
      quantityController.text =
          (existingData["quantity"] ?? 0).toString();
      categoryController.text = existingData["unit"] ?? "";
    } else {
      nameController.clear();
      quantityController.clear();
      categoryController.clear();
    }

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(docId == null ? "Add Item" : "Edit Item"),
        content: SingleChildScrollView(
          child: Column(
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: "Name *"),
              ),
              TextField(
                controller: quantityController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: "Quantity *"),
              ),
              TextField(
                controller: categoryController,
                decoration: const InputDecoration(labelText: "Unit"),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () => _saveItem(
              docId: docId,
              isSubtype: isSubtype,
              parentRef: parentRef,
            ),
            child: const Text("Save"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool canEdit =
        widget.userRole.toLowerCase() == "store_manager";

    return Scaffold(
      appBar: AppBar(
        title: const Text("Inventory"),
        actions: [
          if (canEdit)
            IconButton(
              icon: const Icon(Icons.add),
              tooltip: "Add New Item",
              onPressed: () => _showItemForm(),
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: TextField(
              onChanged: (val) =>
                  setState(() => searchQuery = val.toLowerCase()),
              decoration: InputDecoration(
                hintText: "Search items...",
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                contentPadding: const EdgeInsets.symmetric(
                    vertical: 0, horizontal: 12),
              ),
            ),
          ),
        ),
      ),
      floatingActionButton: canEdit && widget.onScanRouter != null
          ? FloatingActionButton.extended(
        icon: const Icon(Icons.qr_code_scanner),
        label: const Text('Scan Router'),
        onPressed: widget.onScanRouter,
      )
          : null,
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('inventory')
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
                child: Text("Error loading inventory"));
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final filteredItems = snapshot.data!.docs.where((doc) {
            final name = doc.id.toLowerCase();
            final category =
            ((doc.data() as Map<String, dynamic>)["category"] ?? "")
                .toLowerCase();
            return name.contains(searchQuery) ||
                category.contains(searchQuery);
          }).toList();

          if (filteredItems.isEmpty) {
            return const Center(child: Text("No items found"));
          }

          return ListView.builder(
            itemCount: filteredItems.length,
            itemBuilder: (context, index) {
              final doc = filteredItems[index];
              final data = doc.data() as Map<String, dynamic>;
              final itemName = doc.id;
              final hasSubtypes = data["unit"] == "varied";

              if (hasSubtypes) {
                return FutureBuilder<QuerySnapshot>(
                  future: doc.reference.collection('subtypes').get(),
                  builder: (context, subSnap) {
                    if (!subSnap.hasData) {
                      return const CircularProgressIndicator();
                    }
                    final subtypes = subSnap.data!.docs;

                    return ExpansionTile(
                      title: Text(itemName),
                      subtitle: Text("${subtypes.length} types"),
                      children: subtypes.map((subDoc) {
                        final subData =
                        subDoc.data() as Map<String, dynamic>;
                        final serialNumbers =
                            (subData['serialNumbers']
                            as List<dynamic>?)
                                ?.cast<String>() ??
                                [];
                        final quantity =
                        itemName.toLowerCase() == "router"
                            ? serialNumbers.length
                            : subData['quantity'] ?? 0;
                        final unit = subData['unit'] ?? "";

                        return ListTile(
                          title: Text(subDoc.id),
                          subtitle:
                          Text("Qty: $quantity $unit"),
                          trailing: canEdit
                              ? Row(
                            mainAxisSize:
                            MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(
                                    Icons.edit,
                                    color:
                                    Colors.blue),
                                tooltip:
                                "Edit Subtype",
                                onPressed: () =>
                                    _showItemForm(
                                      docId: subDoc.id,
                                      existingData:
                                      subData,
                                      isSubtype: true,
                                      parentRef:
                                      doc.reference,
                                    ),
                              ),
                              IconButton(
                                icon: const Icon(
                                    Icons.delete,
                                    color:
                                    Colors.red),
                                tooltip:
                                "Delete Subtype",
                                onPressed: () =>
                                    _deleteItem(
                                        subDoc.id,
                                        isSubtype:
                                        true,
                                        parentRef:
                                        doc.reference),
                              ),
                            ],
                          )
                              : null,
                          onTap: itemName
                              .toLowerCase() ==
                              "router"
                              ? () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    RouterDetailsScreen(
                                      modelName:
                                      subDoc.id,
                                      serialNumbers:
                                      serialNumbers,
                                      parentRef:
                                      doc.reference,
                                    ),
                              ),
                            );
                          }
                              : null,
                        );
                      }).toList(),
                    );
                  },
                );
              } else {
                final quantity = data['quantity'] ?? 0;
                final unit = data['unit'] ?? "";
                return ListTile(
                  title: Text(itemName),
                  subtitle:
                  Text("Qty: $quantity $unit"),
                  trailing: canEdit
                      ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit,
                            color: Colors.blue),
                        tooltip: "Edit Item",
                        onPressed: () => _showItemForm(
                            docId: doc.id,
                            existingData: data),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete,
                            color: Colors.red),
                        tooltip: "Delete Item",
                        onPressed: () =>
                            _deleteItem(doc.id),
                      ),
                    ],
                  )
                      : null,
                );
              }
            },
          );
        },
      ),
    );
  }
}
