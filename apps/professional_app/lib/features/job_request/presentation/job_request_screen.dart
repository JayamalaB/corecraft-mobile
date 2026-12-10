import 'package:flutter/material.dart';

class JobRequestScreen extends StatelessWidget {
  const JobRequestScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Job Request')),
      body: const Center(child: Text('Job Request', style: TextStyle(fontSize: 24))),
    );
  }
}

