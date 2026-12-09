// ==================================================================
// Charte « bouteille » : Caladea (proche de Cambria, très lisible à
// l'écran), vert bouteille, bandeau en page de titre, tableaux à en-tête
// plein
// ==================================================================
#import "commun.typ": schema, section-en-cours, numero-titre

#let vert  = rgb("#23443A")
#let clair = rgb("#EEF3F0")
#let gris  = rgb("#5E6B66")

#let jetons = (
  tailles: (normal: 11pt, petit: 10pt, tres-petit: 9pt, minuscule: 8pt),
  niveaux: (
    faible: rgb("#D3E8C8"), moyen: rgb("#F8E9A6"),
    eleve: rgb("#F6CB98"), critique: rgb("#EBA3A3"),
  ),
  tableau: (
    entete-fond: vert,
    entete-texte: white,
    zebre: clair,
    trait-fort: none,
    trait-entete: none,
    trait-ligne: none,
  ),
  schema: schema + (
    externe: luma(238),
    parefeu: rgb("#F6E9D4"),
    commutateur: rgb("#E1ECE6"),
    zones: (
      admin:      (fond: rgb("#FBEEEA"), bord: rgb("#C98F82")),
      serveurs:   (fond: rgb("#EBF1F7"), bord: rgb("#7F9DBE")),
      postes:     (fond: rgb("#EDF5EB"), bord: rgb("#86AE84")),
      sauvegarde: (fond: rgb("#F3EEF6"), bord: rgb("#A58DB7")),
    ),
    trait-boite: 0.5pt + luma(110),
    rayon-boite: 0.15,
    rayon-zone: 0.2,
    epaisseur-zone: 0.8pt,
    tirets-zone: none,
    ouvert: rgb("#2E7D32"),
    temporaire: rgb("#E08A00"),
    interdit: rgb("#B3261E"),
  ),
)

#let mise-en-page(infos, corps) = {
  set page(
    paper: "a4",
    margin: (x: 2.4cm, top: 2.6cm, bottom: 2.4cm),
    header: context {
      set text(size: 9pt, fill: gris)
      [#infos.titre #h(1fr) #section-en-cours()]
      v(-0.6em)
      line(length: 100%, stroke: 0.4pt + vert)
    },
    footer: context {
      set text(size: 9pt, fill: gris)
      align(right)[Page #text(fill: vert, weight: "bold", counter(page).display()) sur #counter(page).final().first()]
    },
  )
  set text(font: "Caladea", size: 11pt)
  set par(justify: true, leading: 0.62em, spacing: 1.15em, first-line-indent: 0pt)
  set list(marker: (text(fill: vert)[▪], [–], [∗]))
  show strong: set text(fill: vert)

  set raw(theme: none)
  show raw: set text(font: "JetBrains Mono")
  show raw.where(block: true): set text(size: 7.5pt)
  show raw.where(block: true): set par(justify: false)
  show raw.where(block: true): block.with(width: 100%, fill: clair, inset: 7pt, radius: 3pt)

  set figure(supplement: [Figure])
  set figure.caption(separator: [ -- ])
  show figure.caption: set text(size: 10pt, fill: gris)

  show heading: set par(justify: false)
  show heading: set text(fill: vert)
  show heading.where(level: 1): it => block(above: 2.2em, below: 1.1em, sticky: true, {
    set text(size: 16pt, weight: "bold")
    if it.numbering != none {
      box(fill: vert, inset: (x: 0.35em, y: 0.25em), radius: 2pt,
        text(fill: white, numero-titre(it)))
      h(0.5em)
    }
    it.body
  })
  show heading.where(level: 2): it => block(above: 1.6em, below: 0.9em, sticky: true, {
    set text(size: 12.5pt, weight: "bold")
    numero-titre(it)
    if it.numbering != none { h(0.7em) }
    it.body
  })
  show heading.where(level: 3): it => block(above: 1.2em, below: 0.8em, sticky: true,
    text(size: 11pt, weight: "bold", it.body))

  show outline.entry.where(level: 1): it => block(above: 1.1em, text(weight: "bold", fill: vert,
    link(it.element.location(), it.indented(it.prefix(), {
      it.body()
      h(1fr)
      it.page()
    })),
  ))

  corps
}

#let page-titre(infos) = page(margin: 0pt, header: none, footer: none, {
  block(width: 100%, height: 45%, fill: vert, inset: (x: 2.4cm, top: 2.4cm, bottom: 2cm), {
    set text(fill: white)
    set par(justify: false)
    text(size: 11pt, weight: "bold", smallcaps(infos.etablissement))
    linebreak()
    text(size: 10pt, fill: white.transparentize(25%), [Module : #infos.module])
    v(1fr)
    text(size: 30pt, weight: "bold", infos.titre)
    v(0.5em)
    text(size: 14pt, style: "italic", fill: white.transparentize(20%), infos.sous-titre)
  })
  block(inset: (x: 2.4cm, top: 1.5cm), {
    set text(size: 11pt)
    grid(
      columns: (3cm, 1fr),
      row-gutter: 0.9em,
      ..(([Étudiant], infos.etudiant), ([Formateur], infos.formateur), ([Date], infos.date))
        .map(((l, v)) => (text(fill: gris, l), v)).flatten(),
    )
  })
})
