// ==================================================================
// Charte « bordeaux » : la typographie de la classique, avec un accent
// bordeaux (numéros, filets, en-têtes de tableaux)
// ==================================================================
#import "commun.typ": schema, section-en-cours, numero-titre

#let accent = rgb("#7A1F3D")
#let teinte = rgb("#F4E9ED")

#let jetons = (
  tailles: (normal: 11pt, petit: 10pt, tres-petit: 9pt, minuscule: 8pt),
  niveaux: (
    faible: rgb("#CFE8BE"), moyen: rgb("#FBEAA0"),
    eleve: rgb("#F9C88F"), critique: rgb("#EE9A9A"),
  ),
  tableau: (
    entete-fond: teinte,
    entete-texte: accent,
    zebre: none,
    trait-fort: 0.9pt + accent,
    trait-entete: 0.5pt + accent,
    trait-ligne: 0.3pt + luma(215),
  ),
  schema: schema + (
    externe: luma(242),
    parefeu: rgb("#F4E1E7"),
    commutateur: rgb("#ECE8F1"),
    zones: (
      admin:      (fond: rgb("#FBF1F3"), bord: rgb("#B07A8A")),
      serveurs:   (fond: rgb("#F2F4F8"), bord: rgb("#8592A8")),
      postes:     (fond: rgb("#F1F6EF"), bord: rgb("#86A27C")),
      sauvegarde: (fond: rgb("#F6F2EA"), bord: rgb("#A89676")),
    ),
    trait-boite: 0.5pt + rgb("#6E5A60"),
    rayon-boite: 0.1,
    epaisseur-zone: 0.6pt,
    ouvert: rgb("#2E7D32"),
    temporaire: rgb("#E08A00"),
    interdit: rgb("#B3261E"),
  ),
)

#let mise-en-page(infos, corps) = {
  set page(
    paper: "a4",
    margin: 2.5cm,
    header: context {
      set text(size: 9pt)
      [#infos.titre #h(1fr) #emph(section-en-cours())]
      v(-0.6em)
      line(length: 100%, stroke: 0.4pt + accent)
    },
    footer: context align(center, text(size: 9pt, counter(page).display())),
  )
  set text(font: "New Computer Modern", size: 11pt)
  set par(justify: true, leading: 0.55em, spacing: 1.1em, first-line-indent: 0pt)
  set list(marker: (text(fill: accent)[•], [–], [∗]))

  set raw(theme: none)
  show raw.where(block: true): set text(size: 8pt)
  show raw.where(block: true): set par(justify: false)
  show raw.where(block: true): block.with(
    width: 100%, fill: luma(246), inset: 6pt, radius: 2pt,
  )

  set figure(supplement: [Fig.])
  set figure.caption(separator: [ -- ])
  show figure.caption: it => [#text(fill: accent, weight: "bold")[#it.supplement #context it.counter.display(it.numbering)]#it.separator#it.body]

  show heading: set par(justify: false)
  show heading.where(level: 1): it => block(above: 2em, below: 1em, sticky: true, {
    set text(size: 15pt, weight: "bold")
    text(fill: accent, numero-titre(it))
    if it.numbering != none { h(0.7em) }
    it.body
    v(-0.5em)
    line(length: 100%, stroke: 0.6pt + accent)
  })
  show heading.where(level: 2): it => block(above: 1.6em, below: 0.9em, sticky: true, {
    set text(size: 12pt, weight: "bold")
    text(fill: accent, numero-titre(it))
    if it.numbering != none { h(0.8em) }
    it.body
  })
  show heading.where(level: 3): it => block(above: 1.2em, below: 0.8em, sticky: true,
    text(size: 11pt, weight: "bold", fill: accent, it.body))

  show outline.entry.where(level: 1): it => block(above: 1.1em, strong(
    link(it.element.location(), it.indented(text(fill: accent, it.prefix()), {
      it.body()
      h(1fr)
      it.page()
    })),
  ))

  corps
}

#let page-titre(infos) = page(header: none, footer: none, {
  set par(justify: false)
  set align(center)
  v(1cm)
  text(size: 13pt, weight: "bold", smallcaps(infos.etablissement))
  v(0.4cm)
  text(size: 11pt)[Module : #infos.module]
  v(1fr)
  line(length: 100%, stroke: 1.2pt + accent)
  v(0.6cm)
  text(size: 26pt, weight: "bold", fill: accent, infos.titre)
  v(0.3cm)
  text(size: 14pt, style: "italic", infos.sous-titre)
  v(0.6cm)
  line(length: 100%, stroke: 1.2pt + accent)
  v(1fr)
  grid(
    columns: 2,
    column-gutter: 0.6em,
    row-gutter: 0.6em,
    align: (right, left),
    text(fill: accent)[*Étudiant :*], infos.etudiant,
    text(fill: accent)[*Formateur :*], infos.formateur,
    text(fill: accent)[*Date :*], infos.date,
  )
  v(1cm)
})
