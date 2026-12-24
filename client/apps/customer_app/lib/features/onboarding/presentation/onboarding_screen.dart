import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;

  static const _slides = [
    _Slide(
      title: 'Trusted technicians at your doorstep',
      body: 'Tell us what you need, get a clear quotation from our team, and track every step until the job is done.',
      categories: ['CCTV', 'Biometric', 'Network', 'Electrical', 'Plumbing', 'AC service'],
    ),
    _Slide(
      title: 'Get a clear quotation, no surprises',
      body: 'We confirm details with you, send a detailed quote, and only proceed when you approve.',
      categories: [],
    ),
    _Slide(
      title: 'Track every step of the job',
      body: 'Know who your technician is and follow progress from assignment to completion in real time.',
      categories: [],
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() {
    if (_page < _slides.length - 1) {
      _controller.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
    } else {
      context.push('/auth/phone');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Container(
              width: double.infinity,
              color: AppColors.primary,
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
              child: Column(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    ),
                    child: const Icon(Icons.construction, color: AppColors.accent, size: 36),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  RichText(
                    text: const TextSpan(
                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                      children: [
                        TextSpan(text: 'Core', style: TextStyle(color: Colors.white)),
                        TextSpan(text: 'Craft', style: TextStyle(color: AppColors.accent)),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  const Text('Trust is our Core',
                      style: TextStyle(color: Colors.white70, fontStyle: FontStyle.italic)),
                ],
              ),
            ),

            // Slides
            Expanded(
              child: PageView.builder(
                controller: _controller,
                onPageChanged: (i) => setState(() => _page = i),
                itemCount: _slides.length,
                itemBuilder: (context, i) => _SlideView(slide: _slides[i]),
              ),
            ),

            // Dots
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                _slides.length,
                (i) => AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: i == _page ? 24 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: i == _page ? AppColors.accent : AppColors.border,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusCircle),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // Buttons
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Column(
                children: [
                  AppButton(
                    label: _page < _slides.length - 1 ? 'Next' : 'Get started',
                    onPressed: _next,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextButton(
                    onPressed: () => context.push('/auth/phone'),
                    child: const Text(
                      'I already have an account',
                      style: TextStyle(color: AppColors.secondary),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
        ),
      ),
    );
  }
}

class _Slide {
  const _Slide({required this.title, required this.body, required this.categories});
  final String title;
  final String body;
  final List<String> categories;
}

class _SlideView extends StatelessWidget {
  const _SlideView({required this.slide});
  final _Slide slide;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        children: [
          if (slide.categories.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: AppSpacing.sm,
              crossAxisSpacing: AppSpacing.sm,
              childAspectRatio: 1.5,
              children: slide.categories
                  .map((name) => _CategoryChip(name: name))
                  .toList(),
            ),
            const SizedBox(height: AppSpacing.lg),
          ] else ...[
            const SizedBox(height: AppSpacing.xl),
            Icon(
              Icons.verified_outlined,
              size: 80,
              color: AppColors.accent.withValues(alpha: 0.8),
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
          Text(
            slide.title,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w700),
            textAlign: TextAlign.left,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            slide.body,
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.build_circle_outlined, color: AppColors.secondary, size: 22),
          const SizedBox(height: 4),
          Text(name, style: const TextStyle(fontSize: 11, color: AppColors.textPrimary)),
        ],
      ),
    );
  }
}
