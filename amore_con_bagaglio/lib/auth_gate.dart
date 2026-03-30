import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'auth_page.dart';
import 'gallery_constants.dart';
import 'pair_local_prefs.dart';
import 'pair_setup_page.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key, required this.pairedHome});

  final Widget pairedHome;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (BuildContext context, AsyncSnapshot<User?> snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snap.data == null) {
          return const AuthPage();
        }
        return ValueListenableBuilder<Box<dynamic>>(
          valueListenable: Hive.box<dynamic>(kSettingsBoxName).listenable(
            keys: <dynamic>[kPairDocIdKey],
          ),
          builder: (BuildContext context, Box<dynamic> box, Widget? _) {
            final Object? raw = box.get(kPairDocIdKey);
            final String pid = raw?.toString().trim() ?? '';
            if (pid.isEmpty) {
              return const PairSetupPage();
            }
            return pairedHome;
          },
        );
      },
    );
  }
}
