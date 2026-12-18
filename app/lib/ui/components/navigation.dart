
import 'package:app/ui/screens/onboarding.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';


class ScaffoldWithNavbar extends ConsumerStatefulWidget {
  const ScaffoldWithNavbar({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<ScaffoldWithNavbar> createState() => _ScaffoldWithNavbarState();
}

class _ScaffoldWithNavbarState extends ConsumerState<ScaffoldWithNavbar> {


  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          widget.child,
          OnboardingPage(showCuentionary: "false",),
        ],
      ),
    );
  }
}
