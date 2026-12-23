import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

const _tabs = [
  (icon: Icons.air, label: 'Lung'),
  (icon: Icons.checklist, label: 'Plan'),
  (icon: Icons.show_chart, label: 'Trends'),
  (icon: Icons.settings, label: 'Settings'),
];

/// Bottom tabs on phones, a side rail on wide windows (ADR-0021). On phones the
/// lung's own screen has no tabs, so the air can fill it (ADR-0028).
class Shell extends StatelessWidget {
  const Shell({super.key, required this.tabs});
  final StatefulNavigationShell tabs;

  @override
  Widget build(BuildContext context) => PopScope(
    // The system's back button leads to the lung before it leaves the app.
    canPop: tabs.currentIndex == 0,
    onPopInvokedWithResult: (left, _) {
      if (!left) tabs.goBranch(0);
    },
    child: _frame(context),
  );

  Widget _frame(BuildContext context) {
    if (MediaQuery.sizeOf(context).width < 720) {
      return Scaffold(
        resizeToAvoidBottomInset: false,
        // Scaffold hides the system's bar from the body, because the tabs cover
        // it. The lung's screen has no tabs and has to stay clear of it itself.
        body: Builder(
          builder: (body) => MediaQuery(
            data: MediaQuery.of(tabs.currentIndex == 0 ? context : body),
            child: tabs,
          ),
        ),
        bottomNavigationBar: AnimatedSwitcher(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 260),
          switchInCurve: Curves.easeOutCubic,
          transitionBuilder: (bar, up) => SizeTransition(
            sizeFactor: up,
            alignment: Alignment.topCenter,
            child: bar,
          ),
          child: tabs.currentIndex == 0
              ? const SizedBox(width: double.infinity)
              : NavigationBar(
                  selectedIndex: tabs.currentIndex,
                  onDestinationSelected: tabs.goBranch,
                  destinations: [
                    for (final t in _tabs)
                      NavigationDestination(icon: Icon(t.icon), label: t.label),
                  ],
                ),
        ),
      );
    }
    return Scaffold(
      // Numbers are typed in dialogs, which make room for the keyboard
      // themselves. The screen behind them stays still.
      resizeToAvoidBottomInset: false,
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
