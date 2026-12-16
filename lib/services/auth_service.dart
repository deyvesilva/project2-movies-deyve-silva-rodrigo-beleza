import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Acesso ao Firebase Authentication (Email/Password e Google).
///
/// Os métodos lançam as exceções originais ([FirebaseAuthException] ou
/// [GoogleSignInException]); a conversão em mensagens legíveis é feita em
/// `utils/error_messages.dart`.
class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;

  // O google_sign_in 7 exige que initialize() seja chamado uma única vez
  // antes de qualquer outro método. O Future é guardado para isso.
  // No Android o client ID do servidor vem do google-services.json.
  static Future<void>? _googleInit;

  Future<void> _ensureGoogleInitialized() {
    return _googleInit ??= _googleSignIn.initialize();
  }

  /// Fornecedor de login principal de [user]: `google.com`, `password` ou
  /// `unknown`. Se a conta tiver os dois, conta o Google.
  static String providerIdOf(User user) {
    final ids = user.providerData.map((info) => info.providerId);
    if (ids.contains(GoogleAuthProvider.PROVIDER_ID)) {
      return GoogleAuthProvider.PROVIDER_ID;
    }
    if (ids.contains(EmailAuthProvider.PROVIDER_ID)) {
      return EmailAuthProvider.PROVIDER_ID;
    }
    return 'unknown';
  }

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  Future<void> signInWithEmail(String email, String password) async {
    await _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  /// Cria a conta (o utilizador fica logo com sessão iniciada) e envia o
  /// email de verificação. Devolve `false` se o email de verificação não
  /// puder ser enviado; a conta fica criada na mesma.
  Future<bool> register(String email, String password) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    try {
      await credential.user?.sendEmailVerification();
      return true;
    } catch (e) {
      print('AuthService Erro (sendEmailVerification): $e');
      return false;
    }
  }

  /// Atualiza os dados do utilizador atual (por exemplo, `emailVerified`
  /// depois de abrir o link de verificação).
  Future<void> reloadUser() async {
    await _auth.currentUser?.reload();
  }

  Future<void> sendPasswordResetEmail(String email) async {
    await _auth.sendPasswordResetEmail(email: email);
  }

  Future<void> signInWithGoogle() async {
    await _ensureGoogleInitialized();
    // Lança GoogleSignInException (por exemplo, code == canceled se o
    // utilizador fechar a janela de escolha de conta).
    final account = await _googleSignIn.authenticate();
    final idToken = account.authentication.idToken;
    final credential = GoogleAuthProvider.credential(idToken: idToken);
    await _auth.signInWithCredential(credential);
  }

  Future<void> signOut() async {
    final usedGoogle =
        _auth.currentUser?.providerData.any(
          (info) => info.providerId == GoogleAuthProvider.PROVIDER_ID,
        ) ??
        false;
    if (usedGoogle) {
      // Sem isto, o próximo "Entrar com Google" reutilizava a mesma conta
      // sem mostrar a escolha de conta.
      try {
        await _ensureGoogleInitialized();
        await _googleSignIn.signOut();
      } catch (e) {
        print('AuthService Erro (Google signOut): $e');
      }
    }
    await _auth.signOut();
  }
}
