import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'admin_login_screen.dart';
import 'admin_screen.dart';
import 'api_client.dart';
import 'doctor_auth_screen.dart';
import 'doctor_dashboard_screen.dart';
import 'doctor_rejected_screen.dart';
import 'doctor_approved_screen.dart';
import 'doctor_waiting_screen.dart';
import 'navigation.dart';
import 'patient_auth_screen.dart';
import 'session_manager.dart';

/// Shared by SplashScreen's startup check, DoctorAuthScreen/PatientAuthScreen
/// (right after a real sign-in), and DoctorWaitingScreen's "refresh" button —
/// the one place that turns "there's a signed-in account" into "which
/// screen should they land on", for every role the real API now backs.
/// Returns null when nothing matched (e.g. the API being unreachable), so
/// callers can fall back to HomeScreen.
Future<Widget?> resolveFirebaseSignedInDestination() async {
  if (await SessionManager.getToken() == null) return null;
  try {
    final me = await ApiClient.getCurrentUser();
    final role = me['role']?.toString();
    if (role == 'ADMIN') return const AdminScreen();
    if (role == 'DOCTOR') {
      try {
        await ApiClient.getOwnDoctorProfile();
        return const DoctorDashboardScreen();
      } catch (_) {
        // No profile yet means this is the first resolve right after an
        // admin approved the application — show the "accepted" screen
        // before sending them to set up their profile. Once the profile
        // is saved, later sign-ins hit the branch above instead.
        return const DoctorApprovedScreen();
      }
    }
    // role == 'PATIENT' here — but that's also every doctor applicant's
    // role until an admin approves them (see AuthService.register), so a
    // pending/rejected application still has to be checked before
    // defaulting to the normal patient UI.
    try {
      final request = await ApiClient.getMyDoctorRequestStatus();
      if (request != null) {
        final status = request['status']?.toString();
        if (status == 'pending') return const DoctorWaitingScreen();
        if (status == 'rejected') {
          return DoctorRejectedScreen(reason: request['rejectionReason']?.toString());
        }
      }
    } catch (_) {
      // Couldn't check — fall through to the normal patient UI.
    }
    return const MainNavigation();
  } catch (_) {
    // API unreachable — nothing to resolve.
    return null;
  }
}

/// What kind of account (if any) this already-signed-in user actually has
/// — 'PATIENT', 'DOCTOR', 'ADMIN', or null when it can't be determined at
/// all. Unlike resolveFirebaseSignedInDestination(), a pending/rejected
/// doctor applicant still resolves to 'DOCTOR' here (via their
/// DoctorRequest, even before an admin flips their role) — used by the
/// auth screens to reject a role mismatch (e.g. a doctor's email entered
/// on the patient login form) instead of silently routing wherever the
/// account's real role leads.
Future<String?> resolveSignedInAccountKind() async {
  if (await SessionManager.getToken() == null) return null;
  try {
    final me = await ApiClient.getCurrentUser();
    final role = me['role']?.toString();
    if (role == 'PATIENT') {
      // Still PATIENT until an admin approves their application — but
      // they do have a doctor identity, so treat them as 'DOCTOR' here.
      try {
        final request = await ApiClient.getMyDoctorRequestStatus();
        if (request != null) return 'DOCTOR';
      } catch (_) {
        // Couldn't check — fall through to the real PATIENT role.
      }
    }
    return role;
  } catch (_) {
    return null;
  }
}

