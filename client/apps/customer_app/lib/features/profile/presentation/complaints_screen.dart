import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../data/repositories/customer_repository.dart';

class _ComplaintItem {
  const _ComplaintItem({
    required this.id,
    required this.code,
    required this.subject,
    required this.status,
    required this.priority,
    required this.category,
    required this.createdAt,
  });

  final String id;
  final String code;
  final String subject;
  final String status;
  final String priority;
  final String category;
  final DateTime createdAt;

  factory _ComplaintItem.fromJson(Map<String, dynamic> json) => _ComplaintItem(
        id: json['_id'] as String,
        code: json['code'] as String,
        subject: json['subject'] as String,
        status: json['status'] as String? ?? 'open',
        priority: json['priority'] as String? ?? 'medium',
        category: json['category'] as String? ?? 'other',
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}

class ComplaintsScreen extends StatefulWidget {
  const ComplaintsScreen({super.key});

  @override
  State<ComplaintsScreen> createState() => _ComplaintsScreenState();
}

class _ComplaintsScreenState extends State<ComplaintsScreen> {
  List<_ComplaintItem> _complaints = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    final result = await context.read<CustomerRepository>().getComplaints();
    if (!mounted) return;
    result.fold(
      (f) => setState(() { _error = f.message; _loading = false; }),
      (list) => setState(() {
        _complaints = list.map(_ComplaintItem.fromJson).toList();
        _loading = false;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        title: const Text('My complaints'),
        elevation: 0,
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.secondary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Raise complaint'),
        onPressed: () async {
          await context.push('/profile/complaint');
          _load();
        },
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.error_outline, size: 48, color: AppColors.error),
                      const SizedBox(height: 12),
                      Text(_error!, style: const TextStyle(color: AppColors.textSecondary)),
                      const SizedBox(height: 16),
                      TextButton(onPressed: _load, child: const Text('Retry')),
                    ],
                  ),
                )
              : _complaints.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.chat_bubble_outline, size: 64, color: AppColors.textHint),
                          const SizedBox(height: 16),
                          const Text('No complaints raised yet',
                              style: TextStyle(color: AppColors.textSecondary, fontSize: 15)),
                          const SizedBox(height: 8),
                          const Text('Use the button below to raise a complaint.',
                              style: TextStyle(color: AppColors.textHint, fontSize: 13)),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(
                            AppSpacing.md, AppSpacing.md, AppSpacing.md, 100),
                        itemCount: _complaints.length,
                        separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (_, i) => _ComplaintCard(item: _complaints[i]),
                      ),
                    ),
    );
  }
}

class _ComplaintCard extends StatelessWidget {
  const _ComplaintCard({required this.item});
  final _ComplaintItem item;

  static const _statusColor = {
    'open': Color(0xFFF59E0B),
    'in_progress': Color(0xFF3B82F6),
    'resolved': Color(0xFF10B981),
    'closed': Color(0xFF6B7280),
  };

  static const _statusLabel = {
    'open': 'Open',
    'in_progress': 'In progress',
    'resolved': 'Resolved',
    'closed': 'Closed',
  };

  static const _priorityColor = {
    'low': Color(0xFF10B981),
    'medium': Color(0xFFF59E0B),
    'high': Color(0xFFEF4444),
  };

  static const _categoryLabel = {
    'service_quality': 'Service quality',
    'payment': 'Payment',
    'behaviour': 'Behaviour',
    'delay': 'Delay',
    'other': 'Other',
  };

  @override
  Widget build(BuildContext context) {
    final statusColor = _statusColor[item.status] ?? const Color(0xFF6B7280);
    final priorityColor = _priorityColor[item.priority] ?? const Color(0xFFF59E0B);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(item.code,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: AppColors.primary)),
              const Spacer(),
              _Chip(label: _statusLabel[item.status] ?? item.status, color: statusColor),
            ],
          ),
          const SizedBox(height: 6),
          Text(item.subject,
              style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
              maxLines: 2,
              overflow: TextOverflow.ellipsis),
          const SizedBox(height: 8),
          Row(
            children: [
              _Chip(
                label: _categoryLabel[item.category] ?? item.category,
                color: AppColors.textSecondary,
                small: true,
              ),
              const SizedBox(width: 6),
              _Chip(
                label: item.priority[0].toUpperCase() + item.priority.substring(1),
                color: priorityColor,
                small: true,
              ),
              const Spacer(),
              Text(
                DateFormat('d MMM y').format(item.createdAt.toLocal()),
                style: const TextStyle(fontSize: 11, color: AppColors.textHint),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.color, this.small = false});
  final String label;
  final Color color;
  final bool small;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
          horizontal: small ? 7 : 10, vertical: small ? 2 : 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
            color: color,
            fontSize: small ? 10 : 11,
            fontWeight: FontWeight.w600),
      ),
    );
  }
}
