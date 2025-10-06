import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';
import 'second_page.dart';
import 'api_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'constants.dart';
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Smart App',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        textTheme: TextTheme(
          headlineLarge: const TextStyle(
            fontSize: kIsWeb ? 60 : 32, // 🔥 change here for all big titles
            fontWeight: FontWeight.bold,
            color: Colors.blue,
          ),
          headlineMedium: const TextStyle(
            fontSize: kIsWeb ? 35 : 24, // 🔥 medium titles
            fontWeight: FontWeight.bold,
            color: Colors.black,
          ),
          bodyMedium: TextStyle(
            fontSize: kIsWeb ? 30 : 16, // 🔥 normal text
            color: Colors.grey[700],
          ),
          bodySmall: const TextStyle(
            fontSize: kIsWeb ? 18 : 14, // 🔥 small text
            color: Colors.blue,
          ),
        ),
      ),
      home: const LoginPage(),
    );
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController usernameController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final ApiService apiService = ApiService();
  final LocalAuthentication auth = LocalAuthentication();

  bool isLoading = false;
  bool biometricEnabled = false;

  @override
  void initState() {
    super.initState();
    _loadBiometricSetting();
  }

  Future<void> _loadBiometricSetting() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      biometricEnabled = prefs.getBool('biometric_enabled') ?? false;
    });
  }

  Future<void> _authenticateBiometric() async {
    try {
      bool canCheck = await auth.canCheckBiometrics;
      if (!canCheck) return;

      bool didAuthenticate = await auth.authenticate(
        localizedReason: 'Place your finger on the sensor',
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: true,
        ),
      );

      if (didAuthenticate) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => const SecondPage(loggedInUser: 'User'),
          ),
        );
      }
    } catch (e) {
      print("Biometric auth error: $e");
    }
  }

  void login() async {
    if (biometricEnabled) return;

    final username = usernameController.text.trim();
    final password = passwordController.text.trim();

    if (username.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter username and password')),
      );
      return;
    }

    setState(() => isLoading = true);
    final token = await apiService.login(username, password);
    setState(() => isLoading = false);

    if (token != null) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => SecondPage(loggedInUser: username),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Login failed ❌')),
      );
    }
  }

  void _showForgotPasswordDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Forgot password?', style: Theme.of(context).textTheme.headlineMedium),
        content: Text(
          'Please contact the administrator to help you reset your password.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('OK', style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const blueColor = Colors.blue;
    const bool isWeb = kIsWeb;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: Container(
              width: isWeb ? 400 : double.infinity,
              constraints: isWeb ? const BoxConstraints(maxWidth: 500) : const BoxConstraints(),
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Text('SMART APP', style: AppTextStyles.desgin1),
                  const SizedBox(height: 10),
                  const Text('HELLO!', style: AppTextStyles.desgin2),
                  const SizedBox(height: 5),
                  const Text('Login to your account', style:AppTextStyles.desgin2),
                  const SizedBox(height: 40),

                  // Username
                  TextField(
                    controller: usernameController,
                    enabled: !biometricEnabled,
                    decoration: const InputDecoration(
                      labelText: 'Username',
                      enabledBorder: UnderlineInputBorder(
                        borderSide: BorderSide(color: blueColor),
                      ),
                      focusedBorder: UnderlineInputBorder(
                        borderSide: BorderSide(color: blueColor, width: 2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Password
                  TextField(
                    controller: passwordController,
                    obscureText: true,
                    enabled: !biometricEnabled,
                    decoration: const InputDecoration(
                      labelText: 'Password',
                      enabledBorder: UnderlineInputBorder(
                        borderSide: BorderSide(color: blueColor),
                      ),
                      focusedBorder: UnderlineInputBorder(
                        borderSide: BorderSide(color: blueColor, width: 2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 30),

                  // Login button
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: blueColor,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                      onPressed: biometricEnabled || isLoading ? null : login,
                      child: isLoading
                          ? const CircularProgressIndicator(
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            )
                          : Text('Login', style: Theme.of(context).textTheme.bodyMedium),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Biometric login button
                  if (biometricEnabled) ...[
                    GestureDetector(
                      onTap: _authenticateBiometric,
                      child: Column(
                        children: [
                          const Icon(Icons.fingerprint, size: 80, color: blueColor),
                          const SizedBox(height: 10),
                          Text('Put your finger here', style: Theme.of(context).textTheme.bodySmall),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],

                  GestureDetector(
                    onTap: biometricEnabled ? null : _showForgotPasswordDialog,
                    child: Text(
                      'Forget password?',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            decoration: TextDecoration.underline,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
