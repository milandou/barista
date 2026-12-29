import 'package:flutter/material.dart';

import '../models/commande.dart';
import '../models/compte.dart';
import '../services/admin_api.dart';
import '../theme/app_theme.dart';
import '../widgets/carte_commande.dart';
import '../widgets/communs.dart';
import '../widgets/icone.dart';
import '../widgets/liste_paginee.dart';
import 'detail_commande.dart';

/// Fiche d'un client et ses commandes. Renvoie `true` si le compte a changé.
class ClientScreen extends StatefulWidget {
  final Client client;
  const ClientScreen({super.key, required this.client});

  @override
  State<ClientScreen> createState() => _ClientScreenState();
}

class _ClientScreenState extends State<ClientScreen> {
  bool _envoi = false;

  Future<void> _basculer() async {
    final c = widget.client;
    if (c.actif &&
        !await confirmer(context,
            titre: 'Bloquer ${c.nom} ?',
            texte:
                'Ce client sera déconnecté et ne pourra plus commander. Ses commandes en cours continuent. Vous pourrez le débloquer.',
            action: 'Bloquer')) return;
    if (!mounted) return;
    setState(() => _envoi = true);
    try {
      await AdminApi.instance.activer(c.id, !c.actif);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _envoi = false);
      afficherErreur(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.client;
    return Scaffold(
      appBar: barreTitre(context, 'Client'),
      body: Colonne(
        child: ListePaginee<Commande>(
          charger: (page) =>
              AdminApi.instance.commandes(client: c.id, page: page),
          entete:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Carte(
              child: Column(children: [
                LigneContact(
                    icone: AppIcone.profil,
                    role: 'Inscrit le ${dateCourte(c.date)}',
                    nom: c.nom,
                    telephone: c.telephone),
                const Divider(height: 28),
                if (c.email.isNotEmpty) LigneMontant('E-mail', c.email),
                LigneMontant('Commandes', '${c.commandes}'),
                LigneMontant('Total encaissé', fcfa(c.depense)),
              ]),
            ),
            const SizedBox(height: 12),
            BoutonSecondaire(
                c.actif ? 'Bloquer ce client' : 'Débloquer ce client',
                couleur: c.actif ? AppColors.rougeVif : AppColors.succes,
                onPressed: _envoi ? null : _basculer),
            const TitreSection('Commandes',
                padding: EdgeInsets.fromLTRB(0, 24, 0, 12)),
          ]),
          vide: const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Text('Ce client n\'a pas encore commandé.',
                  textAlign: TextAlign.center, style: AppTextes.secondaire)),
          element: (context, x, _) => CarteCommande(
              commande: x, onTap: () => ouvrirCommande(context, x)),
        ),
      ),
    );
  }
}
