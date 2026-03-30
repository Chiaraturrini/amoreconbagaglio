import 'package:flutter/material.dart';

import 'films_storage.dart';
import 'pair_sync.dart';

class FilmsPage extends StatefulWidget {
  const FilmsPage({super.key});

  @override
  State<FilmsPage> createState() => _FilmsPageState();
}

class _FilmsPageState extends State<FilmsPage> {
  final TextEditingController _filmCtrl = TextEditingController();
  final TextEditingController _chatCtrl = TextEditingController();
  final ScrollController _chatScroll = ScrollController();
  List<FilmEntry> _films = <FilmEntry>[];
  List<FilmChatLine> _chat = <FilmChatLine>[];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
    PairSync.instance.addListener(_onPairSync);
  }

  Future<void> _load() async {
    final List<FilmEntry> f =
        List<FilmEntry>.from(await loadFilms());
    final List<FilmChatLine> c = await loadFilmChat();
    if (!mounted) {
      return;
    }
    setState(() {
      _films = f;
      _chat = c;
      _loading = false;
    });
  }

  void _onPairSync() {
    _load();
  }

  @override
  void dispose() {
    PairSync.instance.removeListener(_onPairSync);
    _filmCtrl.dispose();
    _chatCtrl.dispose();
    _chatScroll.dispose();
    super.dispose();
  }

  Future<void> _addFilm() async {
    final String t = _filmCtrl.text.trim();
    if (t.isEmpty) {
      return;
    }
    _filmCtrl.clear();
    setState(() => _films.add(FilmEntry(title: t)));
    await saveFilms(_films);
    await PairSync.instance.pushFilmsAndChat();
  }

  Future<void> _removeFilm(int i) async {
    setState(() => _films.removeAt(i));
    await saveFilms(_films);
    await PairSync.instance.pushFilmsAndChat();
  }

  Future<void> _setPersonRating(int index, int stars, bool alex) async {
    final FilmEntry old = _films[index];
    final int cur = alex ? old.ratingAlex : old.ratingChiara;
    final int next = cur == stars ? 0 : stars;
    setState(() {
      _films[index] = FilmEntry(
        title: old.title,
        ratingAlex: alex ? next : old.ratingAlex,
        ratingChiara: alex ? old.ratingChiara : next,
      );
    });
    await saveFilms(_films);
    await PairSync.instance.pushFilmsAndChat();
  }

  Widget _labeledStarRow(
    BuildContext context, {
    required String label,
    required int current,
    required void Function(int starValue) onStarTap,
  }) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        SizedBox(
          width: 76,
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: scheme.primary,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: _starRow(
              context,
              current: current,
              onStarTap: onStarTap,
            ),
          ),
        ),
      ],
    );
  }

  Widget _starRow(
    BuildContext context, {
    required int current,
    required void Function(int starValue) onStarTap,
  }) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color amber = Color.lerp(
          Colors.amber.shade700,
          scheme.primary,
          0.15,
        ) ??
        Colors.amber.shade700;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List<Widget>.generate(5, (int si) {
        final int starValue = si + 1;
        final bool on = starValue <= current;
        return InkWell(
          onTap: () => onStarTap(starValue),
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
            child: Icon(
              on ? Icons.star_rounded : Icons.star_outline_rounded,
              size: 22,
              color: on ? amber : scheme.outline.withValues(alpha: 0.55),
            ),
          ),
        );
      }),
    );
  }

  Future<void> _sendChat() async {
    final String t = _chatCtrl.text.trim();
    if (t.isEmpty) {
      return;
    }
    _chatCtrl.clear();
    final FilmChatLine line = FilmChatLine(at: DateTime.now(), text: t);
    setState(() => _chat.add(line));
    await saveFilmChat(_chat);
    await PairSync.instance.pushFilmsAndChat();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_chatScroll.hasClients) {
        _chatScroll.animateTo(
          _chatScroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  String _hm(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.hour)}:${two(d.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: _filmCtrl,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    hintText: 'Titolo del film',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                  onSubmitted: (_) => _addFilm(),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _addFilm,
                child: const Text('Aggiungi'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            flex: 5,
            child: Card(
              clipBehavior: Clip.antiAlias,
              elevation: 0,
              color: scheme.primary.withValues(alpha: 0.07),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: scheme.primary.withValues(alpha: 0.18),
                ),
              ),
              child: _films.isEmpty
                  ? Center(
                      child: Text(
                        'Aggiungi un film alla tabella',
                        style: TextStyle(
                          color: scheme.onSurface.withValues(alpha: 0.55),
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      itemCount: _films.length,
                      separatorBuilder: (BuildContext context, int index) {
                        return Divider(
                          height: 1,
                          thickness: 1,
                          color: scheme.primary.withValues(alpha: 0.12),
                        );
                      },
                      itemBuilder: (BuildContext context, int i) {
                        final FilmEntry e = _films[i];
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Expanded(
                                    child: Text(
                                      e.title,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                            color: scheme.onSurface,
                                          ),
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline),
                                    onPressed: () => _removeFilm(i),
                                    tooltip: 'Rimuovi',
                                    color: scheme.primary,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              _labeledStarRow(
                                context,
                                label: 'Alex',
                                current: e.ratingAlex,
                                onStarTap: (int v) =>
                                    _setPersonRating(i, v, true),
                              ),
                              const SizedBox(height: 6),
                              _labeledStarRow(
                                context,
                                label: 'Chiara',
                                current: e.ratingChiara,
                                onStarTap: (int v) =>
                                    _setPersonRating(i, v, false),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            flex: 3,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(
                  color: scheme.primary.withValues(alpha: 0.25),
                ),
                borderRadius: BorderRadius.circular(14),
                color: scheme.surface,
              ),
              child: Column(
                children: <Widget>[
                  Expanded(
                    child: _chat.isEmpty
                        ? Center(
                            child: Text(
                              'Scrivi qui note o idee sui film',
                              style: TextStyle(
                                color:
                                    scheme.onSurface.withValues(alpha: 0.5),
                              ),
                            ),
                          )
                        : ListView.builder(
                            controller: _chatScroll,
                            padding: const EdgeInsets.all(10),
                            itemCount: _chat.length,
                            itemBuilder: (BuildContext context, int i) {
                              final FilmChatLine msg = _chat[i];
                              return Align(
                                alignment: Alignment.centerLeft,
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: scheme.primary
                                        .withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        msg.text,
                                        style: const TextStyle(fontSize: 14),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        _hm(msg.at),
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: scheme.onSurface.withValues(
                                            alpha: 0.55,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        Expanded(
                          child: TextField(
                            controller: _chatCtrl,
                            minLines: 1,
                            maxLines: 3,
                            textInputAction: TextInputAction.send,
                            decoration: InputDecoration(
                              hintText: 'Messaggio…',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                            ),
                            onSubmitted: (_) => _sendChat(),
                          ),
                        ),
                        const SizedBox(width: 6),
                        FilledButton(
                          onPressed: _sendChat,
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.all(14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Icon(Icons.send_rounded, size: 20),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
