import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/models/catalogue_model.dart';
import '../../../data/repositories/catalogue_repository.dart';
import '../../address/presentation/address_screen.dart';
import '../../service_request/presentation/service_request_screen.dart';

class ServiceDetailScreen extends StatefulWidget {
  const ServiceDetailScreen({super.key, required this.serviceId});
  final String serviceId;

  @override
  State<ServiceDetailScreen> createState() => _ServiceDetailScreenState();
}

class _ServiceDetailScreenState extends State<ServiceDetailScreen> {
  ServiceModel? _service;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = context.read<CatalogueRepository>();
    final result = await repo.getService(widget.serviceId);
    result.fold(
      (f) => setState(() { _error = f.message; _loading = false; }),
      (s) => setState(() { _service = s; _loading = false; }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        leading: BackButton(color: Colors.white),
        title: Text(
          _service?.name ?? 'Service detail',
          style: const TextStyle(color: Colors.white),
        ),
      ),
      body: _loading
          ? const LoadingView()
          : _error != null
              ? ErrorView(message: _error!, onRetry: _load)
              : _ServiceBody(service: _service!),
    );
  }
}

class _ServiceBody extends StatelessWidget {
  const _ServiceBody({required this.service});
  final ServiceModel service;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Hero banner
                Container(
                  width: double.infinity,
                  height: 180,
                  color: AppColors.primaryTint,
                  child: const Icon(Icons.build_circle_outlined,
                      size: 72, color: AppColors.secondary),
                ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Category badge
                      if (service.categoryName != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.primaryTint,
                            borderRadius:
                                BorderRadius.circular(AppSpacing.radiusCircle),
                          ),
                          child: Text(service.categoryName!,
                              style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.secondary,
                                  fontWeight: FontWeight.w600)),
                        ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(service.name,
                          style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary)),
                      if (service.description != null) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Text(service.description!,
                            style: const TextStyle(
                                color: AppColors.textSecondary, height: 1.5)),
                      ],
                      const SizedBox(height: AppSpacing.lg),

                      // Booking type info card
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusMd),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: service.isEnquiry
                            ? const _EnquiryInfo()
                            : const _DirectInfo(),
                      ),

                      const SizedBox(height: AppSpacing.lg),

                      // How it works
                      const Text('How it works',
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary)),
                      const SizedBox(height: AppSpacing.sm),
                      if (service.isEnquiry)
                        ..._enquirySteps
                      else
                        ..._directSteps,
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // CTA
        Container(
          color: AppColors.surface,
          padding: const EdgeInsets.all(AppSpacing.md),
          child: AppButton(
            label: service.isEnquiry ? 'Get a quote' : 'Book now',
            onPressed: () {
              if (service.isEnquiry) {
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => ServiceRequestScreen(service: service),
                  ),
                );
              } else {
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => AddressScreen(service: service),
                  ),
                );
              }
            },
          ),
        ),
      ],
    );
  }

  static const _enquirySteps = [
    _StepTile(step: '1', label: 'Tell us what you need'),
    _StepTile(step: '2', label: 'We review and send a detailed quote'),
    _StepTile(step: '3', label: 'Approve the quote to book'),
    _StepTile(step: '4', label: 'Technician visits and completes the job'),
  ];

  static const _directSteps = [
    _StepTile(step: '1', label: 'Pick a date and time'),
    _StepTile(step: '2', label: 'Confirm your address'),
    _StepTile(step: '3', label: 'Technician visits and completes the job'),
    _StepTile(step: '4', label: 'Pay after the job is done'),
  ];
}

class _EnquiryInfo extends StatelessWidget {
  const _EnquiryInfo();

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        Icon(Icons.request_quote_outlined, color: AppColors.accent, size: 28),
        SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Quote-based service',
                  style: TextStyle(
                      fontWeight: FontWeight.w700, color: AppColors.primary)),
              SizedBox(height: 2),
              Text('Our team will assess your requirement and send a detailed quote.',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ],
          ),
        ),
      ],
    );
  }
}

class _DirectInfo extends StatelessWidget {
  const _DirectInfo();

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        Icon(Icons.verified_outlined, color: AppColors.success, size: 28),
        SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Fixed price booking',
                  style: TextStyle(
                      fontWeight: FontWeight.w700, color: AppColors.primary)),
              SizedBox(height: 2),
              Text('Book instantly at a fixed price. Pay after the job is done.',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ],
          ),
        ),
      ],
    );
  }
}

class _StepTile extends StatelessWidget {
  const _StepTile({required this.step, required this.label});
  final String step;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: const BoxDecoration(
              color: AppColors.primaryTint,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(step,
                  style: const TextStyle(
                      color: AppColors.secondary,
                      fontWeight: FontWeight.w700,
                      fontSize: 13)),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(label,
                style: const TextStyle(color: AppColors.textPrimary, fontSize: 14)),
          ),
        ],
      ),
    );
  }
}
