import 'package:flutter/material.dart';

class SkillsAreaScreen extends StatelessWidget {
  const SkillsAreaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Skills & Area')),
      body: const Center(child: Text('Skills & Area', style: TextStyle(fontSize: 24))),
    );
  }
}

