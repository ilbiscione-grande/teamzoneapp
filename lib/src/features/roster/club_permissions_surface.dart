part of '../../app/teamzone_app.dart';

/// Rights the server gives with club.admin as well
/// (internal.actor_manages_club_referees; club.register.manage, decision
/// package 14): a switch of their own would mislead.
bool _includedInAdmin(Set<String> capabilities, String area) =>
    (area == 'club.referees.manage' || area == 'club.register.manage') &&
    !capabilities.contains(area) &&
    capabilities.contains('club.admin');

const _clubAreaLabels = {
  'club.admin': (
    'Klubbadmin',
    'Medlemsansökningar, lag, roller och Klubbens roller. Klubben har alltid minst en.',
  ),
  'club.register.manage': (
    'Kansli/register',
    'Medlemsregistret och avgifterna, inte lag eller behörigheter.',
  ),
  'club.teams.read': (
    'Alla lag (läsa)',
    'Alla lags aktiviteter, närvaro och säsongsplanering. Inga känsliga spelaruppgifter, inga ändringar.',
  ),
  'publication.manage': (
    'Publicering',
    'Klubbsidan, lagsidor och ansökningar om lagsida.',
  ),
  'club.messaging.manage': (
    'Anslag',
    'Skicka anslag till ledare, spelare eller hela klubben.',
  ),
  'club.referees.manage': ('Domartillsättning', 'Klubbens matcher och domare.'),
  'club.referees.pay': ('Domarersättning', 'Betala ut domarnas ersättningar.'),
  'club.safeguarding.manage': (
    'Trygghet',
    'Vårdnadshavare och inbjudningar till skyddade personer.',
  ),
  'message.moderate': ('Moderering', 'Stänga trådar och radera meddelanden.'),
  'club.billing.manage': ('Fakturering', 'Köpa och säga upp klubbens paket.'),
  'economy.read': ('Läsa ekonomin', 'Bokföring, rapporter och underlag.'),
  'economy.post': ('Bokföra', 'Bokföra verifikationer.'),
  'economy.approve': ('Attestera', 'Godkänna utlägg och ersättningar.'),
};

/// The page's groups of club rights.
const _clubAreaGroups = [
  ('Klubb', ['club.admin', 'club.register.manage', 'club.teams.read']),
  ('Kommunikation', ['publication.manage', 'club.messaging.manage']),
  ('Domare', ['club.referees.manage', 'club.referees.pay']),
  ('Trygghet', ['club.safeguarding.manage', 'message.moderate']),
  (
    'Ekonomi',
    ['club.billing.manage', 'economy.read', 'economy.post', 'economy.approve'],
  ),
];

/// The club's subroles (D3): each adds its rights. A person can have several.
const _clubRoleTemplates = [
  ('Klubbadmin', {'club.admin'}),
  ('Kansli/registeransvarig', {'club.register.manage'}),
  ('Sportansvarig', {'club.teams.read'}),
  ('Kommunikatör', {'publication.manage', 'club.messaging.manage'}),
  ('Domaransvarig', {'club.referees.manage', 'club.referees.pay'}),
  ('Trygghetsansvarig', {'club.safeguarding.manage', 'message.moderate'}),
  ('Ekonomiansvarig', {'economy.read', 'economy.post', 'economy.approve'}),
  ('Fakturaansvarig', {'club.billing.manage'}),
];

/// Klubbens roller (decision package 14, ROL-09): every club right of the
/// club's functionaries, by the club admins. Each switch saves at once; a
/// subrole adds its rights. Board posts are shown locked: their rights
/// follow the post. The economy rights only their holders can give, and the
/// club always keeps a club admin.
class _ClubPermissionsSurface extends StatefulWidget {
  const _ClubPermissionsSurface({required this.clubId, required this.roster});
  final String clubId;
  final RosterServices roster;

  @override
  State<_ClubPermissionsSurface> createState() =>
      _ClubPermissionsSurfaceState();
}

