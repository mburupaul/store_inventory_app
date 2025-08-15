import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'admin_dashboard.dart';
import 'store_manager_dashboard.dart';
import 'team_leader_dashboard.dart';
import 'login_screen.dart';

class RoleRedirect extends StatelessWidget {
  const RoleRedirect({super.key});

  Future<String?> _getUserRole() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;

    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();

    return doc.data()?['role'];
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: _getUserRole(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }

        final role = snapshot.data;

        if (role == null) {
          FirebaseAuth.instance.signOut();
          return const LoginScreen();
        }

        switch (role) {
          case 'admin':
          // AdminDashboard does NOT take userRole param
            return const AdminDashboard();

          case 'store_manager':
          // Pass userRole param if StoreManagerDashboard requires it
            return StoreManagerDashboard(userRole: role);

          case 'team_leader':
            return TeamLeaderDashboard(userRole: role);

          default:
            FirebaseAuth.instance.signOut();
            return const LoginScreen();
        }
      },
    );
  }
}
