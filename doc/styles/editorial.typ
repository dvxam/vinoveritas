// ==================================================================
// Charte « éditoriale » : texte à empattement (Libertinus), titres sans
// empattement (Inter) en bleu marine, tableaux sans fond
// ==================================================================
#let marine = rgb("#1B2A41")
#let accent = rgb("#2F5D8A")
#let gris   = rgb("#5F6B7A")

#let jetons = (
  tailles: (normal: 11pt, petit: 10pt, tres-petit: 9pt, minuscule: 8pt),
  niveaux: (
    faible: rgb("#DCEBD2"), moyen: rgb("#F7EBB5"),
    eleve: rgb("#F5CFA3"), critique: rgb("#EBADAD"),
  ),
  tableau: (
    entete-fond: none,
    entete-texte: marine,
    entete-police: "Inter",
    zebre: none,
    trait-fort: 1pt + marine,
    trait-entete: 0.6pt + marine,
    trait-ligne: 0.3pt + rgb("#D5DAE1"),
  ),
)

#let sans = "Inter"

#let mise-en-page(infos, corps) = {
  set page(
    paper: "a4",
    margin: (inside: 2.5cm, outside: 2.5cm, top: 2.7cm, bottom: 2.5cm),
    header: context {
      set text(size: 9pt, fill: gris)
      [#smallcaps[#infos.etablissement-court] #h(1fr) #emph(infos.titre)]
    },
    footer: context {
      set text(font: sans, size: 8pt, fill: gris)
      align(center, counter(page).display())
    },
  )
  set text(font: "Libertinus Serif", size: 11pt)
  set par(justify: true, leading: 0.62em, spacing: 1.2em, first-line-indent: 0pt)
  show strong: set text(fill: marine)

  set raw(theme: none)
  show raw.where(block: true): set text(size: 8pt)
  show raw.where(block: true): set par(justify: false)
  show raw.where(block: true): block.with(
    width: 100%, inset: (left: 8pt, y: 4pt), stroke: (left: 1.5pt + accent),
  )

  set figure(supplement: [Fig.])
  set figure.caption(separator: [. ])
  show figure.caption: it => text(size: 9pt, [#text(font: sans, weight: "bold", fill: marine, it.supplement + " " + it.counter.display(it.numbering))#it.separator#it.body])

  show heading: set par(justify: false)
  show heading: set text(font: sans, fill: marine)
  show heading.where(level: 1): it => block(above: 2.4em, below: 1.2em, sticky: true,
    grid(
      columns: (auto, 1fr),
      column-gutter: 0.8em,
      rect(width: 3pt, height: 1.6em, fill: accent, stroke: none),
      align(horizon, text(size: 17pt, weight: "bold", {
        if it.numbering != none {
          text(fill: accent, context counter(heading).display(it.numbering))
          h(0.6em)
        }
        it.body
      })),
    ))
  show heading.where(level: 2): it => block(above: 1.8em, below: 0.9em, sticky: true, {
    set text(size: 12.5pt, weight: "semibold")
    if it.numbering != none {
      text(fill: accent, context counter(heading).display(it.numbering))
      h(0.6em)
    }
    it.body
  })
  show heading.where(level: 3): it => block(above: 1.3em, below: 0.7em, sticky: true,
    text(size: 10.5pt, weight: "semibold", it.body))

  show outline.entry.where(level: 1): it => block(above: 1.2em, text(font: sans, weight: "semibold", fill: marine, size: 10pt,
    link(it.element.location(), it.indented(
      text(fill: accent, it.prefix()),
      { it.body(); h(1fr); it.page() },
    )),
  ))

  corps
}

#let page-titre(infos) = page(header: none, footer: none, margin: (left: 3.2cm, right: 2.5cm, y: 3cm), {
  set par(justify: false)
  place(left + top, dx: -1.2cm, dy: -3cm, rect(width: 4pt, height: 297mm, fill: marine, stroke: none))
  set text(font: sans, fill: marine)
  text(size: 10pt, weight: "semibold", tracking: 0.1em, upper(infos.etablissement))
  linebreak()
  text(size: 10pt, fill: gris, infos.module)
  v(1fr)
  text(size: 9pt, weight: "semibold", tracking: 0.15em, fill: accent, upper[Rapport de TP])
  v(0.3em)
  text(size: 30pt, weight: "bold", infos.titre)
  v(0.6em)
  text(font: "Libertinus Serif", size: 14pt, style: "italic", fill: gris, infos.sous-titre)
  v(1fr)
  line(length: 100%, stroke: 0.5pt + gris)
  v(0.6em)
  set text(size: 9.5pt)
  grid(
    columns: (1fr, 1fr, 1fr),
    ..(([Étudiant], infos.etudiant), ([Formateur], infos.formateur), ([Date], infos.date))
      .map(((l, v)) => [#text(size: 7.5pt, fill: gris, tracking: 0.1em, upper(l)) \ #v]),
  )
})
