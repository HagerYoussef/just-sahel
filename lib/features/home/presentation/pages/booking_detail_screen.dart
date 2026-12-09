import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/theme/app_fonts.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../auth/data/auth_repository.dart';
import '../../data/bookings_repository.dart';
import '../../../../core/network/api_failure.dart';

class BookingDetailScreen extends StatefulWidget {
  const BookingDetailScreen({super.key, required this.booking});
  final Map<String, dynamic> booking;

  @override
  State<BookingDetailScreen> createState() => _BookingDetailScreenState();
}

class _BookingDetailScreenState extends State<BookingDetailScreen> with WidgetsBindingObserver {
  final _repository = BookingsRepository();
  bool _loading = false;
  bool _paymentOpened = false;
  late Map<String, dynamic> _booking;

  @override
  void initState() {
    super.initState();
    _booking = widget.booking;
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _paymentOpened) {
      _paymentOpened = false;
      _refresh();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _repository.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final id = _booking['_id'] ?? _booking['id'];
    if (id is! String || id.isEmpty) return;
    try {
      final booking = await _repository.getById(id);
      if (mounted) setState(() => _booking = booking);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(describeError(error, fallback: AppLocalizations.of(context).app('bookingDetail.refreshFailed')))),
        );
      }
    }
  }

  Future<void> _pay() async {
    if (_loading) return;
    final id = _booking['_id'] ?? _booking['id'];
    if (id is! String || id.isEmpty) return;
    setState(() => _loading = true);
    try {
      final uri = await _repository.paymentSession(id);
      if (!mounted) return;
      _paymentOpened = true;
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!mounted) return;
      if (!opened) {
        _paymentOpened = false;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).app('bookingDetail.payOpenFailed'))));
      }
    } on ApiException catch (error) {
      _paymentOpened = false;
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (error) {
      _paymentOpened = false;
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(describeError(error, fallback: AppLocalizations.of(context).app('bookingDetail.payOpenFailed')))),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final booking = _booking;
    final rawProperty = booking['propertyId'];
    final property = rawProperty is Map ? rawProperty : const {};
    final title = property['title'];
    final name = title is Map && title['en'] is String ? title['en'] as String : 'Property';
    final status = booking['status'] is String ? booking['status'] as String : 'UNKNOWN';
    String date(Object? value) => value is String && value.length >= 10 ? value.substring(0, 10) : '—';

    return Scaffold(
      backgroundColor: const Color(0xFFFDFBF7),
      appBar: AppBar(title: Text(AppLocalizations.of(context).app('bookingDetail.title')), backgroundColor: const Color(0xFFFDFBF7)),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(name, style: AppFonts.cormorantGaramond(
              color: const Color(0xFF2C1113), fontSize: 30, fontWeight: FontWeight.bold,
            )),
            const SizedBox(height: 16),
            Text(AppLocalizations.of(context).app('bookingDetail.status', params: {'value': status})),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(onPressed: _refresh, child: Text(AppLocalizations.of(context).app('bookingDetail.refresh'))),
            ),
            const SizedBox(height: 8),
            Text(AppLocalizations.of(context).app('bookingDetail.dates', params: {'value': "${date(booking['checkIn'])} — ${date(booking['checkOut'])}"})),
            const SizedBox(height: 8),
            Text(AppLocalizations.of(context).app('bookingDetail.guests', params: {'value': "${booking['guests'] ?? '—'}"})),
            if (booking['totalPrice'] is num) ...[
              const SizedBox(height: 8),
              Text(AppLocalizations.of(context).app('bookingDetail.total', params: {'value': "EGP ${booking['totalPrice']}"})),
            ],
            const SizedBox(height: 24),
            if (status == 'APPROVED')
              ElevatedButton(
                onPressed: _loading ? null : _pay,
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF711E20), foregroundColor: Colors.white),
                child: Text(_loading ? AppLocalizations.of(context).app('bookingDetail.opening') : AppLocalizations.of(context).app('bookingDetail.pay')),
              ),
          ],
        ),
      ),
    );
  }
}
