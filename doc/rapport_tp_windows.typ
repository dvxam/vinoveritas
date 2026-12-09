// ==================================================================
// Rapport de TP : Sécurisation d'une infrastructure Windows
//
// Source de référence du rapport (les brouillons et le LaTeX de
// vinoveritas-book ne sont plus tenus à jour).
//
// Compilation : mise run doc:pdf (ou doc:watch, doc:md), voir README.md
// Fonctions partagées (tableaux, niveaux de risque, captures…) : macros.typ
// Charte graphique (--input style=classique|moderne|editorial) : charte.typ
// ==================================================================
#import "macros.typ": *


#import "charte.typ": charte

#let infos = (
  etablissement: [IRIS -- École supérieure d'informatique],
  etablissement-court: [IRIS],
  module: [Administration serveur Windows],
  titre: [Sécurisation d'une infrastructure Windows],
  sous-titre: [TP fil rouge -- Mise en situation professionnelle],
  etudiant: [Maxime Deveaux],
  formateur: [Cogoulane Bala],
  date: date-fr(datetime.today()),
)


// ------------------------------------------------------------------
// Réglages communs à toutes les chartes
// ------------------------------------------------------------------
#set document(
  title: "Sécurisation d'une infrastructure Windows",
  author: "Maxime Deveaux",
)

#set text(lang: "fr", region: "FR")

// Listes : puces •, – puis ∗, comme itemize
#set list(marker: ([•], [–], [∗]), indent: 0.8em)
#set enum(indent: 0.8em)

// Niveau 1 et 2 numérotés ; niveau 3 sans numéro, absent du sommaire
#set heading(numbering: (..n) => if n.pos().len() <= 2 {
  numbering("1.1", ..n)
})

// Polices, page, titres, sommaire : selon la charte (charte.typ)
#show: charte.mise-en-page.with(infos)

#charte.page-titre(infos)
#counter(page).update(1)


// ------------------------------------------------------------------
// Sommaire, puis sections
// ------------------------------------------------------------------
#outline(depth: 2)
#pagebreak()

#include "sections/synthese.typ"
#include "sections/contexte.typ"
#include "sections/mission1.typ"
#include "sections/mission2.typ"
#include "sections/mission3.typ"
#include "sections/mission4.typ"
#include "sections/mission5.typ"
#include "sections/mission6.typ"
#include "sections/mission7.typ"
#include "sections/mission8.typ"

// Annexes : numérotées A, B… (\appendix)
#counter(heading).update(0)
#set heading(numbering: (..n) => if n.pos().len() <= 2 {
  numbering("A.1", ..n)
})
#include "sections/annexes.typ"
