import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../data/models/catalogue_model.dart';
import '../../../data/repositories/catalogue_repository.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _ctrl = TextEditingController();
  final _focus = FocusNode();

  List<ServiceModel> _results = [];
  bool _loading = false;
  bool _searched = false;

  @override
  void initState() {
    super.initState();
    _focus.requestFocus();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _search(String q) async {
    if (q.trim().isEmpty) {
      setState(() { _results = []; _searched = false; });
      return;
    }
    setState(() { _loading = true; _searched = true; });
    final result = await context.read<CatalogueRepository>().searchServices(q.trim());
    result.fold(
      (_) => setState(() { _results = []; _loading = false; }),
      (list) => setState(() { _results = list; _loading = false; }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        leading: BackButton(color: Colors.white),
        titleSpacing: 0,
        title: TextField(
          controller: _ctrl,
          focusNode: _focus,
          onChanged: _search,
          style: const TextStyle(color: Colors.white),
          cursorColor: Colors.white,
          decoration: const InputDecoration(
            hintText: 'Search services...',
            hintStyle: TextStyle(color: Colors.white60),
            border: InputBorder.none,
          ),
        ),
        actions: [
          if (_ctrl.text.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.close, color: Colors.white),
              onPressed: () {
                _ctrl.clear();
                _search('');
              },
            ),
        ],
      ),
      body: _loading
          ? const LoadingView()
          : !_searched
              ? const Center(
                  child: Text('Type to search services',
                      style: TextStyle(color: AppColors.textSecondary)))
              : _results.isEmpty
                  ? const Center(
                      child: Text('No services found',
                          style: TextStyle(color: AppColors.textSecondary)))
                  : ListView.separated(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      itemCount: _results.length,
                      separatorBuilder: (_, __) =>
                          const Divider(height: 1, color: AppColors.border),
                      itemBuilder: (_, i) {
                        final svc = _results[i];
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                              vertical: 6, horizontal: 0),
                          leading: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: AppColors.primaryTint,
                              borderRadius:
                                  BorderRadius.circular(AppSpacing.radiusSm),
                            ),
                            child: Center(
                              child: svc.icon != null && svc.icon!.isNotEmpty
                                  ? Text(svc.icon!,
                                      style: const TextStyle(fontSize: 22))
                                  : const Icon(Icons.build_circle_outlined,
                                      color: AppColors.secondary, size: 22),
                            ),
                          ),
                          title: Text(svc.name,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primary)),
                          subtitle: svc.categoryName != null
                              ? Text(svc.categoryName!,
                                  style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary))
                              : null,
                          trailing: const Icon(Icons.chevron_right,
                              color: AppColors.textHint),
                          onTap: () => context.push('/service/${svc.id}'),
                        );
                      },
                    ),
    );
  }
}
