import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../screens/chats.dart';
import '../screens/group_walks.dart';
import '../services/backend.dart';
import '../services/chat_service.dart';
import '../services/group_walks.dart';
import '../services/navigation.dart';
import '../services/nearby_service.dart';
import '../state.dart';
import '../theme.dart';
import 'bone_flight.dart';
import 'dog.dart';

/// Affiche, par-dessus n'importe quel écran, la notification « un autre chien est tout près ».
void showMeetingBanner(NearbyDog other) {
  final messenger = messengerKey.currentState;
  if (messenger == null) return;
  HapticFeedback.mediumImpact();
  final companion = companions.firstWhere((c) => c.name == other.companion, orElse: () => companions.first);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: C.deep,
      duration: const Duration(seconds: 12),
      action: SnackBarAction(
        label: 'Envoyer un os',
        textColor: C.lime,
        onPressed: () => _sendBone(other),
      ),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      padding: const EdgeInsets.fromLTRB(12, 12, 18, 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      content: Row(children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: C.lime, width: 3),
          ),
          child: ClipOval(child: Center(child: Dog(companion, size: 48, headOnly: true))),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Text(nearby.messageFor(other),
              style: const TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w600, height: 1.3)),
        ),
      ]),
    ));
}

/// Longueur maximale du petit mot qui accompagne un os.
const boneNoteMax = 140;

Future<void> _sendBone(NearbyDog other) async {
  final context = navigatorKey.currentContext;
  if (context == null) return;
  final note = await showDialog<String>(context: context, builder: (_) => BoneNoteDialog(name: other.name));
  if (note == null) return; // annulé
  final sent = await nearby.sendBone(other, note: note);
  final messenger = messengerKey.currentState;
  if (messenger == null) return;
  if (sent) {
    chats.refresh();
    HapticFeedback.lightImpact();
    final companion = companions.firstWhere((c) => c.name == other.companion, orElse: () => companions.first);
    showBoneFlight(dog: companion, message: '${other.name} est ravi de son os !');
  }
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: C.deep,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      content: Text(
        sent
            ? 'Un os est parti pour ${other.name} !'
            : '${other.name} est déjà reparti, ou a déjà reçu un os de votre part. Réessayez plus tard.',
        style: const TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w600, height: 1.3),
      ),
    ));
}

/// Demande le petit mot facultatif à joindre à l'os. Renvoie le texte (vide si aucun), ou `null` si on annule.
class BoneNoteDialog extends StatefulWidget {
  final String name;
  const BoneNoteDialog({super.key, required this.name});

  @override
  State<BoneNoteDialog> createState() => _BoneNoteDialogState();
}

class _BoneNoteDialogState extends State<BoneNoteDialog> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text('Un os pour ${widget.name}'),
        content: TextField(
          controller: _text,
          maxLength: boneNoteMax,
          maxLines: 3,
          minLines: 1,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            hintText: 'Un petit mot (facultatif)',
            helperText: 'Il ouvre une discussion avec cette personne.',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
          TextButton(
              onPressed: () => Navigator.pop(context, _text.text.trim()),
              child: const Text('Envoyer l’os', style: TextStyle(fontWeight: FontWeight.w800))),
        ],
      );
}

/// Affiche « un chien croisé vous envoie un os ».
void showBoneBanner(NearbyDog from) {
  final messenger = messengerKey.currentState;
  if (messenger == null) return;
  chats.refresh(); // l'os a pu s'accompagner d'un mot
  HapticFeedback.heavyImpact();
  final companion = companions.firstWhere((c) => c.name == from.companion, orElse: () => companions.first);
  showBoneFlight(dog: appState.dog, message: 'Un os de ${from.name} ! Wouf !', incoming: true);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: C.deep,
      duration: const Duration(seconds: 10),
      action: SnackBarAction(
        label: 'Répondre',
        textColor: C.lime,
        onPressed: () => navigatorKey.currentState?.push(MaterialPageRoute(builder: (_) => const ChatsScreen())),
      ),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      padding: const EdgeInsets.fromLTRB(12, 12, 18, 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      content: Row(children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: C.lime, width: 3),
          ),
          child: ClipOval(child: Center(child: Dog(companion, size: 48, headOnly: true))),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Text('${from.name} vous envoie un os ! Wouf !',
              style: const TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w600, height: 1.3)),
        ),
      ]),
    ));
}

/// Affiche « une balade vient d'être proposée près de vous » (ou le nombre de nouvelles balades).
void showWalksBanner(List<GroupWalk> walks) {
  final messenger = messengerKey.currentState;
  if (messenger == null || walks.isEmpty) return;
  HapticFeedback.mediumImpact();
  final one = walks.length == 1 ? walks.first : null;
  final text = one != null
      ? '${one.organizerName} propose « ${one.title} » ${walkWhen(one.startsAt!, DateTime.now()).toLowerCase()}.'
      : '${walks.length} nouvelles balades près de vous.';
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: C.deep,
      duration: const Duration(seconds: 12),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      action: SnackBarAction(
        label: 'Voir',
        textColor: C.lime,
        onPressed: () => navigatorKey.currentState?.push(MaterialPageRoute(
            builder: (_) => one != null ? WalkDetailScreen(walkId: one.id, first: one) : const GroupWalksScreen())),
      ),
      content: Row(children: [
        const Icon(Icons.groups_2_outlined, color: C.lime, size: 30),
        const SizedBox(width: 12),
        Expanded(
          child: Text(text,
              style: const TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w600, height: 1.3)),
        ),
      ]),
    ));
}
