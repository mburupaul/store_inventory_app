import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'inventory_screen.dart';
import 'history_screen.dart';
import 'approved_request_screen.dart';
import 'new_stock_entry_screen.dart';
import 'dispatch_items_screen.dart';
import 'approve_requests_screen.dart';

class StoreManagerDashboard extends StatefulWidget {
  final String userRole;

  const StoreManagerDashboard({Key? key, required this.userRole})
      : super(key: key);

  @override
  State<StoreManagerDashboard> createState() => _StoreManagerDashboardState();
}

class _StoreManagerDashboardState extends State<StoreManagerDashboard>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _logout() async {
    await _auth.signOut();
    if (!mounted) return;
    Navigator.pushReplacementNamed(context, '/login');
  }

  void _showAccountDialog() {
    final user = _auth.currentUser;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Account Info'),
        content: Text('Email: ${user?.email ?? 'N/A'}\nUID: ${user?.uid ?? 'N/A'}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
        ],
      ),
    );
  }

  // Top action buttons
  void _navigateToApprovedRequests() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ApprovedRequestsScreen()),
    );
  }

  void _navigateToDispatchItems() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const DispatchItemsScreen()),
    );
  }

  void _navigateToNewStockEntry() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const NewStockEntryScreen()),
    );
  }

  Widget _buildRequestsTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.manage_search),
              label: const Text('Open Approvals'),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => ApproveRequestsScreen()),
                );
              },
            ),
          ),
        ),
        Expanded(
          child: ApproveRequestsScreen(showAsTab: true),
        ),
      ],
    );
  }
  Widget _buildInventoryTab() {
    return InventoryScreen(userRole: widget.userRole);
  }

  Widget _buildHistoryTab() {
    return const HistoryScreen();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Store Manager Dashboard'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Requests', icon: Icon(Icons.request_page)),
            Tab(text: 'Inventory', icon: Icon(Icons.inventory)),
            Tab(text: 'History', icon: Icon(Icons.history)),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              switch (value) {
                case 'account':
                  _showAccountDialog();
                  break;
                case 'logout':
                  _logout();
                  break;
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'account', child: Text('Account')),
              PopupMenuItem(value: 'logout', child: Text('Logout')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                ElevatedButton.icon(
                  icon: const Icon(Icons.check_circle_outline),
                  label: const Text('Dispatch Approved'),
                  onPressed: _navigateToApprovedRequests,
                ),
                ElevatedButton.icon(
                  icon: const Icon(Icons.local_shipping),
                  label: const Text('Dispatch from Store'),
                  onPressed: _navigateToDispatchItems,
                ),
                ElevatedButton.icon(
                  icon: const Icon(Icons.add_box),
                  label: const Text('New Stock Entry'),
                  onPressed: _navigateToNewStockEntry,
                ),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildRequestsTab(),
                _buildInventoryTab(),
                _buildHistoryTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}