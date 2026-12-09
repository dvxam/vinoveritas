// ==================================================================
// Mission 8 -- Audit et validation
// Cahier de recette et traçabilité générés depuis data/*.yaml
// (tracabilite.typ) : un test s'ajoute dans data/tests.yaml, pas ici.
// ==================================================================
#import "../macros.typ": *
#import "../tracabilite.typ": *

= Mission 8 -- Audit et validation

*Livrable attendu :* cahier de tests, preuves, rapport d'audit final.


// ------------------------------------------------------------------
== Démarche
// ------------------------------------------------------------------
Le cahier de recette part des risques de la mission~1 : chaque risque est
traité par des mesures du plan de traitement, et chaque mesure est
vérifiée par un ou plusieurs tests des missions~3 à~7. Une mesure sans test
réussi n'est pas considérée comme validée.

Risques, mesures et tests sont décrits une seule fois et les tableaux
ci-dessous en sont tirés : le cahier de recette, les tableaux de tests des
missions et la matrice de traçabilité restent donc cohérents entre eux.


// ------------------------------------------------------------------
== Cahier de recette <m8-recette>
// ------------------------------------------------------------------
Les tests sont désignés par leur mission (M3 T5 : test T5 de la
mission~3). La dernière colonne donne les mesures vérifiées, et entre
parenthèses les risques qu'elles traitent.

#cahier-recette()


// ------------------------------------------------------------------
== Matrice de traçabilité <m8-tracabilite>
// ------------------------------------------------------------------
Pour chaque risque : les mesures qui le traitent, les tests qui vérifient
ces mesures, et le statut qui en découle :
- *Validé* : tous les tests sont réussis ;
- *En cours* : une partie des tests reste à faire ou à prouver ;
- *Non testé* : aucune mesure du risque n'a de test ;
- *Accepté* : risque accepté, sans mesure à tester.

#matrice-tracabilite()


// ------------------------------------------------------------------
== Rapport d'audit final <m8-audit>
// ------------------------------------------------------------------
#todo[écarts constatés, corrections apportées, risques résiduels et
recommandations ; reprendre les écarts des missions (par exemple ceux de
la mission~3)]
