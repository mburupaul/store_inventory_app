// widgets/error_widget.dart
import 'package:flutter/material.dart';

class ErrorWidget extends StatelessWidget {
  const ErrorWidget({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, size: 48, color: Colors.red),
          const SizedBox(height: 16),
          const Text('An error occurred'),
          TextButton(
            onPressed: () => _retry(context),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  void _retry(BuildContext context) {
    // Implement retry logic
  }
}