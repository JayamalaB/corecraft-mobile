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
          ? const LoadingView()
          : _error != null
              ? ErrorView(message: _error!, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: _complaints.isEmpty
                      ? ListView(
                          children: [
                            SizedBox(
                              height: MediaQuery.of(context).size.height * 0.6,
                              child: const EmptyView(
                                icon: Icons.support_agent_outlined,
                                title: 'No complaints yet',
                                message: 'Tap the button below to raise a complaint.',
                              ),
                            ),
                          ],
                        )
                      : ListView.separated(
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

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D0E2A6D),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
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
