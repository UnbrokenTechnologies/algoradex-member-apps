import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:algoradex_member_mobile/app/theme.dart';
import 'package:algoradex_member_mobile/core/utils/date_utils.dart';
import 'package:algoradex_member_mobile/core/widgets/async_state_view.dart';
import 'package:algoradex_member_mobile/core/widgets/status_badge.dart';
import 'package:algoradex_member_mobile/data/models/member_extras.dart';
import 'package:algoradex_member_mobile/features/auth/providers/auth_providers.dart';
import 'package:algoradex_member_mobile/features/member/providers/member_providers.dart';

class SupportScreen extends ConsumerStatefulWidget {
  const SupportScreen({super.key});

  @override
  ConsumerState<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends ConsumerState<SupportScreen> {
  final _subjectCtrl = TextEditingController();
  final _messageCtrl = TextEditingController();
  final _replyCtrl = TextEditingController();

  String? _openTicketId;
  String? _pendingTicketIdForInitialMessage;
  bool _creating = false;
  bool _sendingReply = false;
  String? _error;

  @override
  void dispose() {
    _subjectCtrl.dispose();
    _messageCtrl.dispose();
    _replyCtrl.dispose();
    super.dispose();
  }

  Future<void> _createTicket() async {
    if (_creating) return;
    final uid = ref.read(currentUserIdProvider);
    if (uid == null) return;
    final subject = _subjectCtrl.text.trim();
    final body = _messageCtrl.text.trim();
    if (subject.isEmpty || body.isEmpty) {
      setState(() => _error = 'Enter both a subject and an initial message.');
      return;
    }

    setState(() {
      _creating = true;
      _error = null;
    });

    final repo = ref.read(memberRepositoryProvider);
    try {
      await ref
          .read(authControllerProvider.notifier)
          .ensureUnblockedBeforeAction();

      String ticketId;
      if (_pendingTicketIdForInitialMessage != null) {
        // Recover using the existing created ticket ID without creating a duplicate ticket.
        ticketId = _pendingTicketIdForInitialMessage!;
      } else {
        final created = await repo.createSupportTicket(
          userId: uid,
          subject: subject,
        );
        ticketId = created.id;
        _pendingTicketIdForInitialMessage = ticketId;
        ref.invalidate(supportTicketsProvider);
      }

      await repo.sendSupportMessage(
        ticketId: ticketId,
        userId: uid,
        body: body,
      );

      _pendingTicketIdForInitialMessage = null;
      _subjectCtrl.clear();
      _messageCtrl.clear();
      setState(() => _openTicketId = ticketId);
      ref.invalidate(supportTicketsProvider);
      ref.invalidate(ticketMessagesProvider(ticketId));
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Support ticket submitted')));
    } catch (e) {
      setState(() {
        _error = _pendingTicketIdForInitialMessage != null
            ? 'Ticket created, but sending the first message failed. Tap Retry to send the message to your existing ticket.'
            : e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<void> _sendReply(String ticketId) async {
    if (_sendingReply) return;
    final uid = ref.read(currentUserIdProvider);
    final body = _replyCtrl.text.trim();
    if (uid == null || body.isEmpty) return;

    setState(() => _sendingReply = true);
    try {
      await ref
          .read(memberRepositoryProvider)
          .sendSupportMessage(ticketId: ticketId, userId: uid, body: body);
      _replyCtrl.clear();
      ref.invalidate(ticketMessagesProvider(ticketId));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _sendingReply = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ticketsAsync = ref.watch(supportTicketsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Support')),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(supportTicketsProvider);
            if (_openTicketId != null) {
              ref.invalidate(ticketMessagesProvider(_openTicketId!));
            }
          },
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.page),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Open a New Ticket',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _subjectCtrl,
                        enabled:
                            !_creating &&
                            _pendingTicketIdForInitialMessage == null,
                        decoration: const InputDecoration(labelText: 'Subject'),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _messageCtrl,
                        enabled: !_creating,
                        maxLines: 4,
                        decoration: const InputDecoration(
                          labelText: 'Message',
                          alignLabelWithHint: true,
                        ),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          _error!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      FilledButton(
                        onPressed: _creating ? null : _createTicket,
                        child: _creating
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                _pendingTicketIdForInitialMessage != null
                                    ? 'Retry Sending First Message'
                                    : 'Submit Ticket',
                              ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              Text('My Tickets', style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              ticketsAsync.when(
                loading: () => const Card(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: AsyncStateView(
                      kind: ViewStateKind.loading,
                      title: 'Loading tickets…',
                    ),
                  ),
                ),
                error: (_, _) => Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: AsyncStateView(
                      kind: ViewStateKind.error,
                      title: 'Tickets unavailable',
                      onRetry: () => ref.invalidate(supportTicketsProvider),
                    ),
                  ),
                ),
                data: (tickets) {
                  if (tickets.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: AsyncStateView(
                          kind: ViewStateKind.empty,
                          title: 'No support tickets yet',
                          message: 'Create a ticket above to contact support.',
                        ),
                      ),
                    );
                  }
                  return Column(
                    children: tickets.map((t) {
                      final isOpen = _openTicketId == t.id;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Card(
                          child: Column(
                            children: [
                              ListTile(
                                title: Text(t.subject),
                                subtitle: Text(
                                  AppDateUtils.formatLocalDateTime(t.createdAt),
                                ),
                                trailing: StatusBadge.fromStatus(t.status),
                                onTap: () => setState(() {
                                  _openTicketId = isOpen ? null : t.id;
                                }),
                              ),
                              if (isOpen)
                                _TicketThread(
                                  ticket: t,
                                  replyCtrl: _replyCtrl,
                                  sending: _sendingReply,
                                  onSend: () => _sendReply(t.id),
                                ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TicketThread extends ConsumerWidget {
  const _TicketThread({
    required this.ticket,
    required this.replyCtrl,
    required this.sending,
    required this.onSend,
  });

  final SupportTicket ticket;
  final TextEditingController replyCtrl;
  final bool sending;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final messagesAsync = ref.watch(ticketMessagesProvider(ticket.id));

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        border: Border(top: BorderSide(color: theme.colorScheme.outline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          messagesAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            ),
            error: (_, _) => AsyncStateView(
              kind: ViewStateKind.error,
              title: 'Unable to load messages',
              onRetry: () => ref.invalidate(ticketMessagesProvider(ticket.id)),
            ),
            data: (msgs) {
              if (msgs.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'No messages yet.',
                    style: theme.textTheme.bodySmall,
                  ),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: msgs.map((m) {
                  return Container(
                    margin: const EdgeInsets.only(top: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: m.isAdmin
                          ? theme.colorScheme.primary.withValues(alpha: 0.1)
                          : theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: theme.colorScheme.outline),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${m.isAdmin ? 'Support' : 'You'} · ${AppDateUtils.formatLocalDateTime(m.createdAt)}',
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 4),
                        Text(m.body, style: theme.textTheme.bodyMedium),
                      ],
                    ),
                  );
                }).toList(),
              );
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: replyCtrl,
                  enabled: !sending,
                  decoration: const InputDecoration(hintText: 'Write a reply…'),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: sending ? null : onSend,
                child: const Text('Send'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
