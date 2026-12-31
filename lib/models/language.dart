class Language {
  const Language(this.code, this.name, this.native);

  final String code;
  final String name;
  final String native;

  String get label => name == native ? name : '$name · $native';
}

const languages = <Language>[
  Language('en', 'English', 'English'),
  Language('si', 'Sinhala', 'සිංහල'),
  Language('ta', 'Tamil', 'தமிழ்'),
  Language('hi', 'Hindi', 'हिन्दी'),
  Language('ml', 'Malayalam', 'മലയാളം'),
  Language('te', 'Telugu', 'తెలుగు'),
  Language('bn', 'Bengali', 'বাংলা'),
  Language('ur', 'Urdu', 'اردو'),
  Language('ar', 'Arabic', 'العربية'),
  Language('zh-CN', 'Chinese', '中文'),
  Language('ja', 'Japanese', '日本語'),
  Language('ko', 'Korean', '한국어'),
  Language('th', 'Thai', 'ไทย'),
  Language('id', 'Indonesian', 'Bahasa Indonesia'),
  Language('ms', 'Malay', 'Bahasa Melayu'),
  Language('fr', 'French', 'Français'),
  Language('de', 'German', 'Deutsch'),
  Language('es', 'Spanish', 'Español'),
  Language('it', 'Italian', 'Italiano'),
  Language('pt', 'Portuguese', 'Português'),
  Language('nl', 'Dutch', 'Nederlands'),
  Language('ru', 'Russian', 'Русский'),
  Language('tr', 'Turkish', 'Türkçe'),
];

Language languageOf(String code) =>
    languages.firstWhere((l) => l.code == code, orElse: () => languages.first);
