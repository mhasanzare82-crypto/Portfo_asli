import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Native position cards backed by the rendered LBank Futures DOM.
/// The app opens LBank's own close flow; the user confirms there.
class LBankPositionsPanel extends StatefulWidget {
  const LBankPositionsPanel({super.key, required this.controller});
  final WebViewController controller;
  @override
  State<LBankPositionsPanel> createState() => LBankPositionsPanelState();
}

class LBankPositionsPanelState extends State<LBankPositionsPanel> {
  Future<void> refreshFromHost() => _refresh();
  List<Map<String, dynamic>> _positions = [];
  bool _loading = false;
  String? _error;

  static const _readScript = r'''
(() => {
  const clean = v => String(v || '').replace(/\s+/g, ' ').trim();
  const root = document.querySelector('#futures_order_tabs');
  if (!root) return JSON.stringify({ok:false,positions:[]});
  const positions = Array.from(root.querySelectorAll('.orders_container li')).map((card,index) => {
    const text = clean(card.innerText || card.textContent);
    const close = Array.from(card.querySelectorAll('button,[role="button"]'))
      .find(b => clean(b.innerText || b.textContent) === 'بستن');
    return {index,text,hasClose:!!close,fingerprint:text};
  }).filter(p => p.text.length);
  return JSON.stringify({ok:true,positions});
})()
''';

  static dynamic _decode(dynamic value) {
    var result = value;
    for (var i = 0; i < 2 && result is String; i++) {
      try { result = jsonDecode(result); } catch (_) { break; }
    }
    return result;
  }

  Future<void> _refresh() async {
    if (_loading || !mounted) return;
    setState(() { _loading = true; _error = null; });
    try {
      final raw = await widget.controller.runJavaScriptReturningResult(_readScript);
      final decoded = _decode(raw);
      if (decoded is! Map || decoded['ok'] != true) {
        throw StateError('بخش پوزیشن‌های LBank پیدا نشد.');
      }
      final rows = (decoded['positions'] as List? ?? const [])
          .whereType<Map>().map((e) => Map<String,dynamic>.from(e)).toList();
      if (mounted) setState(() { _positions = rows; });
    } catch (e) {
      if (mounted) setState(() { _error = 'خواندن پوزیشن‌ها ناموفق بود: $e'; });
    } finally {
      if (mounted) setState(() { _loading = false; });
    }
  }

