import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import 'login_page.dart';
import 'home_page.dart';

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (context, authProvider, _) {
        // Si authentifié: HomePage
        if (authProvider.isAuthenticated) {
          return const HomePage();
        }
        // Sinon: LoginPage
        return const LoginPage();
      },
    );
  }
}
