import 'package:flutter/material.dart';

class ProfileRatingsScreen extends StatelessWidget {
  const ProfileRatingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profile & Ratings')),
      body: const Center(child: Text('Profile & Ratings', style: TextStyle(fontSize: 24))),
    );
  }
}

