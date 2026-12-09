import 'package:flutter/material.dart';

import '../../../../core/theme/app_fonts.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../auth/data/auth_repository.dart';
import '../../data/bookings_repository.dart';
import '../../data/models/property_model.dart';
import '../../../../core/network/api_failure.dart';

class ReservationScreen extends StatefulWidget {
  const ReservationScreen({super.key, required this.property, this.repository});

  final Property property;
  final BookingsRepository? repository;

  @override
  State<ReservationScreen> createState() => _ReservationScreenState();
}

class _ReservationScreenState extends State<ReservationScreen> {
  late final BookingsRepository _repository;
  final _name = TextEditingController();
  final _phone = TextEditingController();
  DateTimeRange? _dates;
  int _guests = 1;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? BookingsRepository();
  }

  @override
  void dispose() {
    if (widget.repository == null) _repository.dispose();
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  String _date(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  Future<void> _chooseDates() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final selected = await showDateRangePicker(
      context: context,
      firstDate: today,
      lastDate: today.add(const Duration(days: 730)),
      initialDateRange: _dates,
    );
    if (selected != null && mounted) setState(() => _dates = selected);
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final id = widget.property.id;
    final dates = _dates;
    final name = _name.text.trim();
    final phone = _phone.text.trim();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (id == null || id.isEmpty || dates == null ||
        dates.start.isBefore(today) || !dates.end.isAfter(dates.start) || name.length < 2 ||
        name.length > 120 || phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).app('res.toastDetails'))),
      );
      return;
    }
    setState(() => _submitting = true);
    try {
      final blocked = await _repository.blockedDates(id);
      final overlaps = blocked.any((range) =>
          !range.start.isAfter(dates.end) && !range.end.isBefore(dates.start));
      if (!mounted) return;
      if (overlaps) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).app('res.toastUnavailable'))),
        );
        setState(() => _submitting = false);
        return;
      }
    } catch (error) {
      if (mounted) {
        setState(() => _submitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(describeError(error, fallback: AppLocalizations.of(context).app('res.toastCheckFailed')))),
        );
      }
      return;
    }
    try {
      await _repository.create(
        propertyId: id,
        guestName: name,
        guestPhone: phone,
        checkIn: _date(dates.start),
        checkOut: _date(dates.end),
        guests: _guests,
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } on ApiException catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(describeError(error, fallback: AppLocalizations.of(context).app('res.toastConfirmFailed')))),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxGuests = widget.property.maxGuests;
    return Scaffold(
      backgroundColor: const Color(0xFFFDFBF7),
      appBar: AppBar(
        backgroundColor: const Color(0xFFFDFBF7),
        title: Text(AppLocalizations.of(context).app('res.title'), style: AppFonts.cormorantGaramond(
          fontSize: 26, fontWeight: FontWeight.bold, color: const Color(0xFF711E20),
        )),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.property.title, style: AppFonts.cormorantGaramond(
              fontSize: 28, fontWeight: FontWeight.bold, color: const Color(0xFF2C1113),
            )),
            const SizedBox(height: 8),
            Text(widget.property.location, style: AppFonts.manrope(color: const Color(0xFF564241))),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: _submitting ? null : _chooseDates,
              icon: const Icon(Icons.calendar_month),
              label: Text(_dates == null ? AppLocalizations.of(context).app('res.selectDates') : '${_date(_dates!.start)} — ${_date(_dates!.end)}'),
            ),
            const SizedBox(height: 16),
            TextField(controller: _name, enabled: !_submitting, decoration: InputDecoration(labelText: AppLocalizations.of(context).app('res.guestName'))),
            const SizedBox(height: 16),
            TextField(controller: _phone, enabled: !_submitting, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: AppLocalizations.of(context).app('res.phone'))),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(child: Text(AppLocalizations.of(context).app('res.guests'))),
                IconButton(onPressed: _submitting || _guests <= 1 ? null : () => setState(() => _guests--), icon: const Icon(Icons.remove_circle_outline)),
                Text('$_guests'),
                IconButton(onPressed: _submitting || (maxGuests != null && maxGuests > 0 && _guests >= maxGuests) ? null : () => setState(() => _guests++), icon: const Icon(Icons.add_circle_outline)),
              ],
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _submitting ? null : _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF711E20),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              child: Text(_submitting ? AppLocalizations.of(context).app('res.submitting') : AppLocalizations.of(context).app('res.submit')),
            ),
          ],
        ),
      ),
    );
  }
}
