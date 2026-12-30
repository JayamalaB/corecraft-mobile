import 'package:design_system/design_system.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app/di.dart';
import '../../shared/friendly_error.dart';
import '../../shared/widgets/partner_ui.dart';
import '../account/account_gate.dart';
import '../app_status/app_status.dart';
import '../help/help_sheet.dart';

/// One of the admin panel's content pages (Terms, Privacy, Cancellation, Refund).
class ContentPageLink {
  const ContentPageLink(this.key, this.title);
  final String key;
  final String title;
}

/// GET /public/pages → the pages the CoreCraft team has switched on.
Future<List<ContentPageLink>> loadContentPages(Dio dio) async {
  final res = await dio.get<Map<String, dynamic>>('/public/pages');
  final list = (res.data?['data'] as Map<String, dynamic>?)?['pages'] as List? ?? const <Object>[];
  return [
    for (final p in list.whereType<Map<String, dynamic>>())
      if (p['key'] is String) ContentPageLink(p['key'] as String, p['title'] as String? ?? p['key'] as String),
  ];
}

/// Settings and policies: app version, Terms / Privacy (from the admin panel), account
/// deletion request (Play Store rule) and log out.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final Future<List<ContentPageLink>> _pages = loadContentPages(getIt<Dio>());

  Future<void> _askToDelete() async {
    final contact = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete my account'),
        content: const Text(
          'The CoreCraft team deletes partner accounts on request, after any pending jobs and payouts '
          'are settled. Contact the team to ask for it.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Contact the team')),
        ],
      ),
    );
    if ((contact ?? false) && mounted) await showHelpSheet(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          StepHeader(title: 'Settings and policies', onBack: () => context.pop()),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const _GroupLabel('Policies'),
                PartnerCard(
                  padding: EdgeInsets.zero,
                  child: FutureBuilder<List<ContentPageLink>>(
                    future: _pages,
                    builder: (context, snap) {
                      if (snap.connectionState != ConnectionState.done) {
                        return const Padding(
                          padding: EdgeInsets.all(AppSpacing.lg),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      final pages = snap.data ?? const <ContentPageLink>[];
                      if (pages.isEmpty) {
                        final error = snap.error;
                        return Padding(
                          padding: const EdgeInsets.all(20),
                          child: Text(
                            error is DioException
                                ? friendlyError(error, 'Could not load the policies.')
                                : 'No policies have been published yet.',
                            style: GoogleFonts.inter(fontSize: 14, color: AppColors.textSecondary),
                          ),
                        );
                      }
                      return Column(
                        children: [
                          for (var i = 0; i < pages.length; i++) ...[
                            if (i > 0) const Divider(height: 1),
                            _Row(
                              icon: Icons.article_outlined,
                              label: pages[i].title,
                              onTap: () => context.push('/page/${pages[i].key}'),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                const _GroupLabel('Account'),
                PartnerCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      _Row(icon: Icons.support_agent, label: 'Help and support', onTap: () => showHelpSheet(context)),
                      const Divider(height: 1),
                      _Row(icon: Icons.person_remove_outlined, label: 'Delete my account', onTap: _askToDelete),
                      const Divider(height: 1),
                      _Row(icon: Icons.logout, label: 'Log out', color: AppColors.error, onTap: () => signOut(context)),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'CoreCraft Partner · version $kAppVersion',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One content page as plain text (GET /public/pages/:key).
class ContentPageScreen extends StatefulWidget {
  const ContentPageScreen({super.key, required this.pageKey});

  final String pageKey;

  @override
  State<ContentPageScreen> createState() => _ContentPageScreenState();
}

class _ContentPageScreenState extends State<ContentPageScreen> {
  late Future<Map<String, dynamic>> _page = _load();

  Future<Map<String, dynamic>> _load() async {
    final res = await getIt<Dio>().get<Map<String, dynamic>>('/public/pages/${Uri.encodeComponent(widget.pageKey)}');
    return res.data?['data'] as Map<String, dynamic>? ?? const {};
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _page,
      builder: (context, snap) {
        final page = snap.data;
        final title = page?['title'] as String? ?? 'Policy';
        final text = (page?['text'] as String? ?? '').trim();
        final error = snap.error;
        return Scaffold(
          body: Column(
            children: [
              StepHeader(title: title, onBack: () => context.pop()),
              Expanded(
                child: snap.connectionState != ConnectionState.done
                    ? const Center(child: CircularProgressIndicator())
                    : error != null
                        ? Padding(
                            padding: const EdgeInsets.all(AppSpacing.lg),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  error is DioException ? friendlyError(error, 'Could not open this page.') : 'Could not open this page.',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.inter(fontSize: 15, color: AppColors.textSecondary),
                                ),
                                TextButton(onPressed: () => setState(() => _page = _load()), child: const Text('Try again')),
                              ],
                            ),
                          )
                        : ListView(
                            padding: const EdgeInsets.all(20),
                            children: [
                              SelectableText(
                                text.isEmpty ? 'This page has no text yet.' : text,
                                style: GoogleFonts.inter(fontSize: 15, height: 1.6, color: AppColors.textPrimary),
                              ),
                            ],
                          ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: AppSpacing.sm),
        child: Text(
          text.toUpperCase(),
          style: GoogleFonts.inter(fontSize: 12.5, letterSpacing: 0.6, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
        ),
      );
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.label, required this.onTap, this.color});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) => ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
        leading: Icon(icon, color: color ?? AppColors.secondary),
        title: Text(
          label,
          style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w500, color: color ?? AppColors.textPrimary),
        ),
        trailing: color == null ? const Icon(Icons.chevron_right, color: AppColors.textSecondary) : null,
      );
}