  Future<void> _requestClose(Map<String,dynamic> position) async {
    final text = (position['text'] ?? '').toString();
    final fingerprint = (position['fingerprint'] ?? '').toString();
    if (fingerprint.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('درخواست بستن همین پوزیشن؟'),
        content: Text(
          'این مرحله فقط پنجرهٔ بستن همان کارت را در LBank باز می‌کند. '
          'تأیید نهایی را باید جداگانه در خود سایت انجام بدهی.\\n\\n'
          '${text.length > 420 ? '${text.substring(0,420)}…' : text}',
          textDirection: TextDirection.rtl),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx,false), child: const Text('انصراف')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx,true),
            child: const Text('ادامه به بستن')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final script = '''
(() => {
  const clean = v => String(v || '').replace(/\s+/g, ' ').trim();
  const expected = ${JSON.stringify(fingerprint)};
  const root = document.querySelector('#futures_order_tabs');
  if (!root) return 'POSITIONS_ROOT_MISSING';
  const matches = Array.from(root.querySelectorAll('.orders_container li'))
    .filter(card => clean(card.innerText || card.textContent) === expected);
  if (matches.length !== 1) return 'POSITION_CHANGED_OR_AMBIGUOUS';
  const card = matches[0];
  const button = Array.from(card.querySelectorAll('button,[role="button"]'))
    .find(b => clean(b.innerText || b.textContent) === 'بستن');
  if (!button || button.disabled) return 'CLOSE_BUTTON_NOT_AVAILABLE';
  button.click();
  return 'LBANK_CLOSE_DIALOG_OPENED';
})()
''';
    try {
      final result = await widget.controller.runJavaScriptReturningResult(script);
      final status = result.toString().replaceAll('"','');
      if (!mounted) return;
      final message = status == 'LBANK_CLOSE_DIALOG_OPENED'
          ? 'پنجرهٔ بستن همان پوزیشن در LBank باز شد؛ تأیید نهایی با خودت است.'
          : status == 'POSITION_CHANGED_OR_AMBIGUOUS'
              ? 'اطلاعات پوزیشن تغییر کرده یا یکتا نیست؛ هیچ اقدامی انجام نشد.'
              : 'دکمهٔ بستن پیدا نشد؛ هیچ اقدامی انجام نشد. ($status)';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message),duration: const Duration(seconds:5)));
      await _refresh();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('اجرای درخواست ناموفق بود: $e')));
    }
  }

  String _field(String text,String pattern) =>
      RegExp(pattern,caseSensitive:false).firstMatch(text)?.group(1)?.trim() ?? '—';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  @override
  Widget build(BuildContext context) => Container(
    color: Theme.of(context).colorScheme.surface,
    child: Column(children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal:10,vertical:5),
        child: Row(children: [
          const Expanded(child: Text('مدیریت پوزیشن‌ها',textAlign:TextAlign.right,
            style:TextStyle(fontWeight:FontWeight.bold,fontSize:14))),
          if (_loading) const SizedBox(width:17,height:17,
            child:CircularProgressIndicator(strokeWidth:2))
          else IconButton(tooltip:'به‌روزرسانی پوزیشن‌ها',
            visualDensity:VisualDensity.compact,onPressed:_refresh,
            icon:const Icon(Icons.refresh,size:20)),
        ])),
      if (_error != null)
        Padding(padding:const EdgeInsets.all(8),child:Text(_error!,textAlign:TextAlign.center))
      else if (!_loading && _positions.isEmpty)
        const Padding(padding:EdgeInsets.all(10),
          child:Text('در حال حاضر پوزیشن بازی پیدا نشد.',textAlign:TextAlign.center))
      else
        Expanded(child:ListView.builder(
          padding:const EdgeInsets.fromLTRB(8,0,8,8),
          itemCount:_positions.length,
          itemBuilder:(context,index) {
            final p = _positions[index];
            final text = (p['text'] ?? '').toString();
            final symbol = _field(text,r'([A-Z0-9().]+USDT)\s*پرپ');
            final side = text.contains('شورت') ? 'شورت'
              : text.contains('لانگ') ? 'لانگ' : 'جهت نامشخص';
            final entry = _field(text,r'قیمت ورودی\s*([0-9,.]+)');
            final size = _field(text,r'پوزیشن‌ها\s*([0-9,.]+\s*[A-Z0-9().]+)');
            final leverage = _field(text,r'([0-9]+x)');
            final margin = _field(text,r'مارجین\s*([0-9,.]+\s*USDT)');
            final pnl = _field(text,r'سود/زیان تحقق نیافته\s*([+-]?[0-9,.]+\s*USDT(?:\s*\\([^)]+\\))?)');
            return Card(margin:const EdgeInsets.only(bottom:8),
              child:Padding(padding:const EdgeInsets.all(10),
                child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
                  Row(children:[
                    Expanded(child:Text(symbol == '—' ? 'پوزیشن ${index+1}' : symbol,
                      textAlign:TextAlign.right,style:const TextStyle(fontWeight:FontWeight.bold,fontSize:15))),
                    Text(side,style:TextStyle(color:side == 'شورت' ? Colors.red : Colors.green,
                      fontWeight:FontWeight.w600)),
                  ]),
                  const SizedBox(height:6),
                  Wrap(alignment:WrapAlignment.spaceBetween,spacing:12,runSpacing:5,children:[
                    Text('مقدار: $size',textDirection:TextDirection.rtl),
                    Text('ورود: $entry',textDirection:TextDirection.rtl),
                    Text('اهرم: $leverage',textDirection:TextDirection.rtl),
                    Text('مارجین: $margin',textDirection:TextDirection.rtl),
                    Text('سود/زیان: $pnl',textDirection:TextDirection.rtl),
                  ]),
                  const SizedBox(height:8),
                  Align(alignment:Alignment.centerLeft,child:FilledButton.icon(
                    style:FilledButton.styleFrom(backgroundColor:Colors.red.shade700,
                      foregroundColor:Colors.white,visualDensity:VisualDensity.compact),
                    onPressed:p['hasClose'] == true ? () => _requestClose(p) : null,
                    icon:const Icon(Icons.close,size:17),label:const Text('بستن'))),
                ])));
          })),
    ]));
}
