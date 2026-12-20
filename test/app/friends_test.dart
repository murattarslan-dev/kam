import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/friends/friend_service.dart';

void main() {
  test('satırlar arkadaş / gelen / giden olarak ayrılır', () {
    final st = FriendService.buildState(
      'me',
      [
        {
          'id': 1,
          'requester': 'me',
          'addressee': 'a',
          'status': 'arkadas',
          'updated_at': '2026-12-20T10:00:00Z',
        },
        {
          'id': 2,
          'requester': 'b',
          'addressee': 'me',
          'status': 'arkadas',
          'updated_at': '2026-12-20T10:00:00Z',
        },
        {
          'id': 3,
          'requester': 'c',
          'addressee': 'me',
          'status': 'bekliyor',
          'updated_at': '2026-12-20T10:00:00Z',
        },
        {
          'id': 4,
          'requester': 'me',
          'addressee': 'd',
          'status': 'bekliyor',
          'updated_at': '2026-12-20T10:00:00Z',
        },
      ],
      {
        'a': {'display_name': 'Zeki', 'war_power': 10},
        'b': {'display_name': 'ayaz', 'war_power': 20},
      },
    );
    expect(st.loaded, isTrue);
    expect([for (final e in st.friends) e.name], ['ayaz', 'Zeki']);
    expect(st.incoming.single.playerId, 'c');
    expect(st.incoming.single.rowId, 3);
    expect(st.outgoing.single.playerId, 'd');
    expect(st.outgoing.single.name, '?');
    expect(st.relationTo('a'), FriendRelation.friend);
    expect(st.relationTo('c'), FriendRelation.incoming);
    expect(st.relationTo('d'), FriendRelation.outgoing);
    expect(st.relationTo('z'), FriendRelation.none);
  });

  test('istek sonucu metinleri', () {
    expect(
      friendRequestText(FriendRequestResult.becameFriends, 'Ayaz'),
      contains('arkadaşsınız'),
    );
    expect(
      friendRequestText(FriendRequestResult.youBlocked, 'Ayaz'),
      contains('engel'),
    );
  });
}
