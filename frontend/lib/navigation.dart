import 'package:flutter/material.dart';
import 'appoitment_screen.dart';
import 'home_screen.dart';
import 'profile_screen.dart';
import 'responsive.dart';

class MainNavigation extends StatefulWidget {
  final int initialIndex;
  const MainNavigation({super.key, this.initialIndex = 0});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  late int currentIndex;

  @override
  void initState() {
    super.initState();
    currentIndex = widget.initialIndex;
  }

  final List<Widget> screens = [
    const HomePage(),
    const AppointmentsScreen(),
    const ProfileScreen(),
  ];

  static const _destinations = [
    (icon: Icons.home, label: 'الرئيسية'),
    (icon: Icons.calendar_today, label: 'معاملاتي'),
    (icon: Icons.person, label: 'حسابي'),
  ];

  @override
  Widget build(BuildContext context) {
    // Appropriate web navigation per the spec: a side rail once there's
    // room for one, instead of a phone's bottom bar simply stretched wide.
    final useRail = isTablet(context);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: useRail
            ? Row(
                children: [
                  NavigationRail(
                    selectedIndex: currentIndex,
                    onDestinationSelected: (i) =>
                        setState(() => currentIndex = i),
                    labelType: NavigationRailLabelType.all,
                    backgroundColor: Colors.white,
                    selectedIconTheme: const IconThemeData(color: Colors.blue),
                    selectedLabelTextStyle: const TextStyle(color: Colors.blue),
                    destinations: _destinations
                        .map((d) => NavigationRailDestination(
                              icon: Icon(d.icon),
                              label: Text(d.label),
                            ))
                        .toList(),
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(
                    child: IndexedStack(index: currentIndex, children: screens),
                  ),
                ],
              )
            : IndexedStack(index: currentIndex, children: screens),
        bottomNavigationBar: useRail
            ? null
            : BottomNavigationBar(
                backgroundColor: Colors.white,
                selectedItemColor: Colors.blue,
                unselectedItemColor: Colors.grey,
                currentIndex: currentIndex,
                onTap: (index) => setState(() => currentIndex = index),
                items: _destinations
                    .map((d) => BottomNavigationBarItem(
                        icon: Icon(d.icon), label: d.label))
                    .toList(),
              ),
      ),
    );
  }
}
