import 'dart:io';
import 'package:flutter/material.dart';

//Flutter Desktop App for Pre-Exam System Validation
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(MyApp());
}

Future<void> clearSEBData() async {
  try {
    final dir = Directory(r'C:\Users\Himanshu\AppData\Local\SafeExamBrowser');

    if (dir.existsSync()) {
      dir.deleteSync(recursive: true);
      print("SEB local data cleared");
    }
  } catch (e) {
    print("Error clearing SEB data: $e");
  }
}

Future<void> killSEB() async {
  try {
    // Kill SEB main process (with child processes)
    await Process.run('taskkill', ['/F', '/T', '/IM', 'SafeExamBrowser.exe']);

    // Kill SEB service
    await Process.run('sc', ['stop', 'SEBWindowsService']);

    // Kill remaining SEB-related processes
    await Process.run('taskkill', ['/F', '/IM', 'SEBWindowsService.exe']);
    await Process.run('taskkill', ['/F', '/IM', 'SebClient.exe']);
    await Process.run('taskkill', ['/F', '/IM', 'sebserver.exe']);

    // 🔴 MOST IMPORTANT (YOUR ISSUE)
    await Process.run('taskkill', ['/F', '/IM', 'SRServer.exe']);

    print("All SEB processes including SRServer killed");
  } catch (e) {
    print("Error killing SEB: $e");
  }
}

/// ---------------- SEB LAUNCH FUNCTION ----------------
Future<void> launchSEB() async {
  final sebPath =
      r'C:\Program Files\SafeExamBrowser\Application\SafeExamBrowser.exe';
  final configPath = r'C:\seb\exam.seb';

  if (!File(sebPath).existsSync()) {
    print("SEB not installed");
    return;
  }

  if (!File(configPath).existsSync()) {
    print("SEB config missing");
    return;
  }

  try {
    await Process.start(sebPath, [configPath], mode: ProcessStartMode.detached);
  } catch (e) {
    print("Error launching SEB: $e");
  }
}

/// ---------------- PROCESS CHECK ----------------
Future<List<String>> getRunningProcesses() async {
  final result = await Process.run('tasklist', []);
  final output = result.stdout.toString().toLowerCase();
  return output.split('\n');
}

/// ---------------- BLOCKED APPS ----------------
List<String> blockedApps = [
  // 'anydesk',
  'teamviewer',
  // 'chrome',
  'firefox',
  // 'msedge',
  'obs',
  'zoom',
];

Future<List<String>> checkBlockedApps() async {
  final processes = await getRunningProcesses();
  List<String> found = [];
  for (var app in blockedApps) {
    if (processes.any((p) => p.contains(app))) {
      found.add(app);
    }
  }

  return found;
}

/// ---------------- APP ----------------
class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(debugShowCheckedModeBanner: false, home: LoginScreen());
  }
}

/// ---------------- LOGIN SCREEN ----------------
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool isChecking = false;
  bool isReady = false;
  String currentCheckingApp = "";
  List<String> checkedApps = [];

  /// ---------------- START EXAM FLOW ----------------
  Future<void> startExam() async {
    setState(() {
      isChecking = true;
      isReady = false;
      checkedApps.clear();
    });

    final processes = await getRunningProcesses();

    for (var app in blockedApps) {
      setState(() {
        currentCheckingApp = app;
      });

      await Future.delayed(const Duration(seconds: 1));

      bool isRunning = processes.any((p) => p.contains(app));

      if (isRunning) {
        setState(() {
          isChecking = false;
        });

        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text("Restricted App Running ❌"),
            content: Text("Please close '$app' before starting exam."),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text("OK"),
              ),
            ],
          ),
        );
        return;
      }

      checkedApps.add(app);
      setState(() {});
    }

    // ✅ All apps passed
    setState(() {
      isChecking = false;
      isReady = true;
    });
    await killSEB();
    await Future.delayed(Duration(seconds: 3));
    await clearSEBData(); // 2. clear broken session
    await Future.delayed(Duration(seconds: 1));
    await Future.delayed(const Duration(seconds: 2));

    await launchSEB();

    exit(0);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: isChecking
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 20),

                  Text("Checking: $currentCheckingApp"),

                  const SizedBox(height: 20),

                  ...blockedApps.map((app) {
                    bool done = checkedApps.contains(app);
                    bool current = app == currentCheckingApp;

                    return ListTile(
                      leading: done
                          ? const Icon(Icons.check_circle, color: Colors.green)
                          : current
                          ? const CircularProgressIndicator()
                          : const Icon(Icons.hourglass_empty),
                      title: Text(app),
                    );
                  }).toList(),
                ],
              )
            : ElevatedButton(
                onPressed: startExam,
                child: const Text("Start Exam"),
              ),
      ),
    );
  }
}
