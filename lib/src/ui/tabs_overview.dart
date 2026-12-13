import 'package:flutter/material.dart';

import '../state/browser_controller.dart';
import 'widgets/address_bar.dart';

class TabsOverviewPage extends StatelessWidget {
  const TabsOverviewPage({super.key, required this.controller});

  final BrowserController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final scheme = Theme.of(context).colorScheme;
        final tabs = controller.tabs;
        final columns = MediaQuery.sizeOf(context).width > 720 ? 3 : 2;

        return Scaffold(
          appBar: AppBar(
            title: Text('Вкладки · ${tabs.length}'),
            actions: [
              IconButton(
                tooltip: 'Приватная вкладка',
                onPressed: () {
                  controller.newTab(isPrivate: true);
                  Navigator.of(context).pop();
                },
                icon: const Icon(Icons.visibility_off_rounded),
              ),
              IconButton(
                tooltip: 'Закрыть все',
                onPressed: tabs.length <= 1
                    ? null
                    : () {
                        controller.closeAllTabs();
                        Navigator.of(context).pop();
                      },
                icon: const Icon(Icons.delete_sweep_rounded),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () {
              controller.newTab();
              Navigator.of(context).pop();
            },
            icon: const Icon(Icons.add_rounded),
            label: const Text('Новая вкладка'),
          ),
          body: GridView.builder(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.35,
            ),
            itemCount: tabs.length,
            itemBuilder: (context, index) {
              final tab = tabs[index];
              final isActive = index == controller.activeIndex;
              return InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  controller.selectTab(index);
                  Navigator.of(context).pop();
                },
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isActive ? scheme.primary : Colors.transparent,
                      width: 1.6,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (tab.isPrivate)
                            Icon(Icons.visibility_off_rounded,
                                size: 16, color: scheme.tertiary)
                          else
                            Icon(
                              tab.isSecure ? Icons.lock_rounded : Icons.public_rounded,
                              size: 15,
                              color: scheme.outline,
                            ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              tab.isPrivate ? 'Приватная' : 'Вкладка',
                              style: TextStyle(
                                fontSize: 11,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: () => controller.closeTab(index),
                            borderRadius: BorderRadius.circular(20),
                            child: Padding(
                              padding: const EdgeInsets.all(2),
                              child: Icon(Icons.close_rounded,
                                  size: 16, color: scheme.onSurfaceVariant),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: Text(
                          tabLabel(tab),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                      Text(
                        tab.url.isEmpty ? 'Новая вкладка' : tab.url,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: scheme.outline),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
