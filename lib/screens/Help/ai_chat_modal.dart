import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/gemini_help_service.dart';
import 'HelpScreen.dart';

class AIChatModal extends StatefulWidget {
  final String? initialPrompt;

  const AIChatModal({super.key, this.initialPrompt});

  /// Helper to display this chat assistant as a bottom sheet modal
  static Future<void> show(BuildContext context, {String? initialPrompt}) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => AIChatModal(initialPrompt: initialPrompt),
    );
  }

  @override
  State<AIChatModal> createState() => _AIChatModalState();
}

class _AIChatModalState extends State<AIChatModal> {
  late final GeminiHelpService _helpService;
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  final List<_ChatMessage> _messages = [];
  bool _isLoading = false;

  static const Color _primaryRed = Color(0xFFDD2026);
  static const Color _bgGrey = Color(0xFFF7F8FA);

  static const List<String> _quickTopics = [
    'How to start Customer visit?',
    'How to end Customer visit?',
    'How to start IHB visit?',
    'How to end IHB visit?',
    'How to start Influencer visit?',
    'How to end Influencer visit?',
    'How to start Prospective visit?',
    'How to end Prospective visit?',
    'How to start duty?',
    'How to end duty?',
    'How to order?',
    'How to create meeting?',
    'How to apply leave?',
    'How to sync offline locations?',
  ];

