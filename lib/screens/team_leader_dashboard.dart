import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'request_items_screen.dart';
import 'my_requests_screen.dart';
import 'router_usage_screen.dart'; // New screen for logging router info
import 'account_screen.dart'; // Optional account info page
import 'history_screen.dart'; // Optional history page

class TeamLeaderDashboard extends StatelessWidget {
  final String userRole;
  const TeamLeaderDashboard({Key? key, required this.userRole}) : super(key: key);

  void _logout(BuildContext context) async {
    await FirebaseAuth.instance.signOut();
    Navigator.pushReplacementNamed(context, '/login');
  }

  void _handleMenuSelection(BuildContext context, String value) {
    switch (value) {
      case 'account':
        Navigator.push(context, MaterialPageRoute(builder: (_) => AccountScreen()));
        break;
      case 'history':
        Navigator.push(context, MaterialPageRoute(builder: (_) => HistoryScreen()));
        break;
      case 'logout':
        _logout(context);
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Team Leader Dashboard"),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) => _handleMenuSelection(context, value),
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'account',
                child: Text('Account'),
              ),
              const PopupMenuItem(
                value: 'history',
                child: Text('View All History'),
              ),
              const PopupMenuItem(
                value: 'logout',
                child: Text('Logout'),
              ),
            ],
          )
        ],
      ),
      body: GridView.count(
        padding: const EdgeInsets.all(16),
        crossAxisCount: 2,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        children: [
          _DashboardButton(
            icon: Icons.add_shopping_cart,
            label: "Request Items",
            color: Colors.green,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => RequestItemsScreen(),
                ),
              );
            },
          ),
          _DashboardButton(
            icon: Icons.router,
            label: "Router Usage",
            color: Colors.blue,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => RouterUsageScreen(),
                ),
              );
            },
          ),
          _DashboardButton(
            icon: Icons.assignment,
            label: "My Requests",
            color: Colors.orange,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (context) => MyRequestsScreen()),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _DashboardButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _DashboardButton({
    Key? key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 48, color: Colors.white),
              const SizedBox(height: 8),
              Text(
                label,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
