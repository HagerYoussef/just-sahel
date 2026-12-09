import 'package:flutter/material.dart';

import '../../../../core/network/api_failure.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../core/ui/app_empty_state.dart';
import '../../../../core/ui/app_error_view.dart';
import '../../../../core/ui/app_skeleton.dart';
import '../../../../core/ui/staggered.dart';
import '../../data/owner_repository.dart';
import '../../../../l10n/app_localizations.dart';

/// The owner's money: the balance ledger the website shows under Wallet, and
/// the paid stays that produced it.
class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key, this.repository});

  /// Lets a test supply canned data instead of calling the API.
  final OwnerRepository? repository;

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  late final OwnerRepository _repository;
  bool _ownsRepository = false;
  int _tab = 0;

  Future<Map<String, dynamic>>? _ledger;
  Future<Map<String, dynamic>>? _earnings;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? OwnerRepository();
    _ownsRepository = widget.repository == null;
    _load();
  }

  @override
  void dispose() {
    if (_ownsRepository) _repository.dispose();
    super.dispose();
  }

  void _load() {
    setState(() {
      _ledger = _repository.transactions();
      _earnings = _repository.earnings();
    });
  }

  static String money(num value) {
    final rounded = value.round();
    final negative = rounded < 0;
    final digits = rounded.abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
      buffer.write(digits[i]);
    }
    return '${negative ? '-' : ''}EGP $buffer';
  }

  static String _date(Object? value) {
    if (value is! String || value.isEmpty) return '';
    final parsed = DateTime.tryParse(value);
    if (parsed == null) return '';
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${parsed.day} ${months[parsed.month - 1]} ${parsed.year}';
  }

  static String _text(Object? value) {
    if (value is Map && value['en'] is String) return value['en'] as String;
    if (value is String) return value;
    return '';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(
          AppLocalizations.of(context).app('wallet.title'),
          style: AppFonts.cormorantGaramond(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: AppColors.primary,
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () async => _load(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            FutureBuilder<Map<String, dynamic>>(
              future: _ledger,
              builder: (context, snapshot) {
                final totals = snapshot.data?['totals'];
                final map = totals is Map ? totals : const <String, dynamic>{};
                final credits = map['credits'] is num ? map['credits'] as num : 0;
                final debits = map['debits'] is num ? map['debits'] as num : 0;
                final net = map['net'] is num ? map['net'] as num : credits - debits;
                return Container(
                  padding: EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppLocalizations.of(context).app('wallet.netBalance').toUpperCase(),
                        style: AppFonts.manrope(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 2,
                          color: const Color(0xFFF1D6A7),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        money(net),
                        style: AppFonts.cormorantGaramond(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFFFDFBF7),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          _miniStat('EARNED', money(credits)),
                          Container(
                            width: 1,
                            height: 26,
                            color: Colors.white.withValues(alpha: 0.18),
                          ),
                          _miniStat('PAID OUT', money(debits)),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                _segment('LEDGER', 0),
                const SizedBox(width: 8),
                _segment('EARNINGS', 1),
              ],
            ),
            const SizedBox(height: 16),
            if (_tab == 0) _buildLedger() else _buildEarnings(),
          ],
        ),
      ),
    );
  }

  Widget _miniStat(String label, String value) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.only(right: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: AppFonts.manrope(
                fontSize: 8.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.4,
                color: const Color(0xFFF1D6A7).withValues(alpha: 0.85),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: AppFonts.manrope(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: const Color(0xFFFDFBF7),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _segment(String label, int index) {
    final selected = _tab == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _tab = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 11),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : Colors.white,
            borderRadius: BorderRadius.circular(100),
            border: Border.all(
              color: selected ? AppColors.primary : const Color(0xFFD9CFC9),
            ),
          ),
          child: Text(
            label,
            style: AppFonts.manrope(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.6,
              color: selected ? AppColors.onPrimary : AppColors.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLedger() {
    return FutureBuilder<Map<String, dynamic>>(
      future: _ledger,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const AppSkeletonRows(count: 4, height: 68);
        }
        if (snapshot.hasError) {
          return AppErrorView(
            message: describeError(snapshot.error!, fallback: 'Could not load your ledger.'),
            onRetry: _load,
          );
        }
        final items = snapshot.data?['items'];
        final rows = items is List ? items.whereType<Map>().toList() : <Map>[];
        if (rows.isEmpty) {
          return AppEmptyState(
            icon: Icons.receipt_long_outlined,
            title: AppLocalizations.of(context).app('wallet.ledgerEmptyTitle'),
            message: AppLocalizations.of(context).app('wallet.ledgerEmptyBody'),
          );
        }
        return Column(
          children: [
            for (var i = 0; i < rows.length; i++)
              StaggeredItem(
                index: i,
                step: 40,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _ledgerRow(rows[i]),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _ledgerRow(Map row) {
    final type = row['type'] is String ? row['type'] as String : '';
    final amount = row['amount'] is num ? row['amount'] as num : 0;
    final credit = amount >= 0;
    final label = switch (type) {
      'BOOKING_EARNING' => 'Booking earning',
      'WITHDRAWAL_PAID' => 'Withdrawal paid',
      'ADJUSTMENT' => 'Adjustment',
      _ => 'Entry',
    };
    final note = row['note'] is String && (row['note'] as String).trim().isNotEmpty
        ? row['note'] as String
        : _date(row['createdAt']);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFDCC0BE).withValues(alpha: 0.55)),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: (credit ? const Color(0xFF2E7D5B) : AppColors.primary)
                  .withValues(alpha: 0.1),
            ),
            child: Icon(
              credit ? Icons.south_west : Icons.north_east,
              size: 16,
              color: credit ? const Color(0xFF2E7D5B) : AppColors.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppFonts.manrope(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF2C1113),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  note,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppFonts.manrope(fontSize: 11, color: AppColors.onSurfaceVariant),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${credit ? '+' : ''}${money(amount)}',
            style: AppFonts.manrope(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: credit ? const Color(0xFF2E7D5B) : AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEarnings() {
    return FutureBuilder<Map<String, dynamic>>(
      future: _earnings,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const AppSkeletonRows(count: 3, height: 84);
        }
        if (snapshot.hasError) {
          return AppErrorView(
            message: describeError(snapshot.error!, fallback: 'Could not load your earnings.'),
            onRetry: _load,
          );
        }
        final items = snapshot.data?['items'];
        final rows = items is List ? items.whereType<Map>().toList() : const <Map>[];
        final totals = snapshot.data?['totals'];
        final map = totals is Map ? totals : <String, dynamic>{};
        if (rows.isEmpty) {
          return AppEmptyState(
            icon: Icons.savings_outlined,
            title: AppLocalizations.of(context).app('wallet.earningsEmptyTitle'),
            message: AppLocalizations.of(context).app('wallet.earningsEmptyBody'),
          );
        }
        return Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
              decoration: BoxDecoration(
                color: const Color(0xFFFDFBF7),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Color(0xFFF1D6A7)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    AppLocalizations.of(context).app('wallet.paidStays', params: {'n': '${map['count'] is num ? (map['count'] as num).toInt() : rows.length}'}),
                    style: AppFonts.manrope(fontSize: 11.5, color: AppColors.onSurfaceVariant),
                  ),
                  Text(
                    '${AppLocalizations.of(context).app('wallet.paidOut')} ${money(map['totalPayout'] is num ? map['totalPayout'] as num : 0)}',
                    style: AppFonts.manrope(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < rows.length; i++)
              StaggeredItem(
                index: i,
                step: 40,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _earningRow(rows[i]),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _earningRow(Map row) {
    final property = row['propertyId'];
    final title = property is Map ? _text(property['title']) : '';
    final payout = row['ownerPayout'] is num ? row['ownerPayout'] as num : 0;
    final fee = row['platformFee'] is num ? row['platformFee'] as num : 0;
    final guest = row['guestName'] is String ? row['guestName'] as String : '';
    final stay = '${_date(row['checkIn'])} - ${_date(row['checkOut'])}';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Color(0xFFDCC0BE).withValues(alpha: 0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title.isEmpty ? AppLocalizations.of(context).app('wallet.yourHome') : title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppFonts.cormorantGaramond(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF2C1113),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                money(payout),
                style: AppFonts.manrope(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            stay,
            style: AppFonts.manrope(fontSize: 11, color: AppColors.onSurfaceVariant),
          ),
          if (guest.isNotEmpty || fee > 0) ...[
            const SizedBox(height: 2),
            Text(
              [
                if (guest.isNotEmpty) guest,
                if (fee > 0) 'fee ${money(fee)}',
              ].join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppFonts.manrope(fontSize: 11, color: AppColors.outline),
            ),
          ],
        ],
      ),
    );
  }
}
