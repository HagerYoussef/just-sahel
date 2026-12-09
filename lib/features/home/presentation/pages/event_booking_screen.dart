import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/theme/app_fonts.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../auth/data/auth_repository.dart';
import '../../data/events_repository.dart';
import '../../../../core/network/api_failure.dart';

class EventBookingScreen extends StatefulWidget {
  const EventBookingScreen({super.key, required this.event});
  final Map<String, dynamic> event;

  @override
  State<EventBookingScreen> createState() => _EventBookingScreenState();
}

class _EventBookingScreenState extends State<EventBookingScreen> with WidgetsBindingObserver {
  final _repository = EventsRepository();
  int _tickets = 1;
  bool _submitting = false;
  bool _created = false;
  Uri? _paymentUrl;
  String? _bookingId;
  String? _status;
  bool _paymentOpened = false;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _paymentOpened) {
      _paymentOpened = false;
      _refreshStatus();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _repository.dispose();
    super.dispose();
  }

  Future<void> _book() async {
    if (_submitting || _created) return;
    setState(() => _submitting = true);
    try {
      final result = await _repository.book(widget.event['id'] as String, _tickets);
      if (!mounted) return;
      final rawUrl = result['sessionUrl'];
      final uri = rawUrl is String ? Uri.tryParse(rawUrl) : null;
      setState(() {
        _created = true;
        _bookingId = result['bookingId'] is String ? result['bookingId'] as String : null;
        _paymentUrl = uri != null && uri.scheme == 'https' && uri.host.isNotEmpty ? uri : null;
      });
    } on ApiException catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(describeError(error, fallback: AppLocalizations.of(context).app('eb.confirmFailed')))),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _openPayment() async {
    final uri = _paymentUrl;
    if (uri == null) return;
    try {
      _paymentOpened = true;
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && mounted) {
        _paymentOpened = false;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).app('eb.payOpenFailed'))));
      }
    } catch (error) {
      _paymentOpened = false;
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(describeError(error, fallback: 'Could not open payment. Check your bookings.'))),
      );
    }
  }

  Future<void> _refreshStatus() async {
    final id = _bookingId;
    if (id == null || _refreshing) return;
    _refreshing = true;
    try {
      final bookings = await _repository.myBookings();
      final matching = bookings.where((booking) => (booking['_id'] ?? booking['id']) == id).toList();
      if (!mounted) return;
      if (matching.isEmpty || matching.first['status'] is! String) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Ticket status is not available yet. Check booking history.')));
        return;
      }
      setState(() => _status = matching.first['status'] as String);
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(describeError(error, fallback: AppLocalizations.of(context).app('eb.refreshFailed')))),
      );
    } finally {
      _refreshing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFDFBF7),
      appBar: AppBar(title: Text(AppLocalizations.of(context).app('eb.bookTickets')), backgroundColor: const Color(0xFFFDFBF7)),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.event['title'] as String? ?? '', style: AppFonts.cormorantGaramond(
              fontSize: 28, fontWeight: FontWeight.bold, color: const Color(0xFF2C1113),
            )),
            const SizedBox(height: 12),
            Text(widget.event['price'] as String? ?? '', style: AppFonts.manrope(color: const Color(0xFF711E20))),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(child: Text(AppLocalizations.of(context).app('eb.tickets'))),
                IconButton(onPressed: _submitting || _created || _tickets <= 1 ? null : () => setState(() => _tickets--), icon: const Icon(Icons.remove_circle_outline)),
                Text('$_tickets'),
                IconButton(onPressed: _submitting || _created || _tickets >= 20 ? null : () => setState(() => _tickets++), icon: const Icon(Icons.add_circle_outline)),
              ],
            ),
            SizedBox(height: 24),
            if (_created) ...[
              Text(AppLocalizations.of(context).app('eb.created')),
              if (_status != null) Text('Status: $_status'),
              if (_bookingId != null)
                TextButton(onPressed: _refreshStatus, child: Text(AppLocalizations.of(context).app('eb.refreshStatus'))),
              if (_paymentUrl != null && _status != 'PAID')
                ElevatedButton(onPressed: _openPayment, child: Text(AppLocalizations.of(context).app('eb.openPayment'))),
            ] else
              ElevatedButton(
                onPressed: _submitting ? null : _book,
                style: ElevatedButton.styleFrom(backgroundColor: Color(0xFF711E20), foregroundColor: Colors.white),
                child: Text(_submitting ? AppLocalizations.of(context).app('eb.submitting') : AppLocalizations.of(context).app('eb.requestTickets')),
              ),
          ],
        ),
      ),
    );
  }
}
