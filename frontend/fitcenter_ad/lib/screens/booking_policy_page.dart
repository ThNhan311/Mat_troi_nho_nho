import 'package:flutter/material.dart';

import 'desktop_shell.dart';

import '../services/api_client.dart';
import '../services/booking_policy_service.dart';

const _savedMessage = 'Đã lưu.';

class BookingPolicyPage extends StatefulWidget {
  final BookingPolicyService service;
  final VoidCallback onLogout;
  const BookingPolicyPage({
    super.key,
    required this.service,
    required this.onLogout,
  });

  @override
  State<BookingPolicyPage> createState() => _BookingPolicyPageState();
}

class _BookingPolicyPageState extends State<BookingPolicyPage> {
  final _formKey = GlobalKey<FormState>();

  final _daysController = TextEditingController();
  final _noticeHoursController = TextEditingController();
  final _cancelHoursController = TextEditingController();
  final _futureBookingsController = TextEditingController();

  BookingPolicy? _policy;
  bool _loading = true, _saving = false, _readReady = false, _reconcile = false;
  int _readGeneration = 0;
  @override
  void initState() {
    super.initState();
    _load();
  }

  bool get _busy => _loading || _saving;
  void _fill(BookingPolicy? policy) {
    final values = policy?.configuration.values.toList() ?? <int>[];
    final controllers = [
      _daysController,
      _noticeHoursController,
      _cancelHoursController,
      _futureBookingsController,
    ];
    for (var i = 0; i < controllers.length; i++) {
      controllers[i].text = values.isEmpty ? '' : values[i].toString();
    }
  }

  Future<void> _load() async {
    if (_saving) return;
    final generation = ++_readGeneration;
    setState(() {
      _loading = true;
      _saveMessage = null;
    });
    try {
      final policy = await widget.service.read();
      if (!mounted || generation != _readGeneration) return;
      setState(() {
        _policy = policy;
        _fill(policy);
        _readReady = true;
        _reconcile = false;
      });
    } on ApiError catch (e) {
      if (mounted && generation == _readGeneration)
        setState(() {
          _readReady = false;
          _saveMessage = e.toString();
        });
    } finally {
      if (mounted && generation == _readGeneration)
        setState(() => _loading = false);
    }
  }

  String? _saveMessage;

  @override
  void dispose() {
    _daysController.dispose();
    _noticeHoursController.dispose();
    _cancelHoursController.dispose();
    _futureBookingsController.dispose();
    super.dispose();
  }

  Future<void> _savePolicy() async {
    if (_busy ||
        !_readReady ||
        _reconcile ||
        !_formKey.currentState!.validate())
      return;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _saveMessage = null;
    });
    try {
      final policy = await widget.service.save({
        'maxAdvanceDays': int.parse(_daysController.text.trim()),
        'minNoticeHours': int.parse(_noticeHoursController.text.trim()),
        'cancelDeadlineHours': int.parse(_cancelHoursController.text.trim()),
        'maxFutureBookings': int.parse(_futureBookingsController.text.trim()),
      });
      if (!mounted) return;
      setState(() {
        _policy = policy;
        _fill(policy);
        _saveMessage = _savedMessage;
      });
    } on ApiError catch (e) {
      if (mounted)
        setState(() {
          _reconcile = e.outcomeUnknown;
          _saveMessage = e.toString();
        });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _numberField({
    required String title,
    required String suffix,
    required TextEditingController controller,
    required int minimum,
    required String fieldName,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      const SizedBox(height: 8),
      TextFormField(
        key: ValueKey(fieldName),
        enabled: !_busy && _readReady && !_reconcile,
        controller: controller,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(suffixText: suffix),
        validator: (value) => validatePolicyInteger(value, minimum),
        onChanged: (_) => setState(() => _saveMessage = null),
      ),
    ],
  );

  /// Two equal columns when there is room, otherwise one.
  Widget _fields() {
    final fields = [
      _numberField(
        title: 'Đặt trước tối đa',
        suffix: 'ngày',
        controller: _daysController,
        minimum: 1,
        fieldName: 'Thời gian đặt trước tối đa',
      ),
      _numberField(
        title: 'Báo trước tối thiểu',
        suffix: 'giờ',
        controller: _noticeHoursController,
        minimum: 0,
        fieldName: 'Thời gian báo trước tối thiểu',
      ),
      _numberField(
        title: 'Hạn hủy trước giờ tập',
        suffix: 'giờ',
        controller: _cancelHoursController,
        minimum: 0,
        fieldName: 'Thời hạn hủy lịch',
      ),
      _numberField(
        title: 'Số lịch sắp tới tối đa',
        suffix: 'lịch',
        controller: _futureBookingsController,
        minimum: 1,
        fieldName: 'Số lịch tương lai tối đa',
      ),
    ];
    const gap = 20.0;
    return LayoutBuilder(
      builder: (context, box) {
        final columns = box.maxWidth >= 640 ? 2 : 1;
        final width = (box.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final field in fields) SizedBox(width: width, child: field),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final saved = _saveMessage == _savedMessage;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Chính sách đặt lịch'),
        actions: [
          IconButton(
            tooltip: 'Tải lại chính sách',
            onPressed: _busy ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
          if (!AdminDesktopScope.isDesktop(context))
            IconButton(
              tooltip: 'Đăng xuất',
              onPressed: widget.onLogout,
              icon: const Icon(Icons.logout),
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_busy) const LinearProgressIndicator(),
                  if (!_loading && _readReady && _policy == null)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 16),
                      child: Text('Chưa cấu hình chính sách.'),
                    ),
                  _fields(),
                  const SizedBox(height: 24),
                  if (_reconcile)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Text(
                        'Chưa rõ đã lưu hay chưa. Bấm tải lại để kiểm tra.',
                      ),
                    ),
                  if (_saveMessage != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        _saveMessage!,
                        style: TextStyle(
                          color: saved ? colors.primary : colors.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: SizedBox(
                      width: 200,
                      child: FilledButton.icon(
                        onPressed: _busy || !_readReady || _reconcile
                            ? null
                            : _savePolicy,
                        icon: const Icon(Icons.save_outlined),
                        label: const Text('Lưu'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
