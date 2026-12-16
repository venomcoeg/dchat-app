import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../main.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _name     = TextEditingController();
  final _phone    = TextEditingController();
  final _email    = TextEditingController();
  final _password = TextEditingController();
  final _formKey  = GlobalKey<FormState>();
  bool _isLogin = true;
  bool _loading = false;
  String? _error;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() { _loading = true; _error = null; });
    try {
      if (_isLogin) {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: _email.text.trim(),
          password: _password.text.trim(),
        );
      } else {
        final cred = await FirebaseAuth.instance
            .createUserWithEmailAndPassword(
          email: _email.text.trim(),
          password: _password.text.trim(),
        );

        // Simpan profil ke Firestore
        await FirebaseFirestore.instance
            .collection("users")
            .doc(cred.user!.uid)
            .set({
          "uid": cred.user!.uid,
          "name": _name.text.trim(),
          "phone": _phone.text.trim(),
          "email": _email.text.trim(),
          "createdAt": FieldValue.serverTimestamp(),
        });

        // Update display name di Firebase Auth
        await cred.user!.updateDisplayName(_name.text.trim());
      }
    } on FirebaseAuthException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 48),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Logo
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: kAccent,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.chat_rounded,
                          color: Colors.white, size: 26),
                    ),
                    const SizedBox(width: 12),
                    const Text(
                      "DChat",
                      style: TextStyle(
                        color: kTextPrimary,
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 48),
                Text(
                  _isLogin ? "Selamat datang kembali" : "Buat akun baru",
                  style: const TextStyle(
                      color: kTextPrimary,
                      fontSize: 22,
                      fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  _isLogin
                      ? "Masuk untuk melanjutkan"
                      : "Daftar dan mulai mengobrol",
                  style: const TextStyle(color: kTextSub, fontSize: 14),
                ),
                const SizedBox(height: 36),

                // Kolom khusus daftar
                if (!_isLogin) ...[
                  // Nama
                  TextFormField(
                    controller: _name,
                    style: const TextStyle(color: kTextPrimary),
                    decoration: const InputDecoration(
                      labelText: "Nama lengkap",
                      labelStyle: TextStyle(color: kTextSub),
                      prefixIcon: Icon(Icons.person_outline, color: kAccent),
                    ),
                    validator: (v) => v != null && v.trim().length >= 2
                        ? null
                        : "Nama minimal 2 huruf",
                  ),
                  const SizedBox(height: 16),

                  // Nomor HP
                  TextFormField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    style: const TextStyle(color: kTextPrimary),
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    decoration: const InputDecoration(
                      labelText: "Nomor HP (cth: 08123456789)",
                      labelStyle: TextStyle(color: kTextSub),
                      prefixIcon: Icon(Icons.phone_outlined, color: kAccent),
                    ),
                    validator: (v) {
                      if (v == null || v.isEmpty) return "Nomor HP wajib diisi";
                      if (v.length < 9) return "Nomor HP tidak valid";
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                ],

                // Email
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  style: const TextStyle(color: kTextPrimary),
                  decoration: const InputDecoration(
                    labelText: "Email",
                    labelStyle: TextStyle(color: kTextSub),
                    prefixIcon:
                        Icon(Icons.email_outlined, color: kAccent),
                  ),
                  validator: (v) => v != null && v.contains("@")
                      ? null
                      : "Email tidak valid",
                ),
                const SizedBox(height: 16),

                // Kata sandi
                TextFormField(
                  controller: _password,
                  obscureText: true,
                  style: const TextStyle(color: kTextPrimary),
                  decoration: const InputDecoration(
                    labelText: "Kata sandi",
                    labelStyle: TextStyle(color: kTextSub),
                    prefixIcon:
                        Icon(Icons.lock_outline, color: kAccent),
                  ),
                  validator: (v) => v != null && v.length >= 6
                      ? null
                      : "Minimal 6 karakter",
                ),
                const SizedBox(height: 12),

                if (_error != null)
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                          color: Colors.red.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline,
                            color: Colors.redAccent, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(_error!,
                              style: const TextStyle(
                                  color: Colors.redAccent, fontSize: 13)),
                        ),
                      ],
                    ),
                  ),

                const SizedBox(height: 28),

                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _loading ? null : _submit,
                    child: _loading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : Text(
                            _isLogin ? "Masuk" : "Daftar",
                            style: const TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w600),
                          ),
                  ),
                ),
                const SizedBox(height: 20),

                Center(
                  child: TextButton(
                    onPressed: () => setState(() {
                      _isLogin = !_isLogin;
                      _error = null;
                    }),
                    child: RichText(
                      text: TextSpan(
                        style: const TextStyle(
                            color: kTextSub, fontSize: 14),
                        children: [
                          TextSpan(
                            text: _isLogin
                                ? "Belum punya akun? "
                                : "Sudah punya akun? ",
                          ),
                          TextSpan(
                            text: _isLogin ? "Daftar" : "Masuk",
                            style: const TextStyle(
                                color: kAccent,
                                fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
