import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

const _tabs = [
  (icon: Icons.air, label: 'Lung'),
  (icon: Icons.checklist, label: 'Plan'),
  (icon: Icons.show_chart, label: 'Trends'),
  (icon: Icons.settings, label: 'Settings'),
];

/// Bottom tabs on phones, a side rail on wide windows (ADR-0021).
class Shell extends StatelessWidget {
  const Shell({super.key, required this.tabs});
  final StatefulNavigationShell tabs;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.sizeOf(context).width < 720) {
      return Scaffold(
        body: tabs,
        bottomNavigationBar: NavigationBar(
          selectedIndex: tabs.currentIndex,
          onDestinationSelected: tabs.goBranch,
          destinations: [
            for (final t in _tabs)
              NavigationDestination(icon: Icon(t.icon), label: t.label),
          ],
        ),
      );
    }
    return Scaffold(
      body: Row(
        children: [
          SafeArea(
            child: NavigationRail(
              labelType: NavigationRailLabelType.all,
              selectedIndex: tabs.currentIndex,
              onDestinationSelected: tabs.goBranch,
              destinations: [
                for (final t in _tabs)
                  NavigationRailDestination(
                    icon: Icon(t.icon),
                    label: Text(t.label),
                  ),
              ],
            ),
          ),
          const VerticalDivider(width: 1),
          Expanded(child: tabs),
        ],
      ),
    );
  }
}
