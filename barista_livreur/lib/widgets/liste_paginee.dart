import 'package:flutter/material.dart';

import '../models/commande.dart';
import '../services/livreur_api.dart';
import '../theme/app_theme.dart';
import 'communs.dart';

/// Liste chargée page par page en approchant du bas. Changer la clé la relance.
class ListePaginee<T> extends StatefulWidget {
  final Future<PageResultats<T>> Function(int page) charger;
  final Widget Function(BuildContext, T, VoidCallback recharger) element;
  final Widget vide;
  final Widget? entete;
  const ListePaginee(
      {super.key,
      required this.charger,
      required this.element,
      required this.vide,
      this.entete});

  @override
  State<ListePaginee<T>> createState() => _ListePagineeState<T>();
}

class _ListePagineeState<T> extends State<ListePaginee<T>> {
  final List<T> _elements = [];
  int _page = 0;
  bool _suite = true;
  bool _enCours = false;
  ApiException? _erreur;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger({bool debut = false}) async {
    if (_enCours) return;
    _enCours = true;
    final page = debut ? 1 : _page + 1;
    try {
      final r = await widget.charger(page);
      if (!mounted) return;
      setState(() {
        if (debut) _elements.clear();
        _elements.addAll(r.elements);
        _page = page;
        _suite = r.suite;
        _erreur = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _erreur = e);
    }
    _enCours = false;
  }

  Future<void> _recharger() => _charger(debut: true);

  void _reessayer() {
    setState(() => _erreur = null);
    _charger();
  }

  @override
  Widget build(BuildContext context) {
    final entete = widget.entete;
    if (_page == 0) {
      return _erreur == null
          ? const ListeSquelette()
          : EtatErreur(erreur: _erreur!, onReessayer: _reessayer);
    }
    return RefreshIndicator(
      onRefresh: _recharger,
      color: AppColors.rougeVif,
      backgroundColor: AppColors.surfaceHaute,
      child: _elements.isEmpty && entete == null
          ? PleinEcran(child: widget.vide)
          : NotificationListener<ScrollNotification>(
              onNotification: (n) {
                if (_suite && _erreur == null && n.metrics.extentAfter < 400) {
                  _charger();
                }
                return false;
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(Dim.marge, 8, Dim.marge, 24),
                children: [
                  if (entete != null) entete,
                  if (_elements.isEmpty) widget.vide,
                  for (final e in _elements)
                    Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: widget.element(context, e, _recharger)),
                  if (_suite)
                    Center(
                      child: _erreur == null
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox.square(
                                  dimension: 24,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2.4,
                                      color: AppColors.rougeVif)))
                          : TextButton(
                              onPressed: _reessayer,
                              child: const Text('Charger la suite')),
                    ),
                ],
              ),
            ),
    );
  }
}
