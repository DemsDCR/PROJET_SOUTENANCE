import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:rende_vous/models/company_model.dart';
import 'package:rende_vous/screens/auth/company_detail.dart';
import 'package:rende_vous/screens/auth/register_screen.dart';
import 'package:rende_vous/services/company_service.dart';
import '../../services/multi_pme_auth_service.dart';
import 'changer_passwrod.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({Key? key}) : super(key: key);

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _isLoading = false;
  String _searchQuery = '';
  bool _obscurePassword = true;
  String? _errorText;

  final MultiPmeAuthService _authService = MultiPmeAuthService();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  bool _isValidEmail(String email) =>
      RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(email);

  Future<void> _forgotPassword() async {
    final email = _emailController.text.trim();
    if (email.isEmpty || !_isValidEmail(email)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Entrez un email valide pour réinitialiser.')),
      );
      return;
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Email de réinitialisation envoyé.')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur: $e')),
      );
    }
  }
  // Fonction de connexion
  Future<void> _login() async {
    if (_emailController.text.isEmpty || _passwordController.text.isEmpty) {
      setState(() => _errorText = 'Email et mot de passe sont requis');
      return;
    }
    if (!_isValidEmail(_emailController.text)) {
      setState(() => _errorText = 'Adresse email invalide');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final authResult = await _authService.authenticateUser(
        _emailController.text.trim(),
        _passwordController.text.trim(),
      );

      final String? redirectRoute = authResult['redirectRoute'] as String?;
      final String? role = authResult['role'] as String?;
      final bool mustChange = (authResult['mustChangePassword'] == true);
      final String? userId = (authResult['user'] as User?)?.uid;

      if (role == 'employee' && mustChange && userId != null) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => ChangePasswordScreen(userId: userId),
          ),
        );
      } else if (redirectRoute != null) {
        Navigator.pushReplacementNamed(context, redirectRoute);
      }
    } on FirebaseAuthException catch (e) {
      String errorMessage = 'Erreur de connexion';
      if (e.code == 'user-not-found') errorMessage = 'Aucun utilisateur trouvé';
      if (e.code == 'wrong-password') errorMessage = 'Mot de passe incorrect';
      setState(() => _errorText = errorMessage);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(errorMessage)),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  // --- APPBAR MODERNE ---
  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: Colors.white,
      elevation: 3,
      toolbarHeight: 70,
      titleSpacing: 12,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(12)),
      ),
      title: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [Color(0xFF1976D2), Color(0xFF42A5F5)],
              ),
            ),
            child: const Icon(Icons.schedule, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 8),
          Text('GESTION RDV PME ',
              style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w700,
                  fontSize: 18,
                  color: const Color(0xFF0D47A1))),
          const Spacer(),
          SizedBox(width: 250, child: _buildSearchField()),
        ],
      ),
    );
  }

  Widget _buildSearchField() {
    return TextField(
      onChanged: (value) => setState(() => _searchQuery = value.toLowerCase()),
      style: GoogleFonts.poppins(fontSize: 14),
      decoration: InputDecoration(
        hintText: 'Rechercher une PME...',
        hintStyle: GoogleFonts.poppins(color: Colors.grey.shade500),
        suffixIcon: const Icon(Icons.search, color: Colors.grey, size: 20),
        filled: true,
        fillColor: Colors.grey.shade100,
        contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
Widget _buildCompaniesList() {
  return SizedBox(
    height: 100,
    child: StreamBuilder<List<CompanyModel>>(
      stream: CompanyService().getAllCompaniesPublic(),
      
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(strokeWidth: 2));
        }

        if (snapshot.hasError) {
          return const Center(child: Text('Erreur de chargement'));
        }

        // Récupération des entreprises (PME)
        var companies = snapshot.data ?? [];

        //  Filtrer uniquement les PME approuvées (status = 'active')
        companies = companies
            .where((c) => c.status.toLowerCase() == 'active')
            .toList();

        //  Si recherche active, filtrer sur nom ou description
        if (_searchQuery.isNotEmpty) {
          final query = _searchQuery.toLowerCase();
          companies = companies.where((c) {
            final name = c.name.toLowerCase();
            final desc = c.description.toLowerCase();
            return name.contains(query) || desc.contains(query);
          }).toList();
        }

        if (companies.isEmpty) {
          return const Center(child: Text('Aucune entreprise approuvée trouvée'));
        }

        return ListView.builder(
          scrollDirection: Axis.horizontal,
          itemCount: companies.length,
          itemBuilder: (context, index) {
            final company = companies[index];
            return GestureDetector(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => CompanyDetailsPage(company: company),
                ),
              ),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    )
                  ],
                ),
                child: Row(
                  children: [
                    const Icon(Icons.business, color: Colors.blueAccent, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      company.name,
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w600,
                        color: Colors.blueAccent.shade700,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ),
  );
}

Widget _buildParagraphCard() {
  return Container(
    margin: const EdgeInsets.symmetric(vertical: 16),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(24),
      gradient: LinearGradient(
        colors: [
          Colors.white.withOpacity(0.1),
          const Color(0xFF1976D2).withOpacity(0.9),
        ],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      boxShadow: [
        BoxShadow(
          color: Colors.blueAccent.withOpacity(0.3),
          blurRadius: 20,
          offset: const Offset(0, 10),
        ),
      ],
      border: Border.all(color: Colors.white.withOpacity(0.2), width: 1.5),
    ),
    child: Padding(
      padding: const EdgeInsets.all(28.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.business_center,
            size: 48,
            color: Colors.white,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Bienvenue ',
                  style: GoogleFonts.poppins(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Cette plateforme aide les PME sénégalaises à gérer leurs rendez-vous et permet aux clients de réserver rapidement et facilement.',
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    color: Colors.white.withOpacity(0.9),
                    height: 1.6,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}



  Widget _buildRightForm() {
    return Card(
      elevation: 10,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      shadowColor: Colors.blue.shade100,
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Connexion',
                style: GoogleFonts.poppins(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF1976D2))),
            const SizedBox(height: 24),
            _buildTextField('Adresse email', Icons.email_outlined,
                _emailController, false),
            _buildTextField('Mot de passe', Icons.lock_outline,
                _passwordController, true),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _isLoading ? null : _forgotPassword,
                child: Text(
                  'Mot de passe oublié ?',
                  style: GoogleFonts.poppins(color: const Color(0xFF1976D2), fontWeight: FontWeight.w600),
                ),
              ),
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 8),
              Text(
                _errorText!,
                style: GoogleFonts.poppins(color: Colors.red.shade700, fontSize: 13),
              ),
            ],
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _isLoading ? null : _login,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1976D2),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                elevation: 4,
              ),
              child: _isLoading
                  ? const CircularProgressIndicator(
                      strokeWidth: 2, valueColor: AlwaysStoppedAnimation(Colors.white))
                  : Text('Se connecter',
                      style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                          fontSize: 16)),
            ),
            const SizedBox(height: 10),
            Row(
  mainAxisAlignment: MainAxisAlignment.center,
  children: [
    Text(
      'Pas encore de compte ? ',
      style: GoogleFonts.poppins(
        color: Colors.grey.shade700,
        fontSize: 15,
      ),
    ),
    TextButton(
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (c) => const RegisterScreen()),
      ),
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
      child: Text(
        "S'inscrire",
        style: GoogleFonts.poppins(
          fontWeight: FontWeight.w600,
          fontSize: 15,
          color: const Color(0xFF1976D2),
        ),
      ),
    ),
  ],
)

          ],
        ),
      ),
    );
  }
  Widget _buildTextField(String label, IconData icon,
      TextEditingController controller, bool isPassword) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextField(
        controller: controller,
        obscureText: isPassword ? _obscurePassword : false,
        decoration: InputDecoration(
          labelText: label,
          labelStyle: GoogleFonts.poppins(color: Colors.grey.shade600),
          prefixIcon: Icon(icon, color: const Color(0xFF1976D2)),
          suffixIcon: isPassword
              ? IconButton(
                  onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                  icon: Icon(
                    _obscurePassword ? Icons.visibility_off : Icons.visibility,
                    color: Colors.grey.shade600,
                  ),
                )
              : null,
          filled: true,
          fillColor: Colors.grey.shade100,
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFF1976D2), width: 1.5),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }
@override
Widget build(BuildContext context) {
  final size = MediaQuery.of(context).size;
  final isSmallScreen = size.width < 900;

  return Scaffold(
    extendBodyBehindAppBar: true,
    appBar: _buildAppBar(),
    body: Container(
      width: double.infinity,
      height: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF1976D2),
            Color(0xFF42A5F5),
            Color(0xFF64B5F6),
              Colors.white
          ],
          stops: [0.0, 0.4, 0.7, 1.0],
        ),
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          controller: _scrollController,
          padding: EdgeInsets.symmetric(
              horizontal: isSmallScreen ? 16 : 48, vertical: 45),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: isSmallScreen
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildCompaniesList(),
                      const SizedBox(height: 20),
                      _buildParagraphCard(),
                      const SizedBox(height: 20),
                      _buildRightForm(),
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 2,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildCompaniesList(),
                            const SizedBox(height: 20),
                            _buildParagraphCard(),
                          ],
                        ),
                      ),
                      const SizedBox(width: 40),
                      Expanded(flex: 1, child: _buildRightForm()),
                    ],
                  ),
          ),
        ),
      ),
    ),
  );
}
}