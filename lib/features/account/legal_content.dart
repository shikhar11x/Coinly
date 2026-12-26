// ============================================================
// Edit these before you publish the app.
// ============================================================
const kAppName = 'Coinly';
const kContactEmail = 'shikhar11x@gmail.com'; 
const kLegalCity = 'Gurgaon, Haryana'; 
const kLegalUpdated = 'December 2026';

class LegalSection {
  const LegalSection(this.heading, this.paragraphs);
  final String heading;
  final List<String> paragraphs; // lines starting with "• " are bullets
}

const termsSections = <LegalSection>[
  LegalSection('1. Agreement', [
    'By creating an account or using $kAppName ("the app"), you agree to '
        'these Terms. If you do not agree, please do not use the app.',
  ]),
  LegalSection('2. Who can use the app', [
    'You must be at least 18 years old and able to enter into a binding '
        'contract. You are responsible for the accuracy of the information '
        'you give us.',
  ]),
  LegalSection('3. What the app does', [
    '$kAppName helps you record and review your own income, spending, '
        'budgets, bills and savings goals. It can also read receipts, '
        'understand voice notes and answer questions about your data using '
        'artificial intelligence (AI).',
    '$kAppName does not hold or move money, and it is not a bank, payment '
        'app or lender.',
  ]),
  LegalSection('4. Not financial advice', [
    'Everything in the app, including charts, budgets, savings suggestions '
        'and AI answers, is for information only. It is not financial, tax, '
        'investment or legal advice. Please make your own decisions or speak '
        'to a qualified professional.',
  ]),
  LegalSection('5. AI features can make mistakes', [
    'AI may misread a receipt, mishear a voice note or give an incorrect '
        'answer. Receipt and voice results are shown as a draft, and you '
        'should check them before saving. You are responsible for the '
        'transactions you save.',
    'To keep the service available to everyone, AI features have a daily '
        'limit per user.',
  ]),
  LegalSection('6. Your account', [
    '• Keep your password private. You are responsible for activity under '
        'your account.',
    '• Tell us at $kContactEmail if you think someone else has accessed it.',
    '• You can change your details or delete your account at any time from '
        'Profile → Account & privacy.',
  ]),
  LegalSection('7. Acceptable use', [
    'Please do not:',
    '• use the app for anything unlawful or to record transactions you '
        'know to be fraudulent;',
    '• try to break, overload, reverse-engineer or gain unauthorised access '
        'to the app or its servers;',
    '• use bots or scripts to misuse the AI features or bypass their limits;',
    '• upload content you do not have the right to use.',
  ]),
  LegalSection('8. Your data', [
    'You own the data you enter. You give us permission to store and process '
        'it only to run the app for you, as described in our Privacy Policy.',
  ]),
  LegalSection('9. Availability and changes', [
    'We work to keep the app running, but we do not promise it will always '
        'be available or error-free. We may add, change or remove features, '
        'and may suspend accounts that break these Terms.',
    'Please keep your own backup. You can export your data as CSV or PDF '
        'from Profile → Export data.',
  ]),
  LegalSection('10. Ending your use', [
    'You can stop using the app and delete your account at any time. '
        'Deleting your account permanently removes your data, and this '
        'cannot be undone.',
  ]),
  LegalSection('11. Disclaimer and liability', [
    'The app is provided "as is" and "as available". To the fullest extent '
        'the law allows, $kAppName and its developer are not liable for '
        'indirect or consequential loss, lost profits, or loss of data, or '
        'for decisions you make based on the app. Nothing in these Terms '
        'limits any right you have under law that cannot be limited.',
  ]),
  LegalSection('12. Governing law', [
    'These Terms are governed by the laws of India. Courts at '
        '$kLegalCity will have jurisdiction, subject to any consumer '
        'protection rights you have.',
  ]),
  LegalSection('13. Changes to these Terms', [
    'We may update these Terms. If we make an important change we will tell '
        'you in the app. Using the app after a change means you accept the '
        'updated Terms.',
  ]),
  LegalSection('14. Contact', [
    'Questions about these Terms? Write to $kContactEmail.',
  ]),
];

const privacySections = <LegalSection>[
  LegalSection('1. Overview', [
    'This policy explains what information $kAppName collects, why, who '
        'handles it and what choices you have. We do not sell your personal '
        'data and we do not show ads.',
  ]),
  LegalSection('2. Information we collect', [
    '• Account details: your email address, your name, and your password '
        '(stored by our sign-in provider as a secure hash, never in plain '
        'text).',
    '• Money data you enter: accounts and balances, transactions, notes, '
        'categories, budgets, recurring bills and savings goals.',
    '• Receipt photos, only when you choose to scan one.',
    '• Voice input, only when you choose to speak a transaction. Your '
        'phone\'s speech service turns it into text.',
    '• Questions you ask the AI assistant.',
    '• A simple count of AI requests per day, to apply the daily limit.',
  ]),
  LegalSection('3. How we use it', [
    '• To run the app: show your balances, charts, budgets, bills and goals.',
    '• To power the AI features you choose to use.',
    '• To keep the service secure and prevent misuse.',
    '• To respond when you contact us.',
  ]),
  LegalSection('4. AI features and service providers', [
    'We rely on a few providers to run the app:',
    '• Supabase hosts our database and sign-in. Your data is stored there.',
    '• Google (Gemini API) processes AI requests. When you scan a receipt, '
        'use voice entry or ask the assistant, the photo, text or a summary '
        'of the relevant transactions is sent to Google so it can reply. '
        'Google\'s own terms and privacy policy apply to that processing.',
    '• Your phone\'s speech recognition service (for example Google or '
        'Apple) converts your voice to text on request.',
    'We do not keep your receipt photos in your account after they are read.',
    'Please do not photograph documents that contain information you would '
        'not want processed, such as ID numbers or card numbers.',
  ]),
  LegalSection('5. How we protect your data', [
    '• Data travels over encrypted connections.',
    '• Every row of your data is protected by database rules so that only '
        'your own account can read or change it.',
    '• AI keys and other secrets stay on our servers and never in the app.',
    'No system is perfectly secure, so we cannot guarantee absolute '
        'security.',
  ]),
  LegalSection('6. Sharing', [
    'We share information only with the providers above, to run the app, '
        'and when the law requires it. When you export a file or share it '
        'from the app, that file is yours to handle.',
  ]),
  LegalSection('7. How long we keep it', [
    'We keep your data while your account exists. When you delete your '
        'account from Profile → Account & privacy, your account and the '
        'data linked to it are permanently deleted. Provider backups may '
        'take a short time to clear.',
  ]),
  LegalSection('8. Your choices and rights', [
    'You can:',
    '• see and correct your name, email and password in the app;',
    '• export your transactions as CSV or PDF;',
    '• delete your account and data at any time;',
    '• ask us questions or raise a complaint at $kContactEmail. We will '
        'reply within a reasonable time.',
    'If you live in India, you also have the rights given by the Digital '
        'Personal Data Protection Act, 2023, including access, correction '
        'and erasure.',
  ]),
  LegalSection('9. Children', [
    '$kAppName is meant for people aged 18 and over. We do not knowingly '
        'collect data from children. If you think a child has given us '
        'data, contact us and we will delete it.',
  ]),
  LegalSection('10. Changes to this policy', [
    'We may update this policy and will show the new date above. If the '
        'change is important we will tell you in the app.',
  ]),
  LegalSection('11. Contact', [
    'For privacy questions or requests, write to $kContactEmail.',
  ]),
];