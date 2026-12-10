import 'package:flutter/material.dart';

class JobExecutionScreen extends StatelessWidget {
  const JobExecutionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Job Execution')),
      body: const Center(child: Text('Job Execution', style: TextStyle(fontSize: 24))),
    );
  }
}

