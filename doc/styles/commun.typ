// ==================================================================
// Éléments communs aux chartes
// ==================================================================

// Schémas (cetz) : teintes des figures TikZ d'origine. Une charte en
// change une partie : commun.schema + (parefeu: …)
#let schema = (
  externe: luma(236),
  parefeu: rgb(255, 230, 204),
  commutateur: rgb(230, 230, 255),
  zones: (
    admin:      (fond: rgb(255, 240, 240), bord: black),
    serveurs:   (fond: rgb(240, 240, 255), bord: black),
    postes:     (fond: rgb(235, 255, 235), bord: black),
    sauvegarde: (fond: rgb(247, 240, 247), bord: black),
  ),
  fond-boite: white,
  trait-boite: 0.4pt + black,
  rayon-boite: 0.07,
  rayon-zone: 0.14,
  epaisseur-zone: 0.4pt,
  tirets-zone: "dashed",
  ouvert: rgb(0, 128, 0),
  temporaire: rgb(230, 115, 0),
  interdit: rgb(191, 0, 0),
)

// Titre de la section en cours, pour l'en-tête : celle qui commence sur
// la page, sinon la dernière commencée avant
#let section-en-cours() = {
  let ici = here()
  let sur-la-page = query(heading.where(level: 1).after(ici))
    .filter(h => h.location().page() == ici.page())
  let avant = query(heading.where(level: 1).before(ici))
  if sur-la-page.len() > 0 { sur-la-page.first().body }
  else if avant.len() > 0 { avant.last().body }
}

// Numéro d'un titre (rien pour un titre sans numéro, comme la synthèse)
#let numero-titre(it) = if it.numbering != none {
  context counter(heading).display(it.numbering)
}
