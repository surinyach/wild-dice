import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../services/game_service.dart';
import '../../../../shared/widgets/jungle_action_button.dart';
import '../../../../shared/widgets/jungle_back_button.dart';
import '../../../game_lobby/presentation/pages/gameplay_background.dart';
import '../../domain/challenge.dart';
import '../widgets/challenge_card.dart';

class CustomChallengesPage extends StatefulWidget {
  const CustomChallengesPage({
    super.key,
    required this.gameId,
    required this.hostUid,
    required this.service,
  });
  final String gameId;
  final String hostUid;
  final CustomChallengeAccess service;
  @override
  State<CustomChallengesPage> createState() => _CustomChallengesPageState();
}

class _CustomChallengesPageState extends State<CustomChallengesPage> {
  final _text = TextEditingController();
  final _title = TextEditingController();
  late final Stream<List<Challenge>> _items;
  ChallengeType _type = ChallengeType.normal;
  String? _editing;
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    _items = widget.service.watchCustomChallenges(widget.gameId);
    _text.addListener(_changed);
    _title.addListener(_changed);
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _text.removeListener(_changed);
    _text.dispose();
    _title.removeListener(_changed);
    _title.dispose();
    super.dispose();
  }

  Future<bool> _notice() async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => Theme(
          data: Theme.of(context).copyWith(
            textTheme: GoogleFonts.baloo2TextTheme(Theme.of(context).textTheme),
          ),
          child: AlertDialog(
            backgroundColor: const Color(0xFF1B3024),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: const BorderSide(color: Color(0xFFE6150E), width: 2),
            ),
            title: Text(
              'Juega con responsabilidad',
              style: GoogleFonts.baloo2(
                color: const Color(0xFFFF5D51),
                fontWeight: FontWeight.w800,
              ),
            ),
            content: const SingleChildScrollView(
              child: Text(
                'Los desafíos personalizados los crean los jugadores, no los desarrolladores del juego.\n\nEres responsable de los desafíos que creas y de tus propias acciones durante la partida.\n\nNo crees ni realices desafíos peligrosos, ilegales, abusivos o discriminatorios, ni que vulneren la privacidad, la seguridad o el consentimiento de otra persona.\n\nTodos los jugadores tienen derecho a rechazar un desafío o dejar de participar en cualquier momento.\n\nRespeta a los demás jugadores, sus límites y sus decisiones.',
                style: TextStyle(color: Colors.white),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text(
                  'CANCELAR',
                  style: TextStyle(color: Colors.white70),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text(
                  'ENTIENDO Y ACEPTO',
                  style: TextStyle(color: Color(0xFFFF5D51)),
                ),
              ),
            ],
          ),
        ),
      ) ??
      false;
  Future<void> _save() async {
    final text = _text.text.trim();
    final title = _title.text.trim();
    if (_busy ||
        text.isEmpty ||
        text.runes.length > 250 ||
        title.isEmpty ||
        title.runes.length > 60) {
      return;
    }
    setState(() => _busy = true);
    try {
      if (_editing == null) {
        if (!await _notice()) return;
      }
      await widget.service.saveCustomChallenge(
        widget.gameId,
        text,
        _type,
        title: title,
        id: _editing,
      );
      _text.clear();
      _title.clear();
      if (mounted) {
        setState(() => _editing = null);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Desafío guardado.', style: GoogleFonts.baloo2()),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'No se ha podido guardar el desafío.',
              style: GoogleFonts.baloo2(),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(Challenge challenge) async {
    final yes =
        await showDialog<bool>(
          context: context,
          builder: (context) => Theme(
            data: Theme.of(context).copyWith(
              textTheme: GoogleFonts.baloo2TextTheme(
                Theme.of(context).textTheme,
              ),
            ),
            child: AlertDialog(
              title: const Text('¿Eliminar desafío?'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('CANCELAR'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('ELIMINAR'),
                ),
              ],
            ),
          ),
        ) ??
        false;
    if (!yes || _busy || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.service.deleteCustomChallenge(widget.gameId, challenge.id);
      if (_editing == challenge.id) {
        _text.clear();
        _title.clear();
        if (mounted) setState(() => _editing = null);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'No se ha podido eliminar el desafío.',
              style: GoogleFonts.baloo2(),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: Theme.of(context).copyWith(
      textTheme: GoogleFonts.baloo2TextTheme(Theme.of(context).textTheme),
    ),
    child: Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const GameplayBackground(),
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 72, 20, 20),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        '¡Crea desafíos y sorprende a tus amigos!',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        key: const Key('custom-title'),
                        controller: _title,
                        enabled: !_busy,
                        maxLength: 60,
                        maxLines: 1,
                        style: GoogleFonts.baloo2(color: Colors.white),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: const Color(0xE61B3929),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                          hintText: 'Título del desafío',
                          hintStyle: GoogleFonts.baloo2(color: Colors.white70),
                          counterStyle: GoogleFonts.baloo2(
                            color: Colors.white70,
                          ),
                        ),
                      ),
                      TextField(
                        key: const Key('custom-description'),
                        controller: _text,
                        enabled: !_busy,
                        minLines: 3,
                        maxLines: 5,
                        maxLength: 250,
                        style: GoogleFonts.baloo2(color: Colors.white),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: const Color(0xE61B3929),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                          hintText: 'Descripción del desafío',
                          hintStyle: GoogleFonts.baloo2(color: Colors.white70),
                          counterStyle: GoogleFonts.baloo2(
                            color: Colors.white70,
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          for (final type in ChallengeType.values)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 2,
                                ),
                                child: OutlinedButton(
                                  onPressed: _busy
                                      ? null
                                      : () => setState(() => _type = type),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor:
                                        ChallengeTypePresentation.forType(
                                          type,
                                        ).accent,
                                    backgroundColor: _type == type
                                        ? ChallengeTypePresentation.forType(
                                            type,
                                          ).accent.withValues(alpha: .22)
                                        : const Color(0xC9153020),
                                    side: BorderSide(
                                      color: ChallengeTypePresentation.forType(
                                        type,
                                      ).accent,
                                      width: _type == type ? 2 : 1,
                                    ),
                                  ),
                                  child: FittedBox(
                                    child: Text(
                                      ChallengeTypePresentation.forType(
                                        type,
                                      ).label,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Center(
                        child: LayoutBuilder(
                          builder: (context, constraints) => JungleActionButton(
                            label: _editing == null
                                ? 'AÑADIR DESAFÍO'
                                : 'GUARDAR CAMBIOS',
                            width: constraints.maxWidth.clamp(0, 300),
                            height: 54,
                            fontSize: 18,
                            borderColor: JungleButtonPalette.greenBorder,
                            gradientColors: JungleButtonPalette.greenGradient,
                            glowColor: JungleButtonPalette.greenGlow,
                            loading: _busy,
                            onPressed:
                                !_busy &&
                                    _text.text.trim().isNotEmpty &&
                                    _title.text.trim().isNotEmpty &&
                                    _title.text.trim().runes.length <= 60 &&
                                    _text.text.trim().runes.length <= 250
                                ? _save
                                : null,
                          ),
                        ),
                      ),
                      if (_editing != null)
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () {
                                  _text.clear();
                                  _title.clear();
                                  setState(() => _editing = null);
                                },
                          child: const Text('CANCELAR EDICIÓN'),
                        ),
                      const SizedBox(height: 16),
                      const Text(
                        'TUS DESAFÍOS',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      StreamBuilder<List<Challenge>>(
                        stream: _items,
                        builder: (context, snapshot) {
                          if (snapshot.hasError) {
                            return const Text(
                              'No se han podido cargar los desafíos.',
                              style: TextStyle(color: Colors.white),
                            );
                          }
                          if (!snapshot.hasData) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          }
                          if (snapshot.data!.isEmpty) {
                            return const Padding(
                              padding: EdgeInsets.all(16),
                              child: Text(
                                'Todavía no has añadido ningún desafío.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: Colors.white70),
                              ),
                            );
                          }
                          return Column(
                            children: [
                              for (final item in snapshot.data!)
                                Card(
                                  color: const Color(0xE61B3929),
                                  child: ListTile(
                                    title: Text(
                                      item.displayTitle,
                                      style: const TextStyle(
                                        color: Colors.white,
                                      ),
                                    ),
                                    subtitle: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.text,
                                          style: const TextStyle(
                                            color: Colors.white70,
                                          ),
                                        ),
                                        Text(
                                          ChallengeTypePresentation.forType(
                                            item.type,
                                          ).label,
                                          style: TextStyle(
                                            color:
                                                ChallengeTypePresentation.forType(
                                                  item.type,
                                                ).accent,
                                          ),
                                        ),
                                      ],
                                    ),
                                    trailing: Wrap(
                                      children: [
                                        IconButton(
                                          tooltip: 'Editar',
                                          onPressed: _busy
                                              ? null
                                              : () => setState(() {
                                                  _editing = item.id;
                                                  _type = item.type;
                                                  _text.text = item.text;
                                                  _title.text =
                                                      item.displayTitle;
                                                }),
                                          icon: const Icon(
                                            Icons.edit,
                                            color: Colors.white,
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: 'Eliminar',
                                          onPressed: _busy
                                              ? null
                                              : () => _delete(item),
                                          icon: const Icon(
                                            Icons.delete_outline,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: JungleBackButton(
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
