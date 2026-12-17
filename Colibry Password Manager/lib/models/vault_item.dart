enum VaultItemType { login, card, identity, secureNote }

extension VaultItemTypeLabel on VaultItemType {
  String get label {
    switch (this) {
      case VaultItemType.login:
        return 'Login';
      case VaultItemType.card:
        return 'Card';
      case VaultItemType.identity:
        return 'Identity';
      case VaultItemType.secureNote:
        return 'Secure note';
    }
  }

  String get collectionLabel {
    switch (this) {
      case VaultItemType.login:
        return 'Logins';
      case VaultItemType.card:
        return 'Cards';
      case VaultItemType.identity:
        return 'Identities';
      case VaultItemType.secureNote:
        return 'Notes';
    }
  }
}

class VaultItem {
  final String id;
  final VaultItemType type;
  final String title;
  final String username;
  final String password;
  final String website;
  final String notes;
  final String folder;
  final String cardNumber;
  final String cardholder;
  final String expiry;
  final String securityCode;
  final bool favorite;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? lastUsedAt;

  const VaultItem({
    required this.id,
    required this.type,
    required this.title,
    this.username = '',
    this.password = '',
    this.website = '',
    this.notes = '',
    this.folder = 'Personal',
    this.cardNumber = '',
    this.cardholder = '',
    this.expiry = '',
    this.securityCode = '',
    this.favorite = false,
    required this.createdAt,
    required this.updatedAt,
    this.lastUsedAt,
  });

  bool get isLogin => type == VaultItemType.login;
  bool get isCard => type == VaultItemType.card;
  bool get isSecret => password.isNotEmpty || securityCode.isNotEmpty;

  static final _uppercase = RegExp(r'[A-Z]');
  static final _digit = RegExp(r'[0-9]');
  static final _symbol = RegExp(r'[^A-Za-z0-9]');

  bool get hasWeakPassword {
    if (!isLogin) return false;
    return password.length < 14 ||
        !_uppercase.hasMatch(password) ||
        !_digit.hasMatch(password) ||
        !_symbol.hasMatch(password);
  }

  bool get isOldPassword {
    if (!isLogin) return false;
    return DateTime.now().difference(updatedAt).inDays > 180;
  }

  VaultItem copyWith({
    VaultItemType? type,
    String? title,
    String? username,
    String? password,
    String? website,
    String? notes,
    String? folder,
    String? cardNumber,
    String? cardholder,
    String? expiry,
    String? securityCode,
    bool? favorite,
    DateTime? updatedAt,
    DateTime? lastUsedAt,
  }) {
    return VaultItem(
      id: id,
      type: type ?? this.type,
      title: title ?? this.title,
      username: username ?? this.username,
      password: password ?? this.password,
      website: website ?? this.website,
      notes: notes ?? this.notes,
      folder: folder ?? this.folder,
      cardNumber: cardNumber ?? this.cardNumber,
      cardholder: cardholder ?? this.cardholder,
      expiry: expiry ?? this.expiry,
      securityCode: securityCode ?? this.securityCode,
      favorite: favorite ?? this.favorite,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      lastUsedAt: lastUsedAt ?? this.lastUsedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type.name,
      'title': title,
      'username': username,
      'password': password,
      'website': website,
      'notes': notes,
      'folder': folder,
      'cardNumber': cardNumber,
      'cardholder': cardholder,
      'expiry': expiry,
      'securityCode': securityCode,
      'favorite': favorite,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'lastUsedAt': lastUsedAt?.toIso8601String(),
    };
  }

  factory VaultItem.fromJson(Map<String, dynamic> json) {
    return VaultItem(
      id:
          json['id'] as String? ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      type: VaultItemType.values.firstWhere(
        (value) => value.name == json['type'],
        orElse: () => VaultItemType.login,
      ),
      title: json['title'] as String? ?? 'Untitled item',
      username: json['username'] as String? ?? '',
      password: json['password'] as String? ?? '',
      website: json['website'] as String? ?? '',
      notes: json['notes'] as String? ?? '',
      folder: json['folder'] as String? ?? 'Personal',
      cardNumber: json['cardNumber'] as String? ?? '',
      cardholder: json['cardholder'] as String? ?? '',
      expiry: json['expiry'] as String? ?? '',
      securityCode: json['securityCode'] as String? ?? '',
      favorite: json['favorite'] as bool? ?? false,
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      updatedAt:
          DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now(),
      lastUsedAt: DateTime.tryParse(json['lastUsedAt'] as String? ?? ''),
    );
  }

  static List<VaultItem> demoItems() {
    final now = DateTime.now();
    return [
      VaultItem(
        id: 'demo-orion',
        type: VaultItemType.login,
        title: 'Orion Cloud',
        username: 'alex@zenith.dev',
        password: 'Orion!7-Nebula#42',
        website: 'https://orion.example.com',
        folder: 'Work',
        favorite: true,
        createdAt: now.subtract(const Duration(days: 48)),
        updatedAt: now.subtract(const Duration(days: 4)),
        lastUsedAt: now.subtract(const Duration(hours: 2)),
      ),
      VaultItem(
        id: 'demo-atlas',
        type: VaultItemType.login,
        title: 'Atlas Workspace',
        username: 'alex@zenith.dev',
        password: 'workspace-2024',
        website: 'https://atlas.example.com',
        folder: 'Work',
        createdAt: now.subtract(const Duration(days: 120)),
        updatedAt: now.subtract(const Duration(days: 210)),
        lastUsedAt: now.subtract(const Duration(days: 2)),
      ),
      VaultItem(
        id: 'demo-bank',
        type: VaultItemType.login,
        title: 'Northstar Bank',
        username: 'alex.morgan',
        password: 'N0rthstar!Vault',
        website: 'https://northstar.example.com',
        folder: 'Finance',
        favorite: true,
        createdAt: now.subtract(const Duration(days: 40)),
        updatedAt: now.subtract(const Duration(days: 31)),
        lastUsedAt: now.subtract(const Duration(days: 1)),
      ),
      VaultItem(
        id: 'demo-card',
        type: VaultItemType.card,
        title: 'Everyday',
        cardNumber: '4242 4242 4242 4242',
        cardholder: 'Alex Morgan',
        expiry: '09 / 28',
        securityCode: '472',
        folder: 'Finance',
        favorite: true,
        createdAt: now.subtract(const Duration(days: 18)),
        updatedAt: now.subtract(const Duration(days: 18)),
      ),
      VaultItem(
        id: 'demo-note',
        type: VaultItemType.secureNote,
        title: 'Recovery codes',
        notes: 'Keep these offline too. Never share recovery codes in chat.',
        folder: 'Personal',
        createdAt: now.subtract(const Duration(days: 14)),
        updatedAt: now.subtract(const Duration(days: 14)),
      ),
    ];
  }
}