class _ClubPermissionsSurfaceState extends State<_ClubPermissionsSurface> {
  late Future<ClubPermissions> _permissions = _load();
  String? _busyPerson;

  Future<ClubPermissions> _load() =>
      widget.roster.getClubPermissions(widget.clubId);

  Future<void> _save(
    ClubPermissionPerson person,
    Set<String> wanted,
    String done,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busyPerson = person.personId);
    try {
      await widget.roster.setClubPermissions(
        clubId: widget.clubId,
        personId: person.personId,
        capabilities: wanted.toList(),
        expected: person.capabilities.toList(),
        idempotencyKey: _newUuid(),
      );
      messenger.showSnackBar(SnackBar(content: Text(done)));
    } on TeamRoleException catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(switch (error.code) {
            'last_memberships_manager' =>
              'Klubben måste ha minst en klubbadmin.',
            'not_grantable' =>
              'Ekonomins rättigheter kan bara den ge som själv har dem.',
            _ =>
              'Behörigheterna har ändrats av någon annan. De senaste visas nu.',
          }),
        ),
      );
    } catch (error) {
      AppErrors.caught('club_permissions_surface._save', error);
      messenger.showSnackBar(
        const SnackBar(content: Text('Behörigheten kunde inte sparas.')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _busyPerson = null;
          _permissions = _load();
        });
      }
    }
  }

  void _toggle(ClubPermissionPerson person, String area, bool on) {
    final wanted = {...person.capabilities};
    on ? wanted.add(area) : wanted.remove(area);
    final label = _clubAreaLabels[area]?.$1 ?? area;
    unawaited(
      _save(
        person,
        wanted,
        on
            ? '${person.name} har nu $label.'
            : '${person.name} har inte längre $label.',
      ),
    );
  }

  void _addRole(
    ClubPermissions permissions,
    ClubPermissionPerson person,
    (String, Set<String>) role,
  ) {
    final (name, rights) = role;
    final missing = rights.difference(person.capabilities);
    final allowed = missing.intersection(permissions.grantable);
    if (allowed.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            missing.isEmpty
                ? '${person.name} har redan $name.'
                : 'Du kan inte ge $name. Ekonomins rättigheter ger den som själv har dem, till exempel kassören.',
          ),
        ),
      );
      return;
    }
    unawaited(
      _save(
        person,
        {...person.capabilities, ...allowed},
        allowed.length == missing.length
            ? '${person.name} är nu $name.'
            : '${person.name} fick det du kan ge av $name.',
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Klubbens roller')),
    body: FutureBuilder<ClubPermissions>(
      future: _permissions,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: TextButton(
              onPressed: () => setState(() => _permissions = _load()),
              child: const Text(
                'Behörigheterna kunde inte hämtas. Försök igen.',
              ),
            ),
          );
        }
        final permissions = snapshot.data;
        if (permissions == null) {
          return const Center(child: CircularProgressIndicator());
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Ge klubbens funktionärer deras uppdrag, till exempel Kansli '
              'eller Domaransvarig, eller enskilda rättigheter. '
              'Styrelseposter ger sina rättigheter av sig själva och ändras '
              'i styrelseregistret. Ekonomins rättigheter kan bara den ge som '
              'själv har dem.',
            ),
            const SizedBox(height: 12),
            if (permissions.people.isEmpty)
              const Text('Klubben har inga funktionärer än.'),
            for (final person in permissions.people)
              _ClubRolePersonCard(
                key: ValueKey('club-permissions-${person.personId}'),
                person: person,
                permissions: permissions,
                busy: _busyPerson != null,
                onToggle: (area, on) => _toggle(person, area, on),
                onAddRole: (role) => _addRole(permissions, person, role),
              ),
          ],
        );
      },
    ),
  );
}

