import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/utils/ui.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/photo_picker.dart';
import '../../data/data_store.dart';
import '../../data/models.dart';
import '../auth/auth_providers.dart';

/// Saran balasan cepat supaya obrolan terasa ringan.
const _quickReplies = [
  'Halo, kapan bisa ketemu?',
  'Ketemu di mana enaknya?',
  'Oke, siap!',
  'Makasih ya!',
];

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.claimId});

  final String claimId;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _send({Uint8List? image, String? quick}) {
    final text = quick ?? _controller.text;
    if (text.trim().isEmpty && image == null) return;
    final uid = ref.read(currentUserIdProvider);
    try {
      ref.read(dataStoreProvider.notifier).sendMessage(
            claimId: widget.claimId,
            senderId: uid,
            senderName: ref.read(currentUserNameProvider),
            text: text,
            image: image,
          );
      if (quick == null) _controller.clear();
    } on StoreException catch (e) {
      showToast(context, e.message);
    }
  }

  Future<void> _attach() async {
    final bytes = await pickImageBytes(context);
    if (bytes != null) _send(image: bytes);
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(dataStoreProvider);
    final uid = ref.watch(currentUserIdProvider);
    final claim = store.claimById(widget.claimId);

    if (claim == null || (claim.claimantId != uid && claim.reportOwnerId != uid)) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(
          child: EmptyState(
            icon: Icons.lock_outline_rounded,
            title: 'Chat tidak tersedia',
            message: 'Kamu bukan peserta percakapan ini.',
          ),
        ),
      );
    }

    final otherName =
        claim.claimantId == uid ? claim.reportOwnerName : claim.claimantName;
    final all = store.messagesFor(claim.id);
    final messages = all.reversed.toList();
    final typing = store.isTyping(claim.id);
    final showQuick = claim.chatActive && all.length <= 4 && !typing;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            _Avatar(name: otherName),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    otherName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    typing ? 'sedang mengetik...' : claim.reportTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: typing ? AppColors.amalfiTile : AppColors.inkSoft,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          const HomeAction(),
          IconButton(
            tooltip: 'Detail klaim',
            icon: const Icon(Icons.info_outline_rounded),
            onPressed: () => context.push('/claims/${claim.id}'),
          ),
        ],
      ),
      body: Column(
        children: [
          if (!claim.chatActive)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.glassFill,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.glassBorder),
              ),
              child: Text(
                'Chat diarsipkan (${claim.status.label.toLowerCase()}). Kamu masih bisa membaca riwayatnya.',
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ),
          Expanded(
            child: messages.isEmpty && !typing
                ? const Center(
                    child: EmptyState(
                      icon: Icons.chat_bubble_outline_rounded,
                      title: 'Belum ada pesan',
                      message: 'Sapa dulu untuk mengatur serah terima.',
                    ),
                  )
                : ListView.builder(
                    reverse: true,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    itemCount: messages.length + (typing ? 1 : 0),
                    itemBuilder: (context, i) {
                      if (typing && i == 0) return const _TypingBubble();
                      final m = messages[typing ? i - 1 : i];
                      return _Bubble(
                        key: ValueKey(m.id),
                        message: m,
                        mine: m.senderId == uid,
                      );
                    },
                  ),
          ),
          if (showQuick)
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                itemCount: _quickReplies.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, i) => ActionChip(
                  label: Text(_quickReplies[i]),
                  backgroundColor: AppColors.glassFill,
                  side: const BorderSide(color: AppColors.glassBorder),
                  shape: const StadiumBorder(),
                  labelStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.amalfiTile,
                  ),
                  onPressed: () => _send(quick: _quickReplies[i]),
                ),
              ),
            ),
          if (claim.chatActive)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                child: GlassContainer(
                  radius: 28,
                  blur: 20,
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Kirim foto',
                        icon: const Icon(Icons.image_rounded, color: AppColors.amalfiTile),
                        onPressed: _attach,
                      ),
                      Expanded(
                        child: TextField(
                          controller: _controller,
                          minLines: 1,
                          maxLines: 4,
                          textCapitalization: TextCapitalization.sentences,
                          onSubmitted: (_) => _send(),
                          decoration: const InputDecoration(
                            hintText: 'Tulis pesan...',
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding:
                                EdgeInsets.symmetric(horizontal: 4, vertical: 12),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(6),
                        child: _SendButton(onTap: _send),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SendButton extends StatelessWidget {
  const _SendButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Kirim',
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: AppColors.ctaGradient,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(color: Color(0x55FF9A2E), blurRadius: 12, offset: Offset(0, 4)),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: const SizedBox(
              width: 44,
              height: 44,
              child: Icon(Icons.send_rounded, color: AppColors.ink, size: 20),
            ),
          ),
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        gradient: AppColors.heroGradient,
        shape: BoxShape.circle,
      ),
      child: Text(
        initial,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w800,
          fontSize: 17,
        ),
      ),
    );
  }
}

