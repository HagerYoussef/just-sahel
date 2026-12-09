import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_fonts.dart';
import 'event_booking_screen.dart';
import '../../../../core/navigation/app_page_route.dart';
import '../../../../l10n/app_localizations.dart';

class EventDetailScreen extends StatelessWidget {
  const EventDetailScreen({super.key, required this.event});

  final Map<String, dynamic> event;

  @override
  Widget build(BuildContext context) {
    final image = event['imageUrl'] as String? ?? '';
    final description = event['description'] as String? ?? '';
    return Scaffold(
      backgroundColor: const Color(0xFFFDFBF7),
      appBar: AppBar(
        backgroundColor: Color(0xFFFDFBF7),
        title: Text(AppLocalizations.of(context).app('eventDetail.eyebrow'), style: AppFonts.cormorantGaramond(
          color: const Color(0xFF711E20), fontSize: 26, fontWeight: FontWeight.bold,
        )),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: SizedBox(
                width: double.infinity,
                height: 240,
                child: image.isEmpty
                    ? const ColoredBox(color: Color(0xFFF2E9E3), child: Icon(Icons.event_outlined, size: 48))
                    : CachedNetworkImage(
                        imageUrl: image,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => const Icon(Icons.event_outlined, size: 48),
                      ),
              ),
            ),
            const SizedBox(height: 24),
            Text(event['category'] as String? ?? '', style: AppFonts.manrope(
              color: const Color(0xFF711E20), fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1,
            )),
            const SizedBox(height: 8),
            Text(event['title'] as String? ?? '', style: AppFonts.cormorantGaramond(
              color: const Color(0xFF2C1113), fontSize: 34, fontWeight: FontWeight.bold,
            )),
            const SizedBox(height: 12),
            Text(event['location'] as String? ?? '', style: AppFonts.manrope(color: const Color(0xFF564241))),
            const SizedBox(height: 8),
            Text(event['date'] as String? ?? '', style: AppFonts.manrope(color: const Color(0xFF564241))),
            const SizedBox(height: 20),
            Text(event['price'] as String? ?? '', style: AppFonts.manrope(
              color: const Color(0xFF711E20), fontSize: 18, fontWeight: FontWeight.bold,
            )),
            if (description.isNotEmpty) ...[
              const SizedBox(height: 24),
              Text(description, style: AppFonts.manrope(fontSize: 14, height: 1.6, color: const Color(0xFF564241))),
            ],
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: event['isSoldOut'] == true || (event['id'] as String? ?? '').isEmpty
                    ? null
                    : () => Navigator.push(context, AppPageRoute(
                        builder: (_) => EventBookingScreen(event: event),
                      )),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Color(0xFF711E20),
                  foregroundColor: Colors.white,
                ),
                child: Text(event['isSoldOut'] == true
                    ? AppLocalizations.of(context).t('events.badges.soldOut', fallback: 'Sold out').toUpperCase()
                    : AppLocalizations.of(context).app('eb.bookTickets').toUpperCase()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
