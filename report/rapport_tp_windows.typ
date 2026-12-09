// ==================================================================
// Rapport de TP : Sécurisation d'une infrastructure Windows
//
// Source de référence du rapport (les brouillons et le LaTeX de
// vinoveritas-book ne sont plus tenus à jour).
//
// Compilation : mise run report:pdf (ou report:watch, report:md), voir README.md
// Fonctions partagées (tableaux, niveaux de risque, captures…) : macros.typ
// Charte graphique (polices, couleurs, titres, page de titre) : charte.typ
// ==================================================================
#import "macros.typ": *


#import "charte.typ" as charte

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
// Réglages généraux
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

// Polices, page, titres, sommaire : charte.typ
#show: charte.mise-en-page.with(infos)

#charte.page-titre(infos)
#counter(page).update(1)


// ------------------------------------------------------------------
// Sommaire, puis sections
// ------------------------------------------------------------------
#context if target() != "html" {
  outline(depth: 2)
  pagebreak()
}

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
