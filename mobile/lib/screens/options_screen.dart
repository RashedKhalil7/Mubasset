import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../services/api_service.dart';


/// Standalone "Options" screen (right screen of the Mubasset mockup).
/// Run on its own with:  flutter run -t lib/options_screen.dart
/// Or drop `OptionsScreen` into your app and delete `main` / `OptionsApp` below.

class OptionsApp extends StatelessWidget {
  const OptionsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      // Opens a standalone preview without a real conversation.
      home: const OptionsScreen(
        conversationId: 0,
        isPinned: false,
      ),
    );
  }
}

// ── Palette ──────────────────────────────────────────────────────────────
const _dark = Color(0xFF1E2621);
const _green = Color(0xFF2E9E6B);
const _mint = Color(0xFFE7F4EC);
const _ink = Color(0xFF15201A);
const _muted = Color(0xFF8B938D);
const _line = Color(0xFFEDEFEE);
const _bg = Color(0xFFF5F7F6);

// Options for the currently active conversation.
class OptionsScreen extends StatefulWidget {
  const OptionsScreen({
    super.key,
    this.messages = const [],
    required this.conversationId,
    required this.isPinned,
  });

  final List<ChatExportMessage> messages;
  final int conversationId;
  final bool isPinned;

  @override
  State<OptionsScreen> createState() => _OptionsScreenState();
}

class _OptionsScreenState extends State<OptionsScreen> {
  // Tracks the current pin status of the conversation.
  late bool _pin;

  @override
  void initState() {
    super.initState();
    _pin = widget.isPinned;
  }

    // Updates the conversation's pin status through the backend.
  Future<void> _updatePinStatus(bool value) async {
    if (widget.conversationId == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No conversation selected.')),
      );
      return;
    }

    final previousValue = _pin;

    setState(() {
      _pin = value;
    });

    try {
      await ApiService.setConversationPinned(
        conversationId: widget.conversationId,
        isPinned: value,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(value ? 'Chat pinned successfully.' : 'Chat unpinned successfully.'),
        ),
      );

      Navigator.pop(context, value);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _pin = previousValue;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update pin status: $e')),
      );
    }
  }

  Future<void> _exportChat() async {
    final arabicFont = pw.Font.ttf(
      await rootBundle.load('assets/fonts/NotoNaskhArabic.ttf'),
    );
    final pdf = pw.Document(
      theme: pw.ThemeData.withFont(base: arabicFont, bold: arabicFont),
    );
    final messages = widget.messages;
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        build: (context) => [
          pw.Text(
            'Mubasset chat export',
            style: pw.TextStyle(
              fontSize: 20,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor.fromHex('#15201A'),
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Text('Exported ${DateTime.now().toLocal()}'),
          pw.Divider(),
          if (messages.isEmpty)
            pw.Text('No messages in this conversation.')
          else
            ...messages.map(
              (message) => pw.Container(
                margin: const pw.EdgeInsets.only(bottom: 14),
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  color: message.isUser
                      ? PdfColor.fromHex('#E7F4EC')
                      : PdfColor.fromHex('#F3F5F4'),
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      message.isUser ? 'You' : 'Mubasset',
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Directionality(
                      textDirection: pw.TextDirection.rtl,
                      child: pw.Text(message.text),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      message.time,
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );

    try {
      await Printing.sharePdf(
        bytes: await pdf.save(),
        filename: 'mubasset-chat.pdf',
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not export chat: $error')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Column(
          children: [
            _topBar(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                children: [
                  _profileCard(),
                  const SizedBox(height: 20),
                  _card([
                    _rowTile(
                      icon: Icons.search,
                      label: 'Search in conversation',
                      trailing: const _Chevron(),
                    ),
                    _inset(),
                    _rowTile(
                      icon: Icons.push_pin_outlined,
                      label: _pin ? 'Unpin chat' : 'Pin chat',
                      trailing: CupertinoSwitch(
                        value: _pin,
                        activeTrackColor: _green,
                        onChanged: _updatePinStatus,
                      ),
                    ),
                  ]),
                  const SizedBox(height: 20),
                  _card([
                    _rowTile(
                      icon: Icons.download_outlined,
                      label: 'Export chat',
                      trailing: const _Chevron(),
                      onTap: _exportChat,
                    ),
                    _inset(),
                    _rowTile(
                      icon: Icons.ios_share,
                      label: 'Share chat',
                      trailing: const _Chevron(),
                    ),
                  ]),
                  const SizedBox(height: 20),
                // _card([
                //   _rowTile(
                //     icon: Icons.info_outline,
                //     label: 'About Mubasset',
                //     trailing: const _Chevron(),
                //     onTap: () {
                //       Navigator.push(
                //         context,
                //         MaterialPageRoute(
                //           builder: (context) => const AboutMubassetPage(),
                //         ),
                //       );
                //     },
                //   ),
                // ]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Sections ─────────────────────────────────────────────────────────────
  Widget _topBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      child: Row(
        children: [
          IconButton(
            onPressed: () {
              Navigator.pop(context);
            },
            icon: const Icon(Icons.arrow_back_ios_new, size: 20, color: _ink),
          ),
          const Expanded(
            child: Text(
              'Options',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: _ink,
              ),
            ),
          ),
          const SizedBox(width: 44),
        ],
      ),
    );
  }

  Widget _profileCard() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        color: _dark,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.smart_toy_outlined,
              color: Colors.white,
              size: 26,
            ),
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Mubasset chatbot',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: _green,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Text(
                    'Online',
                    style: TextStyle(color: _green, fontSize: 13),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _card(List<Widget> children) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _line),
      ),
      child: Column(children: children),
    );
  }

  Widget _inset() => const Padding(
    padding: EdgeInsets.only(left: 70),
    child: Divider(height: 1, thickness: 1, color: _line),
  );

  Widget _rowTile({
    required IconData icon,
    required String label,
    required Widget trailing,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                color: _mint,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: _green, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: _ink,
                ),
              ),
            ),
            trailing,
          ],
        ),
      ),
    );
  }
}

class ChatExportMessage {
  const ChatExportMessage({
    required this.text,
    required this.isUser,
    required this.time,
  });

  final String text;
  final bool isUser;
  final String time;
}

class _Chevron extends StatelessWidget {
  const _Chevron();

  @override
  Widget build(BuildContext context) {
    return const Icon(Icons.chevron_right, color: _muted, size: 22);
  }
}