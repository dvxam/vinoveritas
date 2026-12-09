// ==================================================================
// Charte « moderne » : sans empattement (Inter), couleur bordeaux,
// une section par page, tableaux à en-tête plein
// ==================================================================
#let accent = rgb("#7A1F3D")
#let encre  = rgb("#1F2328")
#let gris   = rgb("#6B7280")
#let fond   = rgb("#F4F1F2")

#let jetons = (
  tailles: (normal: 10pt, petit: 9pt, tres-petit: 8pt, minuscule: 7pt),
  niveaux: (
    faible: rgb("#D9EDCB"), moyen: rgb("#FCEFB4"),
    eleve: rgb("#FBD3A6"), critique: rgb("#F2B1B1"),
  ),
  tableau: (
    entete-fond: accent,
    entete-texte: white,
    zebre: fond,
    trait-fort: none,
    trait-entete: none,
    trait-ligne: none,
  ),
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

#let mise-en-page(infos, corps) = {
  set page(
    paper: "a4",
    margin: (x: 2.3cm, top: 2.6cm, bottom: 2.4cm),
    header: context {
      set text(size: 8pt, fill: gris)
      [#infos.titre #h(1fr) #section-en-cours()]
      v(-0.5em)
      line(length: 100%, stroke: 0.5pt + luma(220))
    },
    footer: context {
      set text(size: 8pt, fill: gris)
      [#infos.etudiant -- #infos.etablissement-court #h(1fr)
       #text(fill: accent, weight: "semibold", counter(page).display())
       \/ #counter(page).final().first()]
    },
  )
  set text(font: "Inter", size: 10pt, fill: encre)
  set par(justify: true, leading: 0.68em, spacing: 1.15em, first-line-indent: 0pt)
  set list(marker: (text(fill: accent)[•], [–], [∗]))
  set enum(numbering: n => text(fill: accent, weight: "semibold", str(n) + "."))
  show strong: set text(weight: "semibold")
  show link: set text(fill: accent)

  set raw(theme: none)
  show raw: set text(font: "JetBrains Mono")
  show raw.where(block: false): box.with(
    fill: fond, inset: (x: 2pt), outset: (y: 2pt), radius: 2pt,
  )
  show raw.where(block: true): set text(size: 7.5pt)
  show raw.where(block: true): set par(justify: false)
  show raw.where(block: true): block.with(
    width: 100%, fill: fond, inset: 8pt, radius: 3pt,
  )

  set figure(supplement: [Figure])
  set figure.caption(separator: [ -- ])
  show figure.caption: set text(size: 8.5pt, fill: gris)

  show heading: set par(justify: false)
  show heading.where(level: 1): it => {
    pagebreak(weak: true)
    block(below: 1.4em, sticky: true, {
      if it.numbering != none {
        text(size: 30pt, weight: "bold", fill: accent,
          context counter(heading).display(it.numbering))
        v(-0.2em)
      }
      text(size: 20pt, weight: "bold", it.body)
      v(0.1em)
      line(length: 100%, stroke: 0.5pt + luma(210))
    })
  }
  show heading.where(level: 2): it => block(above: 1.8em, below: 0.9em, sticky: true, {
    set text(size: 13pt, weight: "semibold")
    if it.numbering != none {
      text(fill: accent, context counter(heading).display(it.numbering))
      h(0.7em)
    }
    it.body
  })
  show heading.where(level: 3): it => block(above: 1.3em, below: 0.7em, sticky: true,
    text(size: 10.5pt, weight: "semibold", fill: accent, it.body))

  show outline.entry.where(level: 1): it => block(above: 1.1em, text(weight: "semibold",
    link(it.element.location(), it.indented(
      text(fill: accent, it.prefix()),
      { it.body(); h(1fr); it.page() },
    )),
  ))
  show outline.entry.where(level: 2): set text(fill: gris)
  set outline.entry(fill: none)

  corps
}

#let page-titre(infos) = page(margin: 0pt, header: none, footer: none, {
  block(width: 100%, height: 58%, fill: accent,
    inset: (x: 2.3cm, top: 2.5cm, bottom: 2.2cm), {
    set text(fill: white)
    set par(justify: false)
    text(size: 9pt, weight: "semibold", tracking: 0.12em, upper(infos.etablissement))
    v(1fr)
    text(size: 10pt, tracking: 0.12em, upper[Rapport de TP -- #infos.module])
    v(0.6em)
    text(size: 32pt, weight: "bold", infos.titre)
    v(0.8em)
    text(size: 13pt, fill: white.transparentize(25%), infos.sous-titre)
  })
  block(inset: (x: 2.3cm, top: 1.6cm), {
    set text(font: "Inter", size: 10pt)
    grid(
      columns: (3.2cm, 1fr),
      row-gutter: 1em,
      ..(
        ([Étudiant], infos.etudiant),
        ([Formateur], infos.formateur),
        ([Module], infos.module),
        ([Date], infos.date),
      ).map(((l, v)) => (text(fill: gris, upper(text(size: 8pt, tracking: 0.08em, l))), v)).flatten(),
    )
  })
})
