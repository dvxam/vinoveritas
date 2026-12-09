// ==================================================================
// Charte « classique » : l'allure d'un document LaTeX (article)
// ==================================================================
#import "commun.typ"

#let jetons = (
  tailles: (normal: 11pt, petit: 10pt, tres-petit: 9pt, minuscule: 8pt),
  niveaux: (
    faible: rgb("#8BC34A"), moyen: rgb("#FFEB3B"),
    eleve: rgb("#FF9800"), critique: rgb("#F44336"),
  ),
  tableau: (
    entete-fond: rgb("#E0E0E0"),
    entete-texte: black,
    zebre: none,
    trait-fort: 0.08em + black,
    trait-entete: 0.05em + black,
    trait-ligne: 0.3pt + luma(198),
  ),
  schema: commun.schema,
)

#let mise-en-page(infos, corps) = {
  set page(
    paper: "a4",
    margin: 2.5cm,
    header: {
      set text(size: 9pt)
      [#infos.etablissement-court -- #infos.module #h(1fr) #infos.titre]
      v(-0.6em)
      line(length: 100%, stroke: 0.4pt)
    },
    footer: context align(center, counter(page).display()),
  )
  set text(font: "New Computer Modern", size: 11pt)
  set par(justify: true, leading: 0.55em, spacing: 1.1em, first-line-indent: 0pt)

  // Code en noir, sans fond ; blocs en 8 pt (93 caractères par ligne au plus)
  set raw(theme: none)
  show raw.where(block: true): set text(size: 8pt)
  show raw.where(block: true): set par(justify: false)

  set figure(supplement: [Fig.])
  set figure.caption(separator: [ -- ])

  show heading: it => {
    let taille = (14.4pt, 12pt, 11pt).at(calc.min(it.level, 3) - 1)
    let avant  = (1.8em, 1.5em, 1.1em).at(calc.min(it.level, 3) - 1)
    set text(size: taille, weight: "bold")
    set par(justify: false)
    block(above: avant, below: 0.9em, sticky: true, {
      if it.level <= 2 and it.numbering != none {
        context counter(heading).display(it.numbering)
        h(0.9em)
      }
      it.body
    })
  }

  show outline.entry.where(level: 1): it => block(above: 1.1em, strong(
    link(it.element.location(), it.indented(it.prefix(), {
      it.body()
      h(1fr)
      it.page()
    })),
  ))

  corps
}

#let page-titre(infos) = page(header: none, footer: none, align(center)[
  #set par(justify: false)
  #text(size: 14.4pt, weight: "bold")[#infos.etablissement]
  #v(1cm)
  #text(size: 12pt)[Module : #infos.module]
  #v(3cm)
  #text(size: 24.88pt, weight: "bold")[#infos.titre]
  #v(0.5cm)
  #text(size: 14.4pt)[#infos.sous-titre]
  #v(1fr)
  #grid(
    columns: 2,
    column-gutter: 0.6em,
    row-gutter: 0.6em,
    align: (right, left),
    [*Étudiant :*], infos.etudiant,
    [*Formateur :*], infos.formateur,
    [*Date :*], infos.date,
  )
])