/// One functionary: their roles at a glance, the subroles to add, the board
/// posts and every club right.
class _ClubRolePersonCard extends StatelessWidget {
  const _ClubRolePersonCard({
    super.key,
    required this.person,
    required this.permissions,
    required this.busy,
    required this.onToggle,
    required this.onAddRole,
  });
  final ClubPermissionPerson person;
  final ClubPermissions permissions;
  final bool busy;
  final void Function(String area, bool on) onToggle;
  final ValueChanged<(String, Set<String>)> onAddRole;

  /// The subroles whose rights the person has, else the single rights.
  String _summary(BoardStrings board) {
    final caps = person.capabilities;
    final roles = [
      for (final (name, rights) in _clubRoleTemplates)
        if (caps.containsAll(rights)) name,
    ];
    final covered = {
      for (final (name, rights) in _clubRoleTemplates)
        if (roles.contains(name)) ...rights,
    };
    final rest = [
      for (final area in ClubPermissions.areas)
        if (caps.contains(area) && !covered.contains(area))
          _clubAreaLabels[area]!.$1,
    ];
    final posts = [for (final post in person.board) board.office(post.office)];
    final parts = [...posts, ...roles, ...rest];
    return parts.isEmpty ? 'Inga klubbuppdrag' : parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final board = BoardStrings.of(context);
    final viaPost = {
      for (final post in person.board)
        for (final capability in post.capabilities)
          capability: board.office(post.office),
    };
    return Card(
      child: ExpansionTile(
        title: Text(person.isSelf ? '${person.name} (du)' : person.name),
        subtitle: Text(_summary(board)),
        trailing: PopupMenuButton<(String, Set<String>)>(
          key: ValueKey('club-role-add-${person.personId}'),
          tooltip: 'Lägg till uppdrag',
          enabled: !busy,
          icon: const Icon(Icons.person_add_alt),
          onSelected: onAddRole,
          itemBuilder: (_) => [
            for (final role in _clubRoleTemplates)
              PopupMenuItem(value: role, child: Text(role.$1)),
          ],
        ),
        childrenPadding: const EdgeInsets.only(bottom: 8),
        children: [
          for (final post in person.board)
            ListTile(
              dense: true,
              leading: const Icon(Icons.lock_outline),
              title: Text(board.office(post.office)),
              subtitle: const Text(
                'Styrelsepost: rättigheterna följer av posten.',
              ),
            ),
          for (final (group, areas) in _clubAreaGroups) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(group, style: theme.textTheme.titleSmall),
            ),
            for (final area in areas)
              if (_includedInAdmin(person.capabilities, area) ||
                  (viaPost.containsKey(area) &&
                      !person.capabilities.contains(area)))
                ListTile(
                  key: ValueKey('club-permission-${person.personId}-$area'),
                  dense: true,
                  title: Text(_clubAreaLabels[area]!.$1),
                  subtitle: Text(
                    _includedInAdmin(person.capabilities, area)
                        ? 'Ingår i Klubbadmin.'
                        : 'Följer av posten ${viaPost[area]}.',
                  ),
                  trailing: Icon(
                    Icons.check_circle,
                    color: theme.colorScheme.primary,
                    semanticLabel: 'Har behörigheten',
                  ),
                )
              else
                SwitchListTile(
                  key: ValueKey('club-permission-${person.personId}-$area'),
                  dense: true,
                  title: Text(_clubAreaLabels[area]!.$1),
                  subtitle: Text(_clubAreaLabels[area]!.$2),
                  value: person.capabilities.contains(area),
                  onChanged: busy || !permissions.grantable.contains(area)
                      ? null
                      : (on) => onToggle(area, on),
                ),
          ],
        ],
      ),
    );
  }
}

/// Every club keeps an admin who can sign in (migration
/// 20270316090000_club_keeps_an_admin.sql): taking Klubbadmin (club.admin)
/// from the last one, ending their role or unlinking their account is
/// refused.
bool _isLastClubAdmin(Object error) =>
    error.toString().contains('last_memberships_manager');

const _lastClubAdminMessage =
    'Klubben måste ha minst en klubbadmin. Ge först någon annan Klubbadmin under Klubbens roller.';
