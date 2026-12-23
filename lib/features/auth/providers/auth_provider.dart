import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/crypto/signal_protocol_engine.dart';
import '../../../core/crypto/proof_of_work_solver.dart';
import '../../../core/security/secure_keystore.dart';
import '../../../core/security/sqlcipher_service.dart';
import '../../../core/models/account_model.dart';
import '../../../core/network/api_client.dart';

class AuthState {
  final bool isAuthenticated;
  final bool isLoading;
  final bool isInitialized;
  final AccountProfile? currentAccount;
  final List<AccountProfile> savedAccounts;
  final PoWProgress? powProgress;
  final String? errorMessage;

  String? get userId => currentAccount?.userId;
  String? get publicIdentityKey => currentAccount?.publicIdentityKey;

  AuthState({
    this.isAuthenticated = false,
    this.isLoading = false,
    this.isInitialized = false,
    this.currentAccount,
    this.savedAccounts = const [],
    this.powProgress,
    this.errorMessage,
  });

  AuthState copyWith({
    bool? isAuthenticated,
    bool? isLoading,
    bool? isInitialized,
    AccountProfile? currentAccount,
    List<AccountProfile>? savedAccounts,
    PoWProgress? powProgress,
    String? errorMessage,
  }) {
    return AuthState(
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      isLoading: isLoading ?? this.isLoading,
      isInitialized: isInitialized ?? this.isInitialized,
      currentAccount: currentAccount ?? this.currentAccount,
      savedAccounts: savedAccounts ?? this.savedAccounts,
      powProgress: powProgress ?? this.powProgress,
      errorMessage: errorMessage,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  final ApiClient _apiClient;

  AuthNotifier(this._apiClient) : super(AuthState()) {
    checkExistingAuth();
  }

  Future<void> checkExistingAuth() async {
    final savedAccounts = await SecureKeystore.getSavedAccounts();
    final activeAccount = await SecureKeystore.getActiveAccount();

    if (activeAccount != null) {
      state = state.copyWith(
        isAuthenticated: true,
        isInitialized: true,
        currentAccount: activeAccount,
        savedAccounts: savedAccounts,
      );
      refreshProfileFromServer();
    } else {
      state = state.copyWith(
        isAuthenticated: false,
        isInitialized: true,
        currentAccount: null,
        savedAccounts: savedAccounts,
      );
    }
  }

  Future<bool> signIn({required String username, required String passcode}) async {
    final cleanUsername = username.trim().replaceFirst(RegExp(r'^@'), '');
    final cleanPasscode = passcode.trim();

    if (cleanUsername.isEmpty || cleanPasscode.isEmpty) {
      state = state.copyWith(errorMessage: 'Please enter both username and passcode.');
      return false;
    }

    var account = await SecureKeystore.getAccountByUsername(cleanUsername);

    // If account not saved locally or local passcode doesn't match, attempt server login
    if (account == null || !account.verifyPasscode(cleanPasscode)) {
      try {
        state = state.copyWith(isLoading: true, errorMessage: null);

        final loginRes = await _apiClient.loginWithPassword(
          username: cleanUsername,
          password: cleanPasscode,
        );

        final userId = loginRes['user_id'] as String;
        final usernameRes = (loginRes['username'] ?? cleanUsername) as String;
        final nicknameRes = (loginRes['nickname'] ?? cleanUsername) as String;
        final publicIdentityKey = loginRes['public_identity_key'] as String;
        final encryptedVault = loginRes['encrypted_private_key'] as String?;
        final avatarUrl = loginRes['avatar_url'] as String?;
        final email = loginRes['email'] as String?;
        final phoneNumber = loginRes['phone_number'] as String?;

        String privateKey = account?.privateKey ?? '';
        if (encryptedVault != null && encryptedVault.isNotEmpty) {
          privateKey = SignalProtocolEngine.decryptPrivateKeyVault(
            vaultPayload: encryptedVault,
            passcode: cleanPasscode,
          );
        }

        account = AccountProfile(
          userId: userId,
          username: usernameRes,
          nickname: nicknameRes,
          publicIdentityKey: publicIdentityKey,
          privateKey: privateKey,
          passcodeHash: AccountProfile.hashPasscode(cleanPasscode),
          createdAt: DateTime.now(),
          lastActiveAt: DateTime.now(),
          avatarUrl: avatarUrl,
          email: email,
          phoneNumber: phoneNumber,
        );

        await SecureKeystore.saveAccount(account);
      } catch (e) {
        final errorMsg = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
        final savedAccounts = await SecureKeystore.getSavedAccounts();
        state = state.copyWith(
          isLoading: false,
          savedAccounts: savedAccounts,
          errorMessage: errorMsg,
        );
        return false;
      }
    }

    await SecureKeystore.setActiveAccount(account);
    SqlCipherService.resetWebSession();
    final updatedList = await SecureKeystore.getSavedAccounts();

    state = state.copyWith(
      isAuthenticated: true,
      isLoading: false,
      currentAccount: account.copyWith(lastActiveAt: DateTime.now()),
      savedAccounts: updatedList,
      errorMessage: null,
    );
    return true;
  }

  Future<bool> loginToAccount(AccountProfile account, {String? pin}) async {
    if (pin != null && !account.verifyPasscode(pin)) {
      state = state.copyWith(errorMessage: 'Incorrect passcode entered.');
      return false;
    }

    await SecureKeystore.setActiveAccount(account);
    SqlCipherService.resetWebSession();
    final updatedList = await SecureKeystore.getSavedAccounts();

    state = state.copyWith(
      isAuthenticated: true,
      currentAccount: account.copyWith(lastActiveAt: DateTime.now()),
      savedAccounts: updatedList,
      errorMessage: null,
    );
    return true;
  }

  Future<bool> signUp({
    required String username,
    required String passcode,
    String? nickname,
  }) async {
    final cleanUsername = username.trim().replaceFirst(RegExp(r'^@'), '');
    final cleanPasscode = passcode.trim();
    final displayName = (nickname != null && nickname.trim().isNotEmpty) ? nickname.trim() : cleanUsername;

    if (cleanUsername.isEmpty || cleanPasscode.isEmpty) {
      state = state.copyWith(errorMessage: 'Please enter both username and passcode.');
      return false;
    }

    final existing = await SecureKeystore.getAccountByUsername(cleanUsername);
    if (existing != null) {
      state = state.copyWith(errorMessage: 'Account "$cleanUsername" already exists on this device. Please sign in.');
      return false;
    }

    try {
      state = state.copyWith(isLoading: true, errorMessage: null);

      // 1. Generate cryptographic identity keypair locally
      final identityKeyPair = await SignalProtocolEngine.generateIdentityKeyPair();
      final identityPubB64 = identityKeyPair.publicKeyB64;

      // 2. Fetch PoW challenge from server
      final challenge = await _apiClient.fetchChallenge();
      final salt = challenge['salt'] as String;
      final timestamp = challenge['timestamp'] as int;
      final difficulty = challenge['difficulty'] as String;
      final challengeSignature = challenge['signature'] as String;

      // 3. Solve challenge client-side with progress updates
      String? solvedNonce;
      await for (final progress in ProofOfWorkSolver.solveChallengeStream(
        salt: salt,
        timestamp: timestamp,
        identityKey: identityPubB64,
        difficulty: difficulty,
      )) {
        state = state.copyWith(powProgress: progress);
        if (progress.solvedNonce != null) {
          solvedNonce = progress.solvedNonce;
          break;
        }
      }

      if (solvedNonce == null) {
        throw Exception('PoW solving was interrupted or failed.');
      }

      // 4. Encrypt private key locally using zero-knowledge vault
      final encryptedVault = SignalProtocolEngine.encryptPrivateKeyVault(
        privateKeyB64: identityKeyPair.privateKeyB64,
        passcode: cleanPasscode,
      );

      // 5. Submit registration to backend database
      final regResult = await _apiClient.registerWithPoW(
        salt: salt,
        timestamp: timestamp,
        nonce: solvedNonce,
        publicIdentityKey: identityPubB64,
        challengeSignature: challengeSignature,
        username: cleanUsername,
        nickname: displayName,
        password: cleanPasscode,
        encryptedPrivateKey: encryptedVault,
      );

      final userId = regResult['user_id'] as String;

      // 6. Create persistent AccountProfile with username and passcodeHash
      final newAccount = AccountProfile(
        userId: userId,
        username: cleanUsername,
        nickname: displayName,
        publicIdentityKey: identityPubB64,
        privateKey: identityKeyPair.privateKeyB64,
        passcodeHash: AccountProfile.hashPasscode(cleanPasscode),
        createdAt: DateTime.now(),
        lastActiveAt: DateTime.now(),
      );

      // 7. Store account and set active
      await SecureKeystore.saveAccount(newAccount);
      await SecureKeystore.setActiveAccount(newAccount);
      SqlCipherService.resetWebSession();
      final preBundleAccounts = await SecureKeystore.getSavedAccounts();
      state = state.copyWith(savedAccounts: preBundleAccounts);

      // 8. Generate and upload initial PreKey bundle
      final signedPreKey = await SignalProtocolEngine.generateDhKeyPair();
      final signedPreKeySig = await SignalProtocolEngine.signData(identityKeyPair, signedPreKey.publicKeyB64);

      final oneTimePreKeys = <Map<String, dynamic>>[];
      for (int i = 0; i < 20; i++) {
        final otp = await SignalProtocolEngine.generateDhKeyPair();
        oneTimePreKeys.add({'key_id': i + 1, 'public_key': otp.publicKeyB64});
      }

      await _apiClient.uploadPreKeys(
        signedPreKey: {
          'key_id': 1,
          'public_key': signedPreKey.publicKeyB64,
          'signature': signedPreKeySig,
        },
        oneTimePreKeys: oneTimePreKeys,
      );

      final updatedAccounts = await SecureKeystore.getSavedAccounts();
      state = state.copyWith(
        isAuthenticated: true,
        isLoading: false,
        currentAccount: newAccount,
        savedAccounts: updatedAccounts,
      );
      return true;
    } catch (e) {
      final fallbackAccounts = await SecureKeystore.getSavedAccounts();
      final errorMsg = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      state = state.copyWith(
        isLoading: false,
        savedAccounts: fallbackAccounts,
        errorMessage: errorMsg,
      );
      return false;
    }
  }

  /// Backward-compatible registration method
  Future<bool> registerZeroKnowledgeAccount({
    required String nickname,
    String? pin,
  }) async {
    return await signUp(
      username: nickname,
      passcode: pin ?? '1234',
      nickname: nickname,
    );
  }

  Future<void> reloadSavedAccounts() async {
    final accounts = await SecureKeystore.getSavedAccounts();
    state = state.copyWith(savedAccounts: accounts);
  }

  Future<bool> updateProfile({
    String? nickname,
    String? avatarUrl,
    String? email,
    String? phoneNumber,
  }) async {
    final current = state.currentAccount;
    if (current == null) return false;

    try {
      state = state.copyWith(isLoading: true, errorMessage: null);
      final res = await _apiClient.updateProfile(
        nickname: nickname,
        avatarUrl: avatarUrl,
        email: email,
        phoneNumber: phoneNumber,
      );

      final updated = current.copyWith(
        nickname: res['nickname'] as String? ?? nickname ?? current.nickname,
        avatarUrl: res.containsKey('avatar_url') ? (res['avatar_url'] as String?) : avatarUrl,
        email: res.containsKey('email') ? (res['email'] as String?) : email,
        phoneNumber: res.containsKey('phone_number') ? (res['phone_number'] as String?) : phoneNumber,
      );

      await SecureKeystore.setActiveAccount(updated);
      final updatedList = await SecureKeystore.getSavedAccounts();

      state = state.copyWith(
        isLoading: false,
        currentAccount: updated,
        savedAccounts: updatedList,
      );
      return true;
    } catch (e) {
      final errorMsg = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      state = state.copyWith(
        isLoading: false,
        errorMessage: errorMsg,
      );
      return false;
    }
  }

  Future<void> refreshProfileFromServer() async {
    if (state.currentAccount == null) return;
    try {
      final res = await _apiClient.fetchProfile();
      final updated = state.currentAccount!.copyWith(
        nickname: res['nickname'] as String?,
        avatarUrl: res['avatar_url'] as String?,
        email: res['email'] as String?,
        phoneNumber: res['phone_number'] as String?,
      );
      await SecureKeystore.saveAccount(updated);
      state = state.copyWith(currentAccount: updated);
    } catch (_) {}
  }

  void clearError() {
    state = state.copyWith(errorMessage: null);
  }

  Future<void> logout() async {
    try {
      await _apiClient.logoutSession().timeout(const Duration(seconds: 3));
    } catch (_) {}
    await SecureKeystore.logout();
    SqlCipherService.resetWebSession();
    final accounts = await SecureKeystore.getSavedAccounts();
    state = state.copyWith(
      isAuthenticated: false,
      currentAccount: null,
      savedAccounts: accounts,
      errorMessage: null,
    );
  }

  Future<void> deleteAccount(String userId) async {
    try {
      await _apiClient.logoutSession().timeout(const Duration(seconds: 3));
    } catch (_) {}
    await SecureKeystore.deleteAccount(userId);
    SqlCipherService.resetWebSession();
    final accounts = await SecureKeystore.getSavedAccounts();
    state = state.copyWith(
      isAuthenticated: false,
      currentAccount: null,
      savedAccounts: accounts,
      errorMessage: null,
    );
  }
}

final apiClientProvider = Provider<ApiClient>((ref) => ApiClient());

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  final client = ref.watch(apiClientProvider);
  return AuthNotifier(client);
});

