import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/money.dart';
import '../core/theme.dart';
import '../data/khata_store.dart';
import '../models/models.dart';
import '../services/smart_parser.dart';
import 'glass_surface.dart';

/// On-device WhatsApp-style plain-English & Hinglish quick entry sheet.
/// Works 100% offline with zero API keys required!
class SmartEntrySheet extends StatefulWidget {
  const SmartEntrySheet({
    super.key,
    required this.store,
    required this.onExpenseAdded,
  });

  final KhataStore store;
  final void Function(Expense expense, Rect? originRect) onExpenseAdded;

  @override
  State<SmartEntrySheet> createState() => _SmartEntrySheetState();
}

class _SmartEntrySheetState extends State<SmartEntrySheet> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final _chipKey = GlobalKey();
  String? _lastBadgeText;
  Animation<double>? _routeAnimation;
  bool _sheetSettled = false;

  static const _quickExamples = [
    'spent 250 on auto',
    'chai pe 40 kharcha',
    'mom paid 1.2k for groceries, family',
    'paid 3600 for Goa hotel, split with Rahul and Sneha',
    'how much on food this month?',
    'change that to 300',
    'undo',
  ];

  final List<SmartChatMessage> _messages = [
    const SmartChatMessage(
      text:
          'Type naturally in English or Hinglish — I\'ll parse amounts, categories, family space, and trip splits right on your phone.',
      isUser: false,
      badge: 'Offline Smart Entry',
    ),
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final anim = ModalRoute.of(context)?.animation;
    if (anim != _routeAnimation) {
      _routeAnimation?.removeStatusListener(_onRouteAnimationStatus);
      _routeAnimation = anim;
      if (anim == null || anim.status == AnimationStatus.completed) {
        _sheetSettled = true;
      } else {
        _sheetSettled = false;
        anim.addStatusListener(_onRouteAnimationStatus);
      }
    }
  }

  void _onRouteAnimationStatus(AnimationStatus status) {
    final settled = status == AnimationStatus.completed;
    if (settled != _sheetSettled && mounted) {
      setState(() => _sheetSettled = settled);
    }
  }

  @override
  void dispose() {
    _routeAnimation?.removeStatusListener(_onRouteAnimationStatus);
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _send(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return;
    HapticFeedback.lightImpact();
    _controller.clear();

    setState(() {
      _messages.add(SmartChatMessage(text: text, isUser: true));
    });

    final result = SmartParser.handle(text, widget.store);
    final added = result.addedExpense;

    setState(() {
      _lastBadgeText = added != null ? '+${formatINR(added.amountPaise)}' : null;
      _messages.add(
        SmartChatMessage(
          text: result.reply,
          isUser: false,
          badge: added != null
              ? '+${formatINR(added.amountPaise)}'
              : result.needsClarification
                  ? 'Need info'
                  : null,
        ),
      );
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
        );
      }
    });

    if (added != null) {
      HapticFeedback.mediumImpact();
      Future<void>.delayed(const Duration(milliseconds: 340), () {
        if (!mounted) return;
        final box = _chipKey.currentContext?.findRenderObject() as RenderBox?;
        final rect = box != null && box.hasSize
            ? box.localToGlobal(Offset.zero) & box.size
            : null;
        Navigator.of(context).pop();
        widget.onExpenseAdded(added, rect);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final kc = context.khata;
    final media = MediaQuery.of(context);
    final bottomInset = media.viewInsets.bottom;
    final availableHeight = (media.size.height - bottomInset - 48).clamp(220.0, 560.0);
    final sheetHeight = (media.size.height * 0.62).clamp(220.0, availableHeight);

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: GlassSurface(
        strong: true,
        blurSigma: 12,
        useBlur: _sheetSettled,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(34)),
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
        child: SizedBox(
          height: sheetHeight,
          child: Column(
            children: [
              Container(
                width: 40,
                height: 5,
                decoration: BoxDecoration(
                  color: kc.inkSubtle.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: kc.waSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.chat_bubble_outline_rounded,
                        color: kc.wa, size: 19),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Smart Entry',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: kc.ink,
                          ),
                        ),
                        Text(
                          'Works offline · English & Hinglish',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: kc.inkMuted),
                        ),
                      ],
                    ),
                  ),
                  if (_lastBadgeText != null)
                    Container(
                      key: _chipKey,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: kc.primarySoft,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        _lastBadgeText!,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: kc.primary,
                        ),
                      ),
                    ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close_rounded, color: kc.inkMuted),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Chat messages
              Expanded(
                child: ListView.builder(
                  controller: _scrollController,
                  itemCount: _messages.length,
                  itemBuilder: (context, i) {
                    final msg = _messages[i];
                    return Align(
                      alignment: msg.isUser
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        constraints: const BoxConstraints(maxWidth: 290),
                        decoration: BoxDecoration(
                          color: msg.isUser ? kc.primary : kc.surface,
                          borderRadius: BorderRadius.circular(20),
                          border: msg.isUser
                              ? null
                              : Border.all(color: kc.surfaceBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (msg.badge != null && !msg.isUser) ...[
                              Text(
                                msg.badge!,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: kc.wa,
                                ),
                              ),
                              const SizedBox(height: 2),
                            ],
                            Text(
                              msg.text,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: msg.isUser ? kc.primaryFg : kc.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 8),

              // Tappable example prompts
              SizedBox(
                height: 34,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _quickExamples.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 6),
                  itemBuilder: (context, i) {
                    final ex = _quickExamples[i];
                    return ActionChip(
                      label: Text(
                        ex,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: kc.ink,
                        ),
                      ),
                      backgroundColor: kc.surfaceTonal,
                      side: BorderSide.none,
                      shape: const StadiumBorder(),
                      onPressed: () => _send(ex),
                    );
                  },
                ),
              ),

              const SizedBox(height: 10),

              // Input bar
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      textInputAction: TextInputAction.send,
                      onSubmitted: _send,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: kc.ink,
                      ),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: kc.surface,
                        hintText: 'e.g. chai pe 40 kharcha',
                        hintStyle: TextStyle(color: kc.inkSubtle),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(999),
                          borderSide: BorderSide(color: kc.surfaceBorder),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(999),
                          borderSide: BorderSide(color: kc.surfaceBorder),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(999),
                          borderSide: BorderSide(color: kc.primary, width: 1.5),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: kc.primary,
                      foregroundColor: kc.primaryFg,
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: () => _send(_controller.text),
                    icon: const Icon(Icons.send_rounded, size: 20),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
