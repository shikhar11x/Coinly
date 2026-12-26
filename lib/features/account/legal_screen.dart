import 'package:material_ui/material_ui.dart';

// import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import 'legal_content.dart';

class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key, required this.title, required this.sections});

  final String title;
  final List<LegalSection> sections;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: SelectionArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 48),
              children: [
                Text(title, style: context.tt.headlineSmall),
                const SizedBox(height: 4),
                Text(
                  'Last updated: $kLegalUpdated',
                  style: TextStyle(fontSize: 12.5, color: context.muted),
                ),
                const SizedBox(height: 8),
                for (final s in sections) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 22, bottom: 8),
                    child: Text(
                      s.heading,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  for (final p in s.paragraphs)
                    Padding(
                      padding: EdgeInsets.only(
                        bottom: 8,
                        left: p.startsWith('• ') ? 8 : 0,
                      ),
                      child: Text(
                        p,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.5,
                          color: context.cs.onSurface.withValues(alpha: 0.85),
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}