  @override
  void initState() {
    super.initState();
    _helpService = GeminiHelpService();

    // Default welcome message
    _messages.add(
      const _ChatMessage(
        role: MessageRole.assistant,
        text:
            'Hello! 👋 I am your Frontier AI Assistant. Ask me anything about how to use this app, such as starting/ending duty, placing orders, or scheduling meetings!',
      ),
    );

    // If an initial question was passed from Dashboard chips
    if (widget.initialPrompt != null &&
        widget.initialPrompt!.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _handleSend(widget.initialPrompt!);
      });
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _handleSend(String query) async {
    final text = query.trim();
    if (text.isEmpty || _isLoading) return;

    _textController.clear();

    setState(() {
      _messages.add(_ChatMessage(role: MessageRole.user, text: text));
      _isLoading = true;
    });
    _scrollToBottom();

    final reply = await _helpService.askQuestion(text);

    if (mounted) {
      setState(() {
        _messages.add(_ChatMessage(role: MessageRole.assistant, text: reply));
        _isLoading = false;
      });
      _scrollToBottom();
    }
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 150), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _resetChat() {
    _helpService.resetChat();
    setState(() {
      _messages.clear();
      _messages.add(
        const _ChatMessage(
          role: MessageRole.assistant,
          text:
              'Chat cleared! How can I assist you now with the Frontier app?',
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final screenHeight = MediaQuery.of(context).size.height;

    return Container(
      height: screenHeight * 0.88,
      margin: EdgeInsets.only(bottom: bottomInset),
      decoration: const BoxDecoration(
        color: _bgGrey,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // ── Header ──────────────────────────────────────────────
          _buildHeader(context),

          // ── Quick Action Suggestion Chips ────────────────────────
          _buildQuickChips(),

          // ── Chat Messages List ──────────────────────────────────
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                return _buildMessageItem(_messages[index]);
              },
            ),
          ),

          // ── Typing/Thinking Indicator ────────────────────────────
          if (_isLoading) _buildThinkingIndicator(),

          // ── Input Field Bar ──────────────────────────────────────
          _buildInputBar(),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: _primaryRed,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Container(
            margin: const EdgeInsets.only(top: 8, bottom: 4),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.35),
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 10, 12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.support_agent_rounded,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Frontier AI Help Assistant',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          letterSpacing: 0.3,
                        ),
                      ),
                      Text(
                        'Ask how to order, duty, meetings & visits',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                // Video Tutorials shortcut
                IconButton(
                  icon: const Icon(Icons.video_library_outlined,
                      color: Colors.white, size: 20),
                  tooltip: 'Video Guides',
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (context) => const HelpScreen()),
                    );
                  },
                ),
                // Clear / Reset chat
                IconButton(
                  icon: const Icon(Icons.refresh_rounded,
                      color: Colors.white, size: 22),
                  tooltip: 'Reset Conversation',
                  onPressed: _resetChat,
                ),
                // Close modal
                IconButton(
                  icon: const Icon(Icons.close_rounded,
                      color: Colors.white, size: 24),
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickChips() {
    return Container(
      height: 46,
      color: Colors.white,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        scrollDirection: Axis.horizontal,
        itemCount: _quickTopics.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final topic = _quickTopics[index];
          return ActionChip(
            elevation: 0,
            pressElevation: 1,
            backgroundColor: const Color(0xFFF0F2F5),
            side: BorderSide(color: Colors.grey.shade300, width: 0.7),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            label: Text(
              topic,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: Colors.black87,
              ),
            ),
            onPressed: () => _handleSend(topic),
          );
        },
      ),
    );
  }

  Widget _buildMessageItem(_ChatMessage msg) {
    final isUser = msg.role == MessageRole.user;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      child: Row(
        mainAxisAlignment:
            isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isUser) ...[
            Container(
              margin: const EdgeInsets.only(top: 2, right: 10),
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [_primaryRed, Color(0xFFFF4A4F)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: _primaryRed.withOpacity(0.25),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: const Icon(
                Icons.support_agent_rounded,
                color: Colors.white,
                size: 19,
              ),
            ),
          ],
          Flexible(
            child: Container(
              padding: isUser
                  ? const EdgeInsets.symmetric(horizontal: 16, vertical: 12)
                  : const EdgeInsets.fromLTRB(16, 12, 16, 14),
              decoration: BoxDecoration(
                gradient: isUser
                    ? const LinearGradient(
                        colors: [_primaryRed, Color(0xFFFF383E)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      )
                    : null,
                color: isUser ? null : Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(isUser ? 18 : 4),
                  topRight: Radius.circular(isUser ? 4 : 18),
                  bottomLeft: const Radius.circular(18),
                  bottomRight: const Radius.circular(18),
                ),
                border: isUser
                    ? null
                    : Border.all(color: const Color(0xFFE8ECF4), width: 1),
                boxShadow: [
                  BoxShadow(
                    color: isUser
                        ? _primaryRed.withOpacity(0.25)
                        : Colors.black.withOpacity(0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: isUser
                  ? SelectableText(
                      msg.text,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        height: 1.4,
                        fontWeight: FontWeight.w500,
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header bar inside AI bubble: Badge + Copy button
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 7, vertical: 2.5),
                              decoration: BoxDecoration(
                                color: _primaryRed.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: const [
                                  Icon(
                                    Icons.auto_awesome_rounded,
                                    size: 12,
                                    color: _primaryRed,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'Frontier AI',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: _primaryRed,
                                      letterSpacing: 0.3,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            InkWell(
                              borderRadius: BorderRadius.circular(6),
                              onTap: () {
                                Clipboard.setData(
                                    ClipboardData(text: msg.text));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: const Row(
                                      children: [
                                        Icon(Icons.check_circle_rounded,
                                            color: Colors.white, size: 18),
                                        SizedBox(width: 8),
                                        Text('Guidance copied to clipboard'),
                                      ],
                                    ),
                                    backgroundColor: const Color(0xFF1A1A2E),
                                    behavior: SnackBarBehavior.floating,
                                    duration: const Duration(seconds: 2),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                );
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(4.0),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.copy_rounded,
                                      size: 13,
                                      color: Colors.grey.shade500,
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      'Copy',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.grey.shade500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Divider(height: 1, color: Colors.grey.shade100),
                        const SizedBox(height: 10),
                        // Rich Formatted AI message content
                        _buildFormattedAIMessage(msg.text, context),
                      ],
                    ),
            ),
          ),
          if (isUser) ...[
            Container(
              margin: const EdgeInsets.only(top: 2, left: 10),
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: const Color(0xFF2C3E50),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.12),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: const Icon(
                Icons.person_rounded,
                color: Colors.white,
                size: 18,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Parses raw markdown text from AI and renders it with clean styling,
  /// removing raw '**' syntax and creating headings, numbered steps, bullets, and callouts.
  Widget _buildFormattedAIMessage(String text, BuildContext context) {
    final lines = text.split('\n');
    final List<Widget> widgets = [];

    for (int i = 0; i < lines.length; i++) {
      final rawLine = lines[i];
      final trimmed = rawLine.trim();

      if (trimmed.isEmpty) {
        if (widgets.isNotEmpty && i < lines.length - 1) {
          widgets.add(const SizedBox(height: 6));
        }
        continue;
      }

      // 1. Heading block: e.g. '#', '##', '###'
      if (trimmed.startsWith('#')) {
        final headerText =
            trimmed.replaceAll(RegExp(r'^#+\s*'), '').replaceAll('**', '');
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 3.5,
                  height: 16,
                  decoration: BoxDecoration(
                    color: _primaryRed,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    headerText,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF1A1A2E),
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        continue;
      }

      // 2. Standalone Title in **...**: e.g. **1. HOW TO ORDER:** or **Customer Visit:**
      final standaloneBoldMatch =
          RegExp(r'^\*\*(.*?)\*\*:?$').firstMatch(trimmed);
      if (standaloneBoldMatch != null &&
          trimmed.length < 75 &&
          !trimmed.contains('\n')) {
        final titleText = standaloneBoldMatch.group(1)!;
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 3.5,
                  height: 15,
                  decoration: BoxDecoration(
                    color: _primaryRed,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    titleText,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1A1A2E),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        continue;
      }

      // 3. Callout / Note / Warning: starts with *Note:*, Note:, CRITICAL, IMPORTANT:, Bonus:
      final isNote = trimmed.startsWith(RegExp(
          r'^(\*?Note:?|CRITICAL|IMPORTANT:|Bonus:|\>|Warning:)',
          caseSensitive: false));
      if (isNote) {
        String noteContent = trimmed;
        if (noteContent.startsWith('>')) {
          noteContent = noteContent.substring(1).trim();
        }
        widgets.add(
          Container(
            margin: const EdgeInsets.symmetric(vertical: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8F0),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFFFD8A8), width: 1),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 1.5, right: 8),
                  child: Icon(
                    Icons.lightbulb_outline_rounded,
                    size: 16,
                    color: Color(0xFFE67700),
                  ),
                ),
                Expanded(
                  child: SelectableText.rich(
                    TextSpan(
                      children: _parseInlineSpans(
                        noteContent,
                        defaultColor: const Color(0xFF7D4E00),
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        continue;
      }

      // 4. Numbered step block: e.g. "1. ", "Step 1:", "1) "
      final stepMatch =
          RegExp(r'^\s*(\d+)[\.\)]\s*(.*)$').firstMatch(trimmed);
      final stepWordMatch = RegExp(r'^\s*(Step\s*\d+:?)\s*(.*)$',
              caseSensitive: false)
          .firstMatch(trimmed);

      if (stepMatch != null || stepWordMatch != null) {
        final stepNum = stepMatch != null
            ? stepMatch.group(1)!
            : stepWordMatch!.group(1)!;
        final stepBody = stepMatch != null
            ? stepMatch.group(2)!
            : stepWordMatch!.group(2)!;

        widgets.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3.5),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 2, right: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF0F0),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                        color: const Color(0xFFDD2026).withOpacity(0.2),
                        width: 0.8),
                  ),
                  child: Text(
                    stepNum,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: _primaryRed,
                    ),
                  ),
                ),
                Expanded(
                  child: SelectableText.rich(
                    TextSpan(
                      children: _parseInlineSpans(stepBody, fontSize: 13.5),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        continue;
      }

      // 5. Bullet item block: e.g. "* ", "- ", "• "
      final bulletMatch =
          RegExp(r'^\s*[\*\-•]\s*(.*)$').firstMatch(trimmed);
      if (bulletMatch != null) {
        final bulletBody = bulletMatch.group(1)!;
        widgets.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 7, left: 4, right: 10),
                  width: 5.5,
                  height: 5.5,
                  decoration: const BoxDecoration(
                    color: _primaryRed,
                    shape: BoxShape.circle,
                  ),
                ),
                Expanded(
                  child: SelectableText.rich(
                    TextSpan(
                      children: _parseInlineSpans(bulletBody, fontSize: 13.5),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        continue;
      }

      // 6. Regular paragraph
      widgets.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2.5),
          child: SelectableText.rich(
            TextSpan(
              children: _parseInlineSpans(trimmed, fontSize: 13.5),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgets,
    );
  }

  /// Parses inline markdown syntax:
  /// - **bold** -> TextSpan with FontWeight.w700 and dark color
  /// - *italic* -> TextSpan with FontStyle.italic
  /// - `code`   -> WidgetSpan with clean rounded tag
  /// - plain    -> Normal TextSpan
  /// Eliminates stray asterisks completely from the displayed output.
  List<InlineSpan> _parseInlineSpans(
    String text, {
    Color? defaultColor,
    double fontSize = 13.5,
  }) {
    final List<InlineSpan> spans = [];
    final RegExp exp = RegExp(r'\*\*(.*?)\*\*|\*(.*?)\*|`(.*?)`');
    int lastMatchEnd = 0;

    for (final Match match in exp.allMatches(text)) {
      // Add text before match
      if (match.start > lastMatchEnd) {
        final beforeText = text
            .substring(lastMatchEnd, match.start)
            .replaceAll('**', '');
        if (beforeText.isNotEmpty) {
          spans.add(TextSpan(
            text: beforeText,
            style: TextStyle(
              color: defaultColor ?? const Color(0xFF2C3E50),
              fontSize: fontSize,
              height: 1.45,
              fontWeight: FontWeight.w400,
            ),
          ));
        }
      }

      if (match.group(1) != null) {
        // **bold**
        spans.add(TextSpan(
          text: match.group(1),
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: defaultColor ?? const Color(0xFF1A1A2E),
            fontSize: fontSize,
            height: 1.45,
          ),
        ));
      } else if (match.group(2) != null) {
        // *italic*
        spans.add(TextSpan(
          text: match.group(2),
          style: TextStyle(
            fontStyle: FontStyle.italic,
            color: defaultColor ?? const Color(0xFF4A5568),
            fontSize: fontSize,
            height: 1.45,
            fontWeight: FontWeight.w400,
          ),
        ));
      } else if (match.group(3) != null) {
        // `code`
        spans.add(WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F3F5),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: Colors.grey.shade300, width: 0.5),
            ),
            child: Text(
              match.group(3)!,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 12,
                color: Color(0xFFC7254E),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ));
      }

      lastMatchEnd = match.end;
    }

    // Trailing text
    if (lastMatchEnd < text.length) {
      final trailingText =
          text.substring(lastMatchEnd).replaceAll('**', '');
      if (trailingText.isNotEmpty) {
        spans.add(TextSpan(
          text: trailingText,
          style: TextStyle(
            color: defaultColor ?? const Color(0xFF2C3E50),
            fontSize: fontSize,
            height: 1.45,
            fontWeight: FontWeight.w400,
          ),
        ));
      }
    }

    return spans;
  }

  Widget _buildThinkingIndicator() {
    return Container(
      margin: const EdgeInsets.only(left: 16, right: 40, bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            margin: const EdgeInsets.only(right: 10),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [_primaryRed, Color(0xFFFF4A4F)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: _primaryRed.withOpacity(0.25),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: const Icon(
              Icons.support_agent_rounded,
              color: Colors.white,
              size: 19,
            ),
          ),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(4),
                  topRight: Radius.circular(16),
                  bottomLeft: Radius.circular(16),
                  bottomRight: Radius.circular(16),
                ),
                border: Border.all(color: const Color(0xFFE8ECF4)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(_primaryRed),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Frontier AI is preparing guidance...',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: Colors.grey.shade600,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: Colors.grey.shade200, width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF4F5F7),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.grey.shade300, width: 0.8),
                ),
                child: TextField(
                  controller: _textController,
                  minLines: 1,
                  maxLines: 4,
                  textInputAction: TextInputAction.send,
                  onSubmitted: _handleSend,
                  style:
                      const TextStyle(fontSize: 13.5, color: Colors.black87),
                  decoration: const InputDecoration(
                    hintText: 'Ask how to order, duty, meetings...',
                    hintStyle: TextStyle(fontSize: 12.5, color: Colors.grey),
                    border: InputBorder.none,
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [_primaryRed, Color(0xFFFF4A4F)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: _primaryRed.withOpacity(0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _isLoading
                      ? null
                      : () => _handleSend(_textController.text),
                  child: const Center(
                    child: Icon(
                      Icons.send_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum MessageRole { user, assistant }

class _ChatMessage {
  final MessageRole role;
  final String text;

  const _ChatMessage({required this.role, required this.text});
}

