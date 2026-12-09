import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safishoe_app/core/widget/app_toast.dart';

import '../branch/branch_stock_inventory/presentation/povider/discount_notification_provider.dart';

import '../salesman/dashboard/presentation/screens/salesman_overview_screen.dart';
import '../salesman/my_activity/presentation/screens/my_activity_screen.dart';
import '../salesman/profile/presentation/screens/salesman_profile_screen.dart';

/// Salesman ka dashboard — sirf dekhne ke liye. Teen tabs: Home, Sale (apni
/// sale / return / exchange history) aur Profile. Nayi invoice, return ya
/// exchange yahan se nahi banti.
class SalesmanDashboard extends ConsumerStatefulWidget {
  const SalesmanDashboard({super.key});

  @override
  ConsumerState<SalesmanDashboard> createState() => _SalesmanDashboardState();
}

class _SalesmanDashboardState extends ConsumerState<SalesmanDashboard> {
  int _index = 0;

  static const _pages = [
    SalesmanOverviewScreen(),
    MyActivityScreen(),
    SalesmanProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    // Head office ne kisi article par discount lagaya / hataya.
    ref.listen(discountNotificationProvider, (_, next) {
      final message = next.value?.message;
      if (message == null) return;
      AppToast.info(
        message,
        title: 'Discount updated',
        icon: Icons.local_offer_outlined,
        seconds: 8,
      );
    });
    return Scaffold(
      body: SafeArea(child: _pages[_index]),
      bottomNavigationBar: NavigationBar(
        height: 64,
        backgroundColor: Colors.white,
        indicatorColor: const Color(0xFFE1E5EE),
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.point_of_sale_outlined),
            selectedIcon: Icon(Icons.point_of_sale),
            label: 'Sale',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