/// Gelembung "sedang mengetik" dengan tiga titik yang bergelombang.
class _TypingBubble extends StatefulWidget {
  const _TypingBubble();

  @override
  State<_TypingBubble> createState() => _TypingBubbleState();
}

class _TypingBubbleState extends State<_TypingBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeSlideIn(
      offset: 8,
      duration: const Duration(milliseconds: 250),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: _theirsDecoration(),
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 3; i++)
                  Padding(
                    padding: EdgeInsets.only(right: i == 2 ? 0 : 5),
                    child: Transform.translate(
                      offset: Offset(0, -3 * _wave(i)),
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: AppColors.amalfiTile
                              .withAlpha((90 + 140 * _wave(i)).round()),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  double _wave(int i) =>
      (math.sin(_c.value * 2 * math.pi - i * 0.9) + 1) / 2;
}

BoxDecoration _theirsDecoration() => BoxDecoration(
      color: const Color(0xD9FFFFFF),
      borderRadius: const BorderRadius.only(
        topLeft: Radius.circular(20),
        topRight: Radius.circular(20),
        bottomLeft: Radius.circular(6),
        bottomRight: Radius.circular(20),
      ),
      border: Border.all(color: AppColors.glassBorder),
      boxShadow: const [
        BoxShadow(color: AppColors.glassShadow, blurRadius: 12, offset: Offset(0, 4)),
      ],
    );

class _Bubble extends StatelessWidget {
  const _Bubble({super.key, required this.message, required this.mine});

  final ChatMessage message;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    if (message.isSystem) {
      return FadeSlideIn(
        offset: 10,
        duration: const Duration(milliseconds: 300),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 320),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xB3F8E6A0),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.glassBorder),
              ),
              child: Text(
                message.text ?? '',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      );
    }

    final fg = mine ? Colors.white : AppColors.ink;
    final decoration = mine
        ? const BoxDecoration(
            gradient: AppColors.heroGradient,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
              bottomLeft: Radius.circular(20),
              bottomRight: Radius.circular(6),
            ),
            boxShadow: [
              BoxShadow(color: Color(0x445B6CF0), blurRadius: 14, offset: Offset(0, 6)),
            ],
          )
        : _theirsDecoration();

    return FadeSlideIn(
      offset: 10,
      duration: const Duration(milliseconds: 300),
      child: Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 300),
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 7),
          decoration: decoration,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (message.image != null)
                Padding(
                  padding: EdgeInsets.only(bottom: message.text != null ? 8 : 4),
                  child: GestureDetector(
                    onTap: () => showImagePreview(context, message.image!),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.memory(message.image!, width: 220, fit: BoxFit.cover),
                    ),
                  ),
                ),
              if (message.text != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(message.text!, style: TextStyle(color: fg, height: 1.4)),
                ),
              const SizedBox(height: 3),
              Text(
                formatTime(message.createdAt),
                style: TextStyle(
                  fontSize: 10.5,
                  color: mine ? Colors.white70 : AppColors.inkSoft,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
