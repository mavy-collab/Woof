import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../config.dart';
import '../services/navigation.dart';
import '../theme.dart';

/// Vérification anti-robots (Cloudflare Turnstile) affichée dans une fenêtre.
/// Renvoie le jeton à transmettre à Supabase, ou `null` si l'utilisateur annule ou si elle échoue.
Future<String?> solveCaptcha() async {
  final context = navigatorKey.currentContext;
  if (context == null) return null;
  return showDialog<String>(context: context, barrierDismissible: false, builder: (_) => const _CaptchaDialog());
}

class _CaptchaDialog extends StatefulWidget {
  const _CaptchaDialog();
  @override
  State<_CaptchaDialog> createState() => _CaptchaDialogState();
}

class _CaptchaDialogState extends State<_CaptchaDialog> {
  late final WebViewController _web = WebViewController()
    ..setJavaScriptMode(JavaScriptMode.unrestricted)
    ..setBackgroundColor(Colors.transparent)
    ..addJavaScriptChannel('Captcha', onMessageReceived: (m) {
      // Un message vide signale une erreur de la vérification.
      if (mounted) Navigator.pop(context, m.message.isEmpty ? null : m.message);
    })
    ..loadHtmlString(_html(Config.captchaSiteKey), baseUrl: 'https://localhost');

  /// La clé du site est publique par conception : elle n'est utile qu'avec le secret côté Supabase.
  static String _html(String siteKey) => '''
<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">
<script src="https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit" async defer></script>
</head><body style="margin:0;display:flex;align-items:center;justify-content:center;height:100vh">
<div id="w"></div>
<script>
var t = setInterval(function () {
  if (window.turnstile) {
    clearInterval(t);
    turnstile.render('#w', {
      sitekey: ${_js(siteKey)},
      callback: function (token) { Captcha.postMessage(token); },
      'error-callback': function () { Captcha.postMessage(''); }
    });
  }
}, 100);
</script></body></html>''';

  static String _js(String s) => "'${s.replaceAll(r'\', r'\\').replaceAll("'", r"\'")}'";

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Une dernière vérification'),
        content: SizedBox(
          width: 320,
          height: 110,
          child: WebViewWidget(controller: _web),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler', style: TextStyle(color: C.green))),
        ],
      );
}
