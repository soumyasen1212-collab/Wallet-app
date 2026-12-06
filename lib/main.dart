import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'qr_screens.dart';

const String baseUrl = 'http://localhost:3000';

void main() => runApp(const WalletApp());

class WalletApp extends StatelessWidget {
  const WalletApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Wallet Demo',
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: const LoginScreen(),
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final phoneCtrl = TextEditingController();
  final otpCtrl = TextEditingController();
  bool loading = false;
  String error = '';

  Future<void> login() async {
    setState(() {
      loading = true;
      error = '';
    });
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'phone': phoneCtrl.text.trim(),
          'otp': otpCtrl.text.trim(),
        }),
      );
      final data = jsonDecode(res.body);
      if (!mounted) return;
      if (res.statusCode == 200) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => HomeScreen(
              token: data['token'],
              name: data['name'],
              phone: phoneCtrl.text.trim(),
            ),
          ),
        );
      } else {
        setState(() => error = data['error'] ?? 'Kuch gadbad hui');
      }
    } catch (e) {
      setState(() => error = 'Server se connect nahi hua');
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Login')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              maxLength: 10,
              decoration: const InputDecoration(
                labelText: 'Phone number',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: otpCtrl,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(
                labelText: 'OTP (123456)',
                border: OutlineInputBorder(),
              ),
            ),
            if (error.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(error, style: const TextStyle(color: Colors.red)),
              ),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: loading ? null : login,
                child: Text(loading ? 'Wait...' : 'Login'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  final String token;
  final String name;
  final String phone;
  const HomeScreen({
    super.key,
    required this.token,
    required this.name,
    required this.phone,
  });
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String balance = '...';
  List<dynamic> history = [];

  Map<String, String> get headers =>
      {'Authorization': 'Bearer ${widget.token}'};

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    try {
      final b = await http.get(Uri.parse('$baseUrl/balance'), headers: headers);
      final h = await http.get(Uri.parse('$baseUrl/history'), headers: headers);
      if (!mounted) return;
      setState(() {
        balance = '₹${jsonDecode(b.body)['balance']}';
        history = jsonDecode(h.body);
      });
    } catch (e) {
      if (mounted) setState(() => balance = 'Error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Hello, ${widget.name}')),
      body: RefreshIndicator(
        onRefresh: refresh,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: Column(
                children: [
                  const Text('Wallet Balance'),
                  Text(
                    balance,
                    style: const TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              icon: const Icon(Icons.send),
              label: const Text('Send Money'),
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SendScreen(token: widget.token),
                  ),
                );
                refresh();
              },
            ),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.qr_code),
                  label: const Text('My QR'),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          MyQrScreen(phone: widget.phone, name: widget.name),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.qr_code_scanner),
                  label: const Text('Scan QR'),
                  onPressed: () async {
                    final phone = await Navigator.push<String>(
                      context,
                      MaterialPageRoute(builder: (_) => const ScanScreen()),
                    );
                    if (phone == null || !mounted) return;
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => SendScreen(
                          token: widget.token,
                          initialPhone: phone,
                        ),
                      ),
                    );
                    refresh();
                  },
                ),
              ),
            ]),
            const SizedBox(height: 24),
            const Text(
              'Transaction History',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const Divider(),
            if (history.isEmpty) const Text('Abhi koi transaction nahi'),
            ...history.map((t) {
              final sent = t['type'] == 'SENT';
              return ListTile(
                leading: Icon(
                  sent ? Icons.arrow_upward : Icons.arrow_downward,
                  color: sent ? Colors.red : Colors.green,
                ),
                title: Text(
                  sent ? 'To ${t['receiver_name']}' : 'From ${t['sender_name']}',
                ),
                subtitle: Text(
                  sent ? t['receiver_phone'] : t['sender_phone'],
                ),
                trailing: Text(
                  '${sent ? '-' : '+'}₹${t['amount']}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: sent ? Colors.red : Colors.green,
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class SendScreen extends StatefulWidget {
  final String token;
  final String? initialPhone;
  const SendScreen({super.key, required this.token, this.initialPhone});
  @override
  State<SendScreen> createState() => _SendScreenState();
}

class _SendScreenState extends State<SendScreen> {
  final phoneCtrl = TextEditingController();
  final amountCtrl = TextEditingController();
  final pinCtrl = TextEditingController();
  bool loading = false;
  String message = '';
  bool ok = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialPhone != null) phoneCtrl.text = widget.initialPhone!;
  }

  Future<void> send() async {
    setState(() {
      loading = true;
      message = '';
    });
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/send'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.token}',
        },
        body: jsonEncode({
          'toPhone': phoneCtrl.text.trim(),
          'amount': amountCtrl.text.trim(),
          'pin': pinCtrl.text.trim(),
        }),
      );
      final data = jsonDecode(res.body);
      ok = res.statusCode == 200;
      message = data['message'] ?? data['error'] ?? 'Kuch gadbad hui';
    } catch (e) {
      ok = false;
      message = 'Server se connect nahi hua';
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Send Money')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: ListView(
          children: [
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              maxLength: 10,
              decoration: const InputDecoration(
                labelText: 'Receiver ka phone',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: amountCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Amount (₹)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: pinCtrl,
              keyboardType: TextInputType.number,
              obscureText: true,
              maxLength: 6,
              decoration: const InputDecoration(
                labelText: 'PIN',
                border: OutlineInputBorder(),
              ),
            ),
            if (message.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  message,
                  style: TextStyle(color: ok ? Colors.green : Colors.red),
                ),
              ),
            FilledButton(
              onPressed: loading ? null : send,
              child: Text(loading ? 'Wait...' : 'Send'),
            ),
          ],
        ),
      ),
    );
  }
}