/// The path the app was opened at (e.g. "/admin" for ".../#/admin"), read
/// once at startup. Flutter Web's `routes` table only matches URLs that
/// change *after* boot (a link clicked inside an already-running app); on
/// the very first load `home: SplashScreen()` always wins regardless of
/// the URL, so a direct visit to "/admin" needs this to be checked
/// explicitly inside _getStartScreen() below.
String _initialPath = '';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _initialPath = Uri.base.fragment;
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: Colors.white,
        canvasColor: Colors.white,
        dialogBackgroundColor: Colors.white,
        popupMenuTheme: const PopupMenuThemeData(color: Colors.white),
        bottomSheetTheme: const BottomSheetThemeData(backgroundColor: Colors.white),
        datePickerTheme: const DatePickerThemeData(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
        ),
        dropdownMenuTheme: const DropdownMenuThemeData(
          menuStyle: MenuStyle(backgroundColor: WidgetStatePropertyAll(Colors.white)),
        ),
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue, surface: Colors.white),
        useMaterial3: true,
        fontFamily: GoogleFonts.cairo().fontFamily,
        textTheme: GoogleFonts.cairoTextTheme(),
      ),
      routes: {
        '/main': (_) => const MainNavigation(),
        // Deliberately NOT registered here: a browser URL that names a
        // route Flutter Web finds in this table (e.g. "/admin") is used as
        // the initial route directly, racing the Splash → Animation boot
        // sequence below instead of waiting for it. /admin is reached
        // only through _initialPath in _getStartScreen(), after that
        // sequence finishes.
      },
      home: const SplashScreen(),
    );
  }
}

//////////////////////////////////////////////////////////////
/// 1️⃣ Splash Screen
//////////////////////////////////////////////////////////////

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {

  @override
  void initState() {
    super.initState();

    Timer(const Duration(seconds: 2), () {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const AnimationScreen()),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.blue.shade700,
      body: Center(
        child: Text(
          "MediGo",
          style: TextStyle(
            color: Colors.white,
            fontSize: 36,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}

//////////////////////////////////////////////////////////////
/// 2️⃣ Animation Screen
//////////////////////////////////////////////////////////////

class AnimationScreen extends StatefulWidget {
  const AnimationScreen({super.key});

  @override
  State<AnimationScreen> createState() => _AnimationScreenState();
}

class _AnimationScreenState extends State<AnimationScreen>
    with SingleTickerProviderStateMixin {

  late AnimationController controller;
  late Animation<double> scaleAnimation;

  @override
  void initState() {
    super.initState();

    controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );

    scaleAnimation = Tween<double>(begin: 0.5, end: 1.2).animate(
      CurvedAnimation(parent: controller, curve: Curves.easeInOut),
    );

    controller.forward();

    Timer(const Duration(seconds: 3), () async {
      final nextScreen = await _getStartScreen();
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => nextScreen),
      );
    });
  }

  Future<Widget> _getStartScreen() async {
    // Real signed-in session first (patients, doctors and admins — see
    // patient_auth_screen.dart / doctor_auth_screen.dart / admin_login_screen.dart).
    final realDestination = await resolveFirebaseSignedInDestination();
    if (realDestination != null) return realDestination;

    if (_initialPath == '/admin') return const AdminLoginScreen();

    return const HomeScreen();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: ScaleTransition(
          scale: scaleAnimation,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Icon(Icons.local_pharmacy, size: 80, color: Colors.blue),
              SizedBox(height: 10),
              Text(
                "MediGo",
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

//////////////////////////////////////////////////////////////
/// 3️⃣ Home Screen
//////////////////////////////////////////////////////////////

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [

            const SizedBox(height: 30),

            const Text(
              "احجز موعدك الآن",
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Colors.blue,
              ),
            ),

            const SizedBox(height: 30),

            // صورة (تقدر تبدلها بأي asset)
            Expanded(
              child: Image.asset('assets/images/splah.jpg')
            ),

            const SizedBox(height: 20),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [

                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {

                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const DoctorAuthScreen()),
                        );

                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                      ),
                      child: const Text("سجل ك دكتور",style: TextStyle(color: Colors.white,fontWeight: FontWeight.w700,fontSize: 14),),
                    ),
                  ),

                  const SizedBox(width: 10),

                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const PatientAuthScreen()),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 15),
                      ),
                      child:  Text("سجل ك مريض",style: TextStyle(fontWeight: FontWeight.w700,fontSize: 14,color: Colors.black),),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }
}