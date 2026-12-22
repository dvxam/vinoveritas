// ==================================================================
// Charte graphique du rapport : texte en Source Sans 3, titres bleu
// marine à barre verticale, tableaux sans fond à lignes alternées.
//
// Fournit :
//   jetons              couleurs et tailles lues par macros.typ (tableaux,
//                       niveaux de risque, schémas)
//   mise-en-page(infos) règles de page, polices et titres (#show: …)
//   page-titre(infos)   page de titre
//
// Polices fournies dans fonts/ (Source Sans 3, Source Code Pro) :
// compiler avec --font-path fonts (tâches mise report:*).
// ==================================================================

#let taille = 10.5pt

#let marine = rgb("#1B2A41")
#let accent = rgb("#2F5D8A")
#let gris   = rgb("#5F6B7A")

#let jetons = (
  tailles: (normal: taille, petit: taille - 1pt, tres-petit: taille - 2pt, minuscule: taille - 3pt),
  niveaux: (
    faible: rgb("#D3E8C8"), moyen: rgb("#F8E9A6"),
    eleve: rgb("#F6CB98"), critique: rgb("#EBA3A3"),
  ),
  tableau: (
    entete-fond: none,
    entete-texte: marine,
    zebre: rgb("#F3F5F8"),
    trait-fort: 1pt + marine,
    trait-entete: 0.6pt + marine,
    trait-ligne: none,
  ),
  // Schémas (cetz) ; les flux gardent leur couleur, qui a un sens
  schema: (
    externe: rgb("#EEF0F3"),
    parefeu: rgb("#DCE6F2"),
    commutateur: rgb("#DCE6F2"),
    zones: (
      admin:      (fond: rgb("#F5F7FA"), bord: accent),
      serveurs:   (fond: rgb("#F5F7FA"), bord: accent),
      postes:     (fond: rgb("#F5F7FA"), bord: accent),
      sauvegarde: (fond: rgb("#F5F7FA"), bord: accent),
      dmz:        (fond: rgb("#F5F7FA"), bord: accent),
    ),
    trait-boite: 0.5pt + marine,
    rayon-boite: 0.05,
    fond-boite: white,
    rayon-zone: 0.08,
    epaisseur-zone: 0.5pt,
    tirets-zone: "dashed",
    ouvert: rgb("#2E7D32"),
    temporaire: rgb("#E08A00"),
    interdit: rgb("#B3261E"),
  ),
)

// Numéro d'un titre (rien pour un titre sans numéro, comme la synthèse)
#let numero-titre(it) = if it.numbering != none {
  context counter(heading).display(it.numbering)
}

#let mise-en-page(infos, corps) = context if target() == "html" {
  set figure(supplement: [Fig.])
  set figure.caption(separator: [. ])
  corps
} else {
  set page(
    paper: "a4",
    margin: (x: 2.5cm, top: 2.7cm, bottom: 2.5cm),
    header: {
      set text(size: 9pt, fill: gris)
      [#smallcaps(infos.etablissement-court) -- #infos.module #h(1fr) #emph(infos.titre)]
    },
    footer: context align(center, text(size: 9pt, fill: gris, counter(page).display())),
  )
  set text(font: "Source Sans 3", size: taille)
  show raw: set text(font: "Source Code Pro")
  set par(justify: true, leading: 0.64em, spacing: 1.25em, first-line-indent: 0pt)
  show strong: set text(fill: marine)
  // ∗ manque à Source Sans 3
  set list(marker: ([•], [–], [◦]))

  set raw(theme: none)
  show raw.where(block: true): set text(size: 8pt)
  show raw.where(block: true): set par(justify: false)
  show raw.where(block: true): block.with(
    width: 100%, inset: (left: 8pt, y: 4pt), stroke: (left: 1.5pt + accent),
  )

  set figure(supplement: [Fig.])
  set figure.caption(separator: [. ])
  show figure.caption: it => text(size: 10pt, [#text(weight: "bold", fill: marine)[#it.supplement #context it.counter.display(it.numbering)]#it.separator#it.body])
  // De l'air autour des tableaux et des figures
  show table: set block(above: 1.4em, below: 1.7em)
  show figure: set block(above: 1.6em, below: 1.8em)
  set figure(gap: 0.9em)
  show figure.where(kind: "preuve"): set block(breakable: true)
  show link: set text(fill: accent)
  show ref: set text(fill: accent)

  show heading: set par(justify: false)
  show heading: set text(fill: marine)
  // Chaque chapitre commence sur une nouvelle page
  show heading.where(level: 1): it => {
    pagebreak(weak: true)
    block(below: 1.6em, sticky: true, grid(
      columns: (auto, 1fr),
      column-gutter: 0.7em,
      rect(width: 3pt, height: 1.3em, fill: accent, stroke: none),
      align(horizon, text(size: 15pt, weight: "bold", {
        text(fill: accent, numero-titre(it))
        if it.numbering != none { h(0.6em) }
        it.body
      })),
    ))
  }
  show heading.where(level: 2): it => block(above: 1.9em, below: 1em, sticky: true, {
    set text(size: 12pt, weight: "bold")
    text(fill: accent, numero-titre(it))
    if it.numbering != none { h(0.7em) }
    it.body
  })
  show heading.where(level: 3): it => block(above: 1.5em, below: 0.9em, sticky: true,
    text(size: taille, weight: "bold", it.body))

  show outline.entry.where(level: 1): it => block(above: 1.1em, text(weight: "bold", fill: marine,
    link(it.element.location(), it.indented(text(fill: accent, it.prefix()), {
      it.body()
      h(1fr)
      it.page()
    })),
  ))

  corps
}

#let page-titre(infos) = context if target() == "html" {
  html.elem("header", attrs: (class: "vv-report-meta"), {
    html.elem("p", attrs: (class: "vv-meta-school"), [#infos.etablissement — Module : #infos.module])
    html.elem("p", attrs: (class: "vv-meta-title"), infos.titre)
    html.elem("p", attrs: (class: "vv-meta-subtitle"), infos.sous-titre)
    html.elem("p", attrs: (class: "vv-meta-authors"), [Étudiant : #infos.etudiant · Formateur : #infos.formateur · Date : #infos.date])
  })
} else {
  page(header: none, footer: none, margin: (left: 3.2cm, right: 2.5cm, y: 3cm), {
    set par(justify: false)
    place(left + top, dx: -1.2cm, dy: -3cm, rect(width: 4pt, height: 297mm, fill: marine, stroke: none))
    set text(fill: marine)
    text(size: 12pt, weight: "bold", smallcaps(infos.etablissement))
    linebreak()
    text(size: 11pt, fill: gris, [Module : #infos.module])
    v(1fr)
    text(size: 10pt, tracking: 0.12em, fill: accent, smallcaps[Rapport de TP])
    v(0.2em)
    text(size: 28pt, weight: "bold", infos.titre)
    v(0.5em)
    text(size: 14pt, style: "italic", fill: gris, infos.sous-titre)
    v(1fr)
    line(length: 100%, stroke: 0.5pt + gris)
    v(0.5em)
    grid(
      columns: (1fr, 1fr, 1fr),
      ..(([Étudiant], infos.etudiant), ([Formateur], infos.formateur), ([Date], infos.date))
        .map(((l, v)) => [#text(size: 9pt, fill: gris, smallcaps(l)) \ #v]),
    )
  })
}
