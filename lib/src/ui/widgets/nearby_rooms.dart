import 'panel.dart';

import 'package:flutter/material.dart';
import 'package:horizont/horizont.dart';

import '../../game/game_config.dart';
import '../../game/tank_game.dart';
import '../../l10n/l10n.dart';
import '../../net/nearby_link.dart';
import '../../net/room.dart';
import '../theme.dart';

/// Playing with people in the same room, from device to device: opens such
/// a room or looks for one. Nothing of it goes through the server, so it
/// works without one and takes no slot of the Realtime budget.
class NearbyRooms extends StatefulWidget {
  const NearbyRooms({required this.game, this.link, super.key});

  final TankGame game;

  /// Stands in for the device's link, in a test.
  final NearbyLink? link;

  @override
  State<NearbyRooms> createState() => _NearbyRoomsState();
}

class _NearbyRoomsState extends State<NearbyRooms> {
  NearbyLink get _link => widget.link ?? NearbyLink.instance;

  @override
  void dispose() {
    // Nobody looks at the list any more.
    _link.scan(on: false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final here = widget.game.net.isNearby;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        SectionMark(tr('In der Nähe', 'Nearby')),
        const SizedBox(height: HzSpace.s8),
        Text(
          here
              ? tr(
                  'Dieser Raum läuft direkt zwischen euren Geräten. Wer '
                      'neben dir sitzt, findet ihn auf seinem iPhone, iPad, '
                      'Mac oder Apple TV unter „In der Nähe“.',
                  'This room runs straight between your devices. Whoever '
                      'sits next to you finds it on their iPhone, iPad, Mac '
                      'or Apple TV under "Nearby".',
                )
              : tr(
                  'Im selben Zimmer spielt ihr direkt von Gerät zu Gerät, '
                      'auch ohne Internet. Dafür fragt das Gerät einmal nach '
                      'dem lokalen Netzwerk.',
                  'In the same room you play straight from device to '
                      'device, even without internet. The device asks for '
                      'the local network once for that.',
                ),
          style: GameType.caption,
        ),
        const SizedBox(height: HzSpace.s4),
        if (here)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: openFreshRoom,
              style: TextButton.styleFrom(foregroundColor: GameColors.text),
              child: Text(tr('Zurück ins Netz', 'Back online')),
            ),
          )
        else
          Wrap(
            spacing: HzSpace.s4,
            children: [
              TextButton(
                onPressed: openNearbyRoom,
                style: TextButton.styleFrom(foregroundColor: GameColors.text),
                child: Text(tr('Raum öffnen', 'Open a room')),
              ),
              TextButton(
                onPressed: _link.scanning
                    ? null
                    : () => setState(() => _link.scan(on: true)),
                style: TextButton.styleFrom(foregroundColor: GameColors.text),
                child: Text(tr('Suchen', 'Search')),
              ),
            ],
          ),
        if (!here && _link.scanning)
          ValueListenableBuilder<List<NearbyRoom>>(
            valueListenable: _link.rooms,
            builder: (context, rooms, _) => rooms.isEmpty
                ? Padding(
                    padding: const EdgeInsets.only(top: HzSpace.s4),
                    child: Text(
                      tr(
                        'Suche läuft. Noch kein Raum in der Nähe.',
                        'Searching. No room nearby yet.',
                      ),
                      style: GameType.caption,
                    ),
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [for (final room in rooms.take(8)) _tile(room)],
                  ),
          ),
      ],
    );
  }

  Widget _tile(NearbyRoom room) {
    final full = room.players >= GameConfig.maxPilots;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: HzSpace.s2),
      child: Row(
        children: [
          Text(
            room.room,
            style: GameType.data.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(width: HzSpace.s12),
          Expanded(
            child: Text(
              '${room.host} · ${room.players} '
              '${room.players == 1 ? tr('Pilot', 'pilot') : tr('Piloten', 'pilots')}',
              overflow: TextOverflow.ellipsis,
              style: GameType.caption,
            ),
          ),
          TextButton(
            onPressed: full ? null : () => joinNearbyRoom(room.room),
            child: Text(full ? tr('Voll', 'Full') : tr('Beitreten', 'Join')),
          ),
        ],
      ),
    );
  }
